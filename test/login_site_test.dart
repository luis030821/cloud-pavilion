import 'dart:convert';
import 'dart:io';

import 'package:cloudpavilion/config/AppTheme.dart';
import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/page/login/login.dart';
import 'package:cloudpavilion/util/TokenManager.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('un login fallido en otro servidor no cambia la sesión',
      (tester) async {
    const site = 'https://a.test';
    SharedPreferences.setMockInitialValues(
        {'CurrentBaseUrl': site, 'CurrentTitle': 'A', 'isLogin': true});
    FlutterSecureStorage.setMockInitialValues(
        {'access_token': 'ACCESS', 'token_site': site});
    HttpOverrides.global = null;

    final auth = <String?>[];
    late HttpServer other;
    await tester.runAsync(() async {
      other = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      other.listen((req) async {
        await req.drain<void>();
        auth.add(req.headers.value('authorization'));
        req.response.headers.contentType = ContentType.json;
        req.response.write(jsonEncode(req.uri.path == '/api/v4/session/token'
            ? {'code': 40001, 'msg': 'wrong password'}
            : {
                'code': 0,
                'data': {'title': 'B'}
              }));
        await req.response.close();
      });
    });

    await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: const Login(showBack: true)));
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'http://127.0.0.1:${other.port}');
    await tester.enterText(fields.at(1), 'a@b.co');
    await tester.enterText(fields.at(2), 'wrong');
    await tester.tap(find.text(l10n.logIn).last);
    for (var i = 0;
        i < 100 && find.text('wrong password').evaluate().isEmpty;
        i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 50));
    }

    expect(find.text('wrong password'), findsOneWidget);
    expect(auth, everyElement(isNull));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('CurrentBaseUrl'), site);
    expect(prefs.getString('CurrentTitle'), 'A');
    expect(await TokenManager.getAccessToken('$site/'), 'ACCESS');
    await tester.runAsync(() => other.close(force: true));
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });
}
