import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cloudpavilion/api/StorageUploader.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late HttpServer server;
  late String base;
  final log = <String>[];
  // OneDrive 已收到的字节数；S3 合并后首次通知 Cloudreve 是否失败
  var received = 0;
  var failCallback = false;
  // 接下来以 503 应答的请求数；各请求的 Content-Length
  var failures = 0;
  final lengths = <int>[];

  setUp(() async {
    HttpOverrides.global = null;
    log.clear();
    lengths.clear();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    base = 'http://127.0.0.1:${server.port}';
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({'CurrentBaseUrl': base});
    server.listen((req) async {
      final body = await utf8.decodeStream(req);
      final range = req.headers.value('content-range');
      log.add('${req.method} ${req.uri.path} ${range ?? body}');
      lengths.add(req.contentLength);
      final res = req.response;
      if (failures > 0) {
        failures--;
        res.statusCode = 503;
        await res.close();
        return;
      }
      res.headers.contentType = ContentType.json;
      if (req.uri.path == '/od') {
        final from = int.tryParse(range?.split(RegExp('[ -]'))[1] ?? '');
        if (from != null && from != received) res.statusCode = 416;
        res.write('{"nextExpectedRanges":["$received-"]}');
      } else if (req.uri.path.startsWith('/api')) {
        res.write('{"code":${failCallback ? 50000 : 0}}');
        failCallback = false;
      } else {
        res.headers.set('etag', '"e${req.uri.path}"');
      }
      await res.close();
    });
  });
  tearDown(() => server.close(force: true));

  Uint8List bytes(String s) => Uint8List.fromList(utf8.encode(s));

  test('S3：直传分片，合并一次后通知；通知失败重试时不再合并', () async {
    final up = StorageUploader({
      'session_id': 'id',
      'callback_secret': 'key',
      'chunk_size': 3,
      'storage_policy': {'type': 's3'},
      'upload_urls': ['$base/p1', '$base/p2'],
      'completeURL': '$base/done',
    }, 5);
    await up.sendChunk(0, bytes('abc'));
    await up.sendChunk(1, bytes('de'));
    failCallback = true;
    await expectLater(up.finish(), throwsException);
    // 持久化后恢复
    await StorageUploader(jsonDecode(jsonEncode(up.session)), 5).finish();
    expect(log, [
      'PUT /p1 abc',
      'PUT /p2 de',
      'POST /done <CompleteMultipartUpload>'
          '<Part><PartNumber>1</PartNumber><ETag>"e/p1"</ETag></Part>'
          '<Part><PartNumber>2</PartNumber><ETag>"e/p2"</ETag></Part>'
          '</CompleteMultipartUpload>',
      'GET /api/v4/callback/s3/id/key ',
      'GET /api/v4/callback/s3/id/key ',
    ]);
  });

  test('不分片的文件以流发送并带长度；5xx 时从头重发', () async {
    final dir = await Directory.systemTemp.createTemp('upload');
    addTearDown(() => dir.delete(recursive: true));
    final file = await File('${dir.path}/a').writeAsString('abcdef');
    failures = 1;
    for (final type in ['local', 's3']) {
      await StorageUploader({
        'session_id': 'id',
        'chunk_size': 0,
        'storage_policy': {'type': type},
        'upload_urls': ['$base/p1'],
      }, 6).sendChunk(0, file);
    }
    expect(log, [
      'POST /api/v4/file/upload/id/0 abcdef',
      'POST /api/v4/file/upload/id/0 abcdef',
      'PUT /p1 abcdef',
    ]);
    expect(lengths, [6, 6, 6]);
  });

  test('OneDrive：续传时从服务端期望的位置继续', () async {
    received = 4;
    final up = StorageUploader({
      'session_id': 'id',
      'callback_secret': 'key',
      'chunk_size': 3,
      'storage_policy': {'type': 'onedrive'},
      'upload_urls': ['$base/od'],
    }, 6);
    await up.sendChunk(0, bytes('abc')); // 已全部收到，跳过
    await up.sendChunk(1, bytes('def')); // 只补后两个字节
    expect(log.where((e) => e.startsWith('PUT')), [
      'PUT /od bytes 0-2/6',
      'PUT /od bytes 3-5/6',
      'PUT /od bytes 4-5/6',
    ]);
  });

  test('本机存储或开启中转时不直传', () {
    bool direct(Map policy) =>
        StorageUploader({'storage_policy': policy}, 1).isDirect;
    expect(direct({'type': 'local'}), isFalse);
    expect(direct({'type': 's3', 'relay': true}), isFalse);
    expect(direct({'type': 's3'}), isTrue);
  });
}
