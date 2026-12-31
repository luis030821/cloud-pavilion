import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloudpavilion/model/DownloadTaskModel.dart';
import 'package:cloudpavilion/util/DownloadManager.dart';
import 'package:cloudpavilion/util/WifiOnly.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final manager = DownloadManager.instance;
  late HttpServer server;
  late Directory tmp;
  late String base;
  var entity = 'v1';
  final ranges = <String?>[];
  // 正在处理的下载请求数及其峰值
  var active = 0;
  var peak = 0;

  setUp(() async {
    HttpOverrides.global = null;
    // iOS：走纯 Dart 的默认下载位置，不依赖原生通道
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    entity = 'v1';
    ranges.clear();
    manager.tasks.clear();
    tmp = await Directory.systemTemp.createTemp('dl_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (call) async => '${tmp.path}/${call.method}');
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    base = 'http://127.0.0.1:${server.port}';
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({'CurrentBaseUrl': base});
    server.listen((req) async {
      final res = req.response;
      final path = req.uri.path;
      if (path.startsWith('/f/')) {
        final body = path.substring(3);
        final range = req.headers.value('range');
        ranges.add(range);
        if (body == 'expired') {
          res.statusCode = 403;
        } else if (body.startsWith('slow')) {
          active++;
          if (active > peak) peak = active;
          await Future.delayed(const Duration(milliseconds: 30));
          active--;
          res.write(body);
        } else if (range == 'bytes=${body.length}-') {
          res.statusCode = 416;
          res.headers.set('content-range', 'bytes */${body.length}');
        } else if (range != null) {
          final from = int.parse(RegExp(r'\d+').firstMatch(range)![0]!);
          res.statusCode = 206;
          res.headers.set('content-range',
              'bytes $from-${body.length - 1}/${body.length}');
          res.write(body.substring(from));
        } else {
          res.write(body);
        }
      } else {
        res.headers.contentType = ContentType.json;
        res.write(jsonEncode({
          'code': 0,
          'data': path == '/api/v4/file/info'
              ? {'primary_entity': entity}
              : {
                  'urls': [
                    {'url': '$base/f/abcdef'}
                  ]
                },
        }));
      }
      await res.close();
    });
  });

  tearDown(() async {
    debugDefaultTargetPlatformOverride = null;
    await server.close(force: true);
    await tmp.delete(recursive: true);
  });

  test('同名文件同时下载，各自完整且互不覆盖', () async {
    await Future.wait([
      manager.startDownload('a.txt', '$base/f/uno'),
      manager.startDownload('a.txt', '$base/f/dos'),
    ]);
    expect(manager.tasks.map((t) => t.error), [null, null]);
    expect({for (final t in manager.tasks) t.savePath}, hasLength(2));
    expect({for (final t in manager.tasks) File(t.savePath).readAsStringSync()},
        {'uno', 'dos'});
  });

  test('Android：记录 content URI 并用它打开下载', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final calls = <MethodCall>[];
    const channel = MethodChannel('cloudreve/downloads');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return call.method == 'saveToDownloads'
          ? {'path': 'Download/a (1).txt', 'uri': 'content://media/1'}
          : null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await manager.startDownload('a.txt', '$base/f/uno');
    final task = DownloadTaskModel.fromJson(manager.tasks.single.toJson());
    await manager.open(task);

    expect(task.savePath, 'Download/a (1).txt');
    expect(calls.last.method, 'openFile');
    expect(calls.last.arguments, {'path': 'content://media/1'});
  });

  test('仅 WiFi：移动网络下等待，连上 WiFi 后自动下载', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    SharedPreferences.setMockInitialValues(
        {'CurrentBaseUrl': base, 'wifiOnly': true});
    var network = 'mobile';
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const connectivity =
        MethodChannel('dev.fluttercommunity.plus/connectivity');
    const downloads = MethodChannel('cloudreve/downloads');
    messenger.setMockMethodCallHandler(connectivity, (_) async => [network]);
    messenger.setMockMethodCallHandler(
        downloads, (_) async => {'path': 'Download/a.txt'});
    addTearDown(() {
      messenger.setMockMethodCallHandler(connectivity, null);
      messenger.setMockMethodCallHandler(downloads, null);
    });

    await manager.startDownload('a.txt', '$base/f/uno');
    final task = manager.tasks.single;
    expect(task.status, DownloadStatus.paused);
    expect(manager.isWaitingWifi(task), isTrue);
    expect(ranges, isEmpty);
    await manager.clearFinished();
    expect(manager.tasks, [task]);

    network = 'wifi';
    final done = Completer<void>();
    void listener() {
      if (task.status == DownloadStatus.finished && !done.isCompleted) {
        done.complete();
      }
    }

    manager.addListener(listener);
    addTearDown(() => manager.removeListener(listener));
    await WifiOnly.apply();
    await done.future.timeout(const Duration(seconds: 5));
    expect(manager.isWaitingWifi(task), isFalse);
  });

  Future<DownloadTaskModel> interrupted() async {
    final partial = File('${tmp.path}/x.part')..writeAsStringSync('abc');
    final task = DownloadTaskModel(
      name: 'b.txt',
      savePath: partial.path,
      sourceUrl: '$base/f/expired',
      sourceUri: 'cloudreve://my/b.txt',
      entity: 'v1',
      systemDownloads: true,
      totalSize: 6,
      status: DownloadStatus.failed,
    )..downloaded = 3;
    manager.tasks.add(task);
    return task;
  }

  test('已下完但未转存：续传时直接转存', () async {
    final task = await interrupted();
    File(task.savePath).writeAsStringSync('abcdef');
    task.totalSize = 0; // 进程被杀时未保存总大小
    await manager.retry(task);
    expect(task.error, isNull);
    expect(task.status, DownloadStatus.finished);
    expect(ranges, ['bytes=6-']);
    expect(File(task.savePath).readAsStringSync(), 'abcdef');
  });

  test('同时下载数有上限，全部完成', () async {
    peak = 0;
    await Future.wait([
      for (var i = 0; i < 20; i++)
        manager.startDownload('$i.txt', '$base/f/slow$i'),
    ]);
    expect(manager.tasks.map((t) => t.status).toSet(),
        {DownloadStatus.finished});
    expect(peak, DownloadManager.maxConcurrent);
  });

  test('下载中暂停后立即继续：最终完成', () async {
    final first = manager.startDownload('p.txt', '$base/f/slowpause');
    final task = manager.tasks.single;
    while (active == 0) {
      await Future.delayed(const Duration(milliseconds: 1));
    }
    manager.cancel(task);
    await Future.wait([manager.retry(task), first]);
    expect(task.error, isNull);
    expect(task.status, DownloadStatus.finished);
    expect(File(task.savePath).readAsStringSync(), 'slowpause');
  });

  test('链接过期后换新链接续传', () async {
    final task = await interrupted();
    await manager.retry(task);
    expect(task.error, isNull);
    expect(ranges, ['bytes=3-']);
    expect(File(task.savePath).readAsStringSync(), 'abcdef');
  });

  test('云端版本已变则从头下载', () async {
    final task = await interrupted();
    entity = 'v2';
    await manager.retry(task);
    expect(task.error, isNull);
    expect(ranges, [null]);
    expect(task.entity, 'v2');
    expect(File(task.savePath).readAsStringSync(), 'abcdef');
  });

  test('换链接期间暂停则不再下载', () async {
    final task = await interrupted();
    final running = manager.retry(task);
    manager.cancel(task);
    await running;
    expect(task.status, DownloadStatus.paused);
    expect(ranges, isEmpty);
  });
}
