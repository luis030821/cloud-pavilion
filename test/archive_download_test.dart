import 'dart:async';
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
  // 空 ZIP（仅中央目录结束记录）
  final zip = [0x50, 0x4B, 0x05, 0x06, ...List.filled(18, 0)];
  late HttpServer server;
  late Directory tmp;
  final log = <String>[];
  // 申请打包链接时返回的业务码
  var code = 0;
  var expired = false;
  // 非 null 时首次下载发出一半后挂起
  Completer<void>? hold;

  setUp(() async {
    HttpOverrides.global = null;
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    log.clear();
    code = 0;
    expired = false;
    hold = null;
    manager.tasks.clear();
    tmp = await Directory.systemTemp.createTemp('zip_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (call) async => '${tmp.path}/${call.method}');
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final base = 'http://127.0.0.1:${server.port}';
    var links = 0;
    SharedPreferences.setMockInitialValues({'CurrentBaseUrl': base});
    FlutterSecureStorage.setMockInitialValues({});
    server.listen((req) async {
      final body = await utf8.decodeStream(req);
      final res = req.response;
      if (req.uri.path.startsWith('/zip/')) {
        log.add('GET ${req.uri.path} ${req.headers.value('range')}');
        if (expired) {
          res.headers.contentType = ContentType.json;
          res.write('{"code":40020,"msg":"signature expired"}');
        } else {
          // 不设 Content-Length：与服务端流式响应一致
          res.bufferOutput = false;
          res.add(zip.sublist(0, 4));
          await res.flush();
          final wait = hold;
          hold = null;
          if (wait != null) await wait.future;
          res.add(zip.sublist(4));
        }
      } else {
        log.add('${req.method} ${req.uri.path} $body');
        res.headers.contentType = ContentType.json;
        res.write(jsonEncode({
          'code': code,
          'data': {
            'urls': [
              {'url': '$base/zip/${++links}'}
            ]
          },
        }));
      }
      try {
        await res.close();
      } catch (_) {} // 客户端已断开
    });
  });

  tearDown(() async {
    debugDefaultTargetPlatformOverride = null;
    await server.close(force: true);
    await tmp.delete(recursive: true);
  });

  Future<void> settled(DownloadTaskModel task) async {
    while (task.status == DownloadStatus.downloading) {
      await Future.delayed(const Duration(milliseconds: 5));
    }
  }

  const request =
      'POST /api/v4/file/url {"uris":["cloudreve://my/dir"],"archive":true}';

  Future<DownloadTaskModel> start() async {
    expect(await manager.startArchiveDownload('dir.zip', 'cloudreve://my/dir'),
        isTrue);
    return manager.tasks.single;
  }

  test('流式打包：只申请链接不建打包任务；暂停后换新链接从头下载', () async {
    final release = hold = Completer();
    final task = await start();
    while (task.downloaded == 0) {
      await Future.delayed(const Duration(milliseconds: 5));
    }
    expect(task.totalSize, -1);
    expect(task.progress, 0);
    manager.cancel(task);
    release.complete();
    await manager.retry(task);
    await settled(task);

    expect(task.error, isNull);
    expect(task.status, DownloadStatus.finished);
    expect(log, [request, 'GET /zip/1 null', request, 'GET /zip/2 null']);
    expect(File(task.savePath).readAsBytesSync(), zip);
    expect(task.totalSize, zip.length);
    expect(task.downloaded, zip.length);
  });

  test('链接过期返回 JSON：判为失败，重试换链接', () async {
    expired = true;
    final task = await start();
    await settled(task);
    expect(task.status, DownloadStatus.failed);
    expect(task.downloaded, 0);

    expired = false;
    // 重启后恢复的记录同样按打包下载处理
    final restored = DownloadTaskModel.fromJson(task.toJson());
    manager.tasks
      ..clear()
      ..add(restored);
    await manager.retry(restored);
    expect(restored.status, DownloadStatus.finished);
  });

  test('没有打包下载权限：返回 false，不记录任务；其它错误抛出', () async {
    code = 40007;
    expect(await manager.startArchiveDownload('dir.zip', 'cloudreve://my/dir'),
        isFalse);
    expect(manager.tasks, isEmpty);
    code = 40001;
    await expectLater(
        manager.startArchiveDownload('dir.zip', 'cloudreve://my/dir'),
        throwsA(anything));
  });
}
