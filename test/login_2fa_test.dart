import 'dart:convert';
import 'dart:io';

import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/page/login/login.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('203 时询问验证码，验证码错误可重试，取消则停留在登录页', (tester) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    HttpOverrides.global = null; // 允许访问本地假服务器

    final otpBodies = <dynamic>[];
    late HttpServer server;
    await tester.runAsync(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) async {
        final body = await utf8.decodeStream(req);
        Object res;
        if (req.uri.path == '/api/v4/session/token/2fa') {
          otpBodies.add(jsonDecode(body));
          res = {'code': 40022, 'msg': 'Incorrect 2FA code'};
        } else if (req.uri.path == '/api/v4/session/token') {
          res = {'code': 203, 'data': 'sess-1'};
        } else {
          res = {
            'code': 0,
            'data': {'title': 'Test'}
          };
        }
        req.response.headers.contentType = ContentType.json;
        req.response.write(jsonEncode(res));
        await req.response.close();
      });
    });

    Future<void> waitFor(Finder f) async {
      for (var i = 0; i < 100 && f.evaluate().isEmpty; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(f, findsOneWidget);
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(const MaterialApp(home: Login()));
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'http://127.0.0.1:${server.port}');
    await tester.enterText(fields.at(1), 'a@b.co');
    await tester.enterText(fields.at(2), 'secret');
    await tester.tap(find.text(l10n.logIn).last);

    await waitFor(find.text(l10n.twoFactorHint));
    await tester.enterText(find.byType(TextField).last, '123 456');
    await tester.tap(find.text(l10n.ok));

    await waitFor(find.text(l10n.twoFactorWrongCode));
    expect(otpBodies, [
      {'otp': '123456', 'session_id': 'sess-1'}
    ]);

    await tester.tap(find.text(l10n.cancel));
    await tester.pumpAndSettle();
    expect(find.text(l10n.twoFactorTitle), findsNothing);
    expect(find.byType(Login), findsOneWidget);
    await tester.runAsync(() => server.close(force: true));
    // 让 HttpClient 的 keep-alive 定时器到期
    await tester.pump(const Duration(seconds: 5));
  });
}
