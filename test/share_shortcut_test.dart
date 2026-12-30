import 'dart:convert';
import 'dart:io';

import 'package:cloudpavilion/api/ShareApi.dart';
import 'package:cloudpavilion/model/FileItemModel.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('解析分享链接', () {
    expect(ShareApi.parseLink('https://x.com/s/abc'),
        (id: 'abc', password: null));
    expect(ShareApi.parseLink(' http://x.com/cloud/s/abc/p1 '),
        (id: 'abc', password: 'p1'));
    expect(
        ShareApi.parseLink(
            'https://x.com/home?path=cloudreve%3A%2F%2Fabc%3Ap1%40share'),
        (id: 'abc', password: 'p1'));
    expect(ShareApi.parseLink('https://x.com/home'), isNull);
    expect(ShareApi.parseLink('abc'), isNull);
  });

  test('创建快捷方式：单文件指向文件本身，内容走目标、操作走自身', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = null;
    Map<String, dynamic>? created;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final body = await utf8.decodeStream(req);
      if (req.uri.path == '/api/v4/file/create') created = jsonDecode(body);
      req.response.headers.contentType = ContentType.json;
      req.response.write(jsonEncode({
        'code': 0,
        'data': {
          'files': [
            {'path': 'cloudreve://abc:p%401@share/a.pdf'}
          ]
        }
      }));
      await req.response.close();
    });
    SharedPreferences.setMockInitialValues(
        {'CurrentBaseUrl': 'http://127.0.0.1:${server.port}'});
    FlutterSecureStorage.setMockInitialValues({});

    await ShareApi.createShortcut('cloudreve://my/Docs', 'abc', 'p@1', {
      'name': 'a.pdf',
      'source_type': 0,
      'owner': {'id': 'u1'},
    });
    expect(created!['uri'], 'cloudreve://my/Docs/a.pdf');
    expect(created!['type'], 'file');
    expect(created!['metadata'], {
      'sys:shared_redirect': 'cloudreve://abc:p%401@share/a.pdf',
      'sys:shared_owner': 'u1',
    });

    final item = FileItemModel.fromJson(
        {...created!, 'type': 0, 'name': 'a.pdf', 'path': created!['uri']});
    expect(item.path, 'cloudreve://my/Docs/a.pdf');
    expect(item.contentPath, 'cloudreve://abc:p%401@share/a.pdf');
    expect(item.followed.path, item.contentPath);
    expect(item.followed.isShortcut, isFalse);
    await server.close(force: true);
  });
}
