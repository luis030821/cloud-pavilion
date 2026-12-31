import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloudpavilion/model/UploadTaskModel.dart';
import 'package:cloudpavilion/util/UploadManager.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final manager = UploadManager.instance;
  late HttpServer server;
  late Directory tmp;
  late File source;
  final log = <String>[];
  final created = <Map>[];
  // 非 null 时第二个分片挂起，直到完成
  Completer<void>? hold;
  late Completer<void> held;

  setUp(() async {
    HttpOverrides.global = null;
    log.clear();
    created.clear();
    manager.tasks.clear();
    tmp = await Directory.systemTemp.createTemp('upload');
    source = await File('${tmp.path}/a.txt').writeAsString('abcdef');
    hold = Completer();
    held = Completer();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final body = await utf8.decodeStream(req);
      final res = req.response;
      Object data = {};
      if (req.method == 'PUT') {
        created.add(jsonDecode(body));
        data = {
          'session_id': 's${created.length}',
          'chunk_size': 3,
          'expires': 4000000000
        };
      } else {
        log.add('${req.method} ${req.uri.pathSegments.skip(4).join('/')} '
            '${req.method == 'POST' ? body : ''}');
        if (req.uri.path.endsWith('/1') && hold != null) {
          if (!held.isCompleted) held.complete();
          await hold!.future;
        }
      }
      res.headers.contentType = ContentType.json;
      res.write(jsonEncode({'code': 0, 'data': data}));
      await res.close();
    });
    SharedPreferences.setMockInitialValues(
        {'CurrentBaseUrl': 'http://127.0.0.1:${server.port}'});
    FlutterSecureStorage.setMockInitialValues({});
  });
  tearDown(() async {
    await server.close(force: true);
    await tmp.delete(recursive: true);
  });

  /// 上传到第二个分片时暂停
  Future<UploadTaskModel> paused() async {
    await manager.startUpload(
        name: 'a.txt',
        uri: 'cloudreve://my/a.txt',
        sourcePath: source.path,
        size: 6);
    await held.future;
    final task = manager.tasks.single;
    manager.cancel(task);
    return task;
  }

  Future<void> settled(UploadTaskModel task) async {
    while (task.status == UploadStatus.uploading) {
      await Future.delayed(const Duration(milliseconds: 5));
    }
  }

  test('暂停后立即继续：从断点续传并完成', () async {
    final task = await paused();
    hold = null;
    await manager.retry(task);
    await settled(task);
    expect(task.error, isNull);
    expect(task.status, UploadStatus.finished);
    expect(log, ['POST s1/0 abc', 'POST s1/1 def', 'POST s1/1 def']);
    expect(created.single['last_modified'],
        source.statSync().modified.millisecondsSinceEpoch);
  });

  test('暂停期间源文件已修改：释放旧会话并从头上传', () async {
    final task = await paused();
    hold = null;
    await source.writeAsString('ABCDEFG');
    await manager.retry(task);
    await settled(task);
    expect(task.status, UploadStatus.finished);
    expect(created.map((e) => e['size']), [6, 7]);
    expect(log.skip(2), [
      'DELETE  ',
      'POST s2/0 ABC',
      'POST s2/1 DEF',
      'POST s2/2 G',
    ]);
  });
}
