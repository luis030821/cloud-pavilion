import 'dart:convert';
import 'dart:io';

import 'package:cloudpavilion/util/PhotoBackup.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('备份：不重复上传，同名不同内容另存，从不覆盖或删除', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = null;
    final dir = await Directory.systemTemp.createTemp('backup');
    final file = await File('${dir.path}/a.jpg').writeAsBytes([1, 2, 3]);
    // 云端已有：same.jpg 同大小，other.jpg 大小不同
    final remote = {'same.jpg': 3, 'other.jpg': 99};
    final uploaded = <String>[];
    final named = <String>[];
    final dates = <Object?>{};
    final methods = <String>{};
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final body = await utf8.decodeStream(req);
      methods.add(req.method);
      Object res = {'code': 0};
      if (req.uri.path == '/api/v4/file/upload') {
        final name = (jsonDecode(body)['uri'] as String).split('/').last;
        dates.add(jsonDecode(body)['last_modified']);
        res = remote.containsKey(name)
            ? {'code': 40004, 'msg': 'exists'}
            : {
                'code': 0,
                'data': {'session_id': name, 'chunk_size': 0}
              };
      } else if (req.uri.path == '/api/v4/file/info') {
        final name = req.uri.queryParameters['uri']!.split('/').last;
        res = {
          'code': 0,
          'data': {'size': remote[name]}
        };
      } else {
        uploaded.add(req.uri.pathSegments[req.uri.pathSegments.length - 2]);
      }
      req.response.headers.contentType = ContentType.json;
      req.response.write(jsonEncode(res));
      await req.response.close();
    });
    SharedPreferences.setMockInitialValues({
      'CurrentBaseUrl': 'http://127.0.0.1:${server.port}',
      'isLogin': true,
    });
    FlutterSecureStorage.setMockInitialValues({});

    final items = <BackupItem>[
      for (final (id, name) in [
        ('1', 'new.jpg'),
        ('2', 'same.jpg'),
        ('3', 'other.jpg')
      ])
        (
          id: id,
          name: () async {
            named.add(name);
            return name;
          },
          taken: DateTime.fromMillisecondsSinceEpoch(1234567890000),
          file: () async => file
        ),
    ];
    expect(await PhotoBackup.backup(items, 'cloudreve://my/Backup'), isNull);
    expect(uploaded, ['new.jpg', 'other_3.jpg']);

    expect(dates, {1234567890000}); // 拍摄时间，而非上传时间

    uploaded.clear();
    named.clear();
    expect(await PhotoBackup.backup(items, 'cloudreve://my/Backup'), isNull);
    expect(uploaded, isEmpty);
    expect(named, isEmpty); // 已备份的不再查询名称
    expect(methods, isNot(contains('DELETE')));

    await server.close(force: true);
    await dir.delete(recursive: true);
  });
}
