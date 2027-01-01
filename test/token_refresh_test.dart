import 'dart:convert';
import 'dart:io';

import 'package:cloudpavilion/util/AuthState.dart';
import 'package:cloudpavilion/util/DioUtil.dart';
import 'package:cloudpavilion/util/TokenManager.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late HttpServer server;
  final hits = <String>[];
  // 旧 token 的应答状态、刷新接口的应答、新 token 是否被接受
  var expiredStatus = 200;
  var refreshStatus = 200;
  Object refreshBody = {};
  var acceptNew = true;

  final renewed = {
    'code': 0,
    'data': {
      'access_token': 'new',
      'refresh_token': 'r2',
      'access_expires': '2099-01-01T00:00:00Z',
      'refresh_expires': '2099-01-01T00:00:00Z',
    }
  };

  setUp(() async {
    HttpOverrides.global = null;
    hits.clear();
    expiredStatus = 200;
    refreshStatus = 200;
    refreshBody = renewed;
    acceptNew = true;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final res = req.response;
      final token = req.headers.value('authorization');
      hits.add('${req.uri.pathSegments.last} ${token ?? '-'}');
      res.headers.contentType = ContentType.json;
      if (req.uri.path.endsWith('/refresh')) {
        res.statusCode = refreshStatus;
        if (refreshBody is String) res.headers.contentType = ContentType.html;
        res.write(refreshBody is String ? refreshBody : jsonEncode(refreshBody));
      } else if (token == 'Bearer new' && acceptNew) {
        res.write('{"code":0,"data":"ok"}');
      } else {
        res.statusCode = expiredStatus;
        res.write('{"code":401,"msg":"Login required"}');
      }
      await res.close();
    });
    SharedPreferences.setMockInitialValues({
      'CurrentBaseUrl': 'http://127.0.0.1:${server.port}',
      'currentUserName': 'u',
      'isLogin': true,
    });
    FlutterSecureStorage.setMockInitialValues({
      'access_token': 'old',
      'refresh_token': 'r',
      'access_expires': '2099-01-01T00:00:00Z',
      'refresh_expires': '2099-01-01T00:00:00Z',
    });
    AuthState.isLoggedIn.value = true;
  });
  tearDown(() => server.close(force: true));

  Future<Object?> get() => DioUtil().request('/api/v4/file');

  for (final status in [200, 401]) {
    test('HTTP $status + 业务码 401：刷新后重放', () async {
      expiredStatus = status;
      expect(await get(), {'code': 0, 'data': 'ok'});
      expect(hits, ['file Bearer old', 'refresh -', 'file Bearer new']);
      expect(await TokenManager.getRefreshToken('http://127.0.0.1:${server.port}/'), 'r2');
    });
  }

  test('新 token 仍被拒绝：不循环刷新', () async {
    acceptNew = false;
    await expectLater(get(), throwsA(isA<DioException>()));
    expect(hits, ['file Bearer old', 'refresh -', 'file Bearer new']);
  });

  test('刷新时服务端故障 / 返回网页：保留登录态', () async {
    for (final (status, body) in [(502, {}), (200, '<html></html>')]) {
      refreshStatus = status;
      refreshBody = body;
      await expectLater(get(), throwsA(isA<DioException>()));
      expect(AuthState.isLoggedIn.value, isTrue);
      expect(await TokenManager.getRefreshToken('http://127.0.0.1:${server.port}/'), 'r');
    }
  });

  test('refresh token 被拒绝：退出登录', () async {
    refreshBody = {'code': 40020, 'msg': 'Failed to issue token pair'};
    await expectLater(get(), throwsA(isA<DioException>()));
    expect(AuthState.isLoggedIn.value, isFalse);
    expect(await TokenManager.getRefreshToken('http://127.0.0.1:${server.port}/'), '');
  });
}
