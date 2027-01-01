import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloudpavilion/page/login/login.dart';
import 'package:cloudpavilion/util/DioUtil.dart';
import 'package:cloudpavilion/util/ExternalOpener.dart';
import 'package:cloudpavilion/util/Session.dart';
import 'package:cloudpavilion/util/TokenManager.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('cerrar sesión borra el token guardado y lo revoca', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final revoked = Completer<String>();
    server.listen((req) async {
      final body = await utf8.decodeStream(req);
      revoked.complete('${req.method} ${req.uri.path} $body');
      await req.response.close();
    });
    final site = 'http://127.0.0.1:${server.port}';
    SharedPreferences.setMockInitialValues({
      'CurrentBaseUrl': site,
      'currentUserName': 'u',
      'isLogin': true,
      'accounts': [
        jsonEncode({'siteUrl': site, 'userName': 'u', 'token': {}})
      ],
    });
    FlutterSecureStorage.setMockInitialValues({'refresh_token': 'R'});
    await TokenManager.saveSnapshot(
        siteUrl: site, userName: 'u', token: {'refresh_token': 'R'});

    await endSession(site, 'u');

    expect(await TokenManager.readSnapshot(site, 'u'), isNull);
    expect(await TokenManager.getRefreshToken('$site/'), '');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('accounts')!.single, isNot(contains('token')));
    expect(await revoked.future,
        'DELETE /api/v4/session/token {"refresh_token":"R"}');
    await server.close(force: true);
  });

  test('cerrar sesión borra las copias, salvo las no subidas', () async {
    final root = await Directory.systemTemp.createTemp('copies');
    Future<File> copy(String id, String account, {required bool edited}) async {
      final file = File('${root.path}/$id/a.txt');
      await file.create(recursive: true);
      await file.writeAsString('x');
      final stat = await file.stat();
      await File('${root.path}/$id.json').writeAsString(jsonEncode({
        'account': account,
        'name': 'a.txt',
        'sig': edited
            ? 'antes'
            : '${stat.size}|${stat.modified.millisecondsSinceEpoch}',
      }));
      return file;
    }

    final clean = await copy('1', 's|u', edited: false);
    final edited = await copy('2', 's|u', edited: true);
    final other = await copy('3', 's|v', edited: false);

    await removeLocalCopies('s|u', root: root);

    expect(clean.existsSync(), isFalse);
    expect(edited.existsSync(), isTrue);
    expect(other.existsSync(), isTrue);
    await root.delete(recursive: true);
  });

  test('en Windows un ejecutable abre su carpeta', () {
    for (final name in ['a.exe', 'a.LNK', 'a.hta', 'a.exe. ']) {
      expect(openTarget('/d/$name', windows: true), Directory('/d').uri,
          reason: name);
    }
    expect(openTarget('/d/a.pdf', windows: true), Uri.file('/d/a.pdf'));
    expect(openTarget('/d/a.exe', windows: false), Uri.file('/d/a.exe'));
  });

  test('una redirección no lleva el token a otro servidor', () async {
    var reached = false;
    final other = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    other.listen((r) {
      reached = true;
      r.response.close();
    });
    final site = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    site.listen((r) =>
        r.response.redirect(Uri.parse('http://127.0.0.1:${other.port}/x')));
    SharedPreferences.setMockInitialValues(
        {'CurrentBaseUrl': 'http://127.0.0.1:${site.port}'});
    FlutterSecureStorage.setMockInitialValues(
        {'access_token': 'S', 'access_expires': '2099-01-01T00:00:00'});

    await expectLater(DioUtil().request('/api/v4/user/me'), throwsA(anything));

    expect(reached, isFalse);
    await other.close(force: true);
    await site.close(force: true);
  });

  test('los tokens solo van al servidor que los emitió', () async {
    HttpOverrides.global = null;
    final seen = <String>[];
    final other = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    other.listen((req) async {
      final body = await utf8.decodeStream(req);
      seen.add('${req.headers.value('authorization')} '
          '${req.headers.value('x-cloudreve-token')} $body');
      req.response.headers.contentType = ContentType.json;
      req.response.write('{"code":401}');
      await req.response.close();
    });
    final site = 'http://127.0.0.1:${other.port}';
    SharedPreferences.setMockInitialValues(
        {'CurrentBaseUrl': site, 'currentUserName': 'u', 'isLogin': true});
    FlutterSecureStorage.setMockInitialValues({});
    // Caducado: fuerza además el intento de refresco
    await TokenManager.saveTokens(
        siteUrl: 'http://a.test',
        accessToken: 'ACCESS',
        refreshToken: 'REFRESH',
        accessExpires: DateTime(2000),
        refreshExpires: DateTime(2099));

    await expectLater(DioUtil().request('/api/v4/user/me'), throwsA(anything));

    expect(seen, ['null null ']);
    await other.close(force: true);
  });

  test('una sesión antigua queda ligada a su cuenta guardada', () async {
    SharedPreferences.setMockInitialValues({
      'CurrentBaseUrl': 'https://b.test',
      'userInfo': jsonEncode({'siteUrl': 'https://A.test:443/drive'}),
    });
    FlutterSecureStorage.setMockInitialValues({'access_token': 'OLD'});

    Future<String> to(String url) => TokenManager.getAccessToken(url);

    expect(await to('https://a.test/drive/api'), 'OLD');
    expect(await to('https://b.test/api'), '');
    expect(await to('https://a.test/other'), '');
    expect(await to('http://a.test/drive/api'), '');
  });

  test('avisa de http salvo en este equipo', () {
    expect(isInsecureSite('http://192.168.1.5'), isTrue);
    expect(isInsecureSite('http://127.0.0.1:5212'), isFalse);
    expect(isInsecureSite('https://a.com'), isFalse);
  });
}
