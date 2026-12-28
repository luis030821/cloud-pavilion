import 'dart:convert';
import 'dart:io';

import 'package:cloudpavilion/model/DownloadTaskModel.dart';
import 'package:cloudpavilion/util/DownloadManager.dart';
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
