import 'dart:convert';
import 'dart:io';

import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/page/login/login.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _png =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==';

/// 假的 Cloudreve：记录注册 / 找回密码请求
class _Site {
  _Site({this.registerEnabled = true});

  final bool registerEnabled;
  final registers = <dynamic>[];
  final resets = <dynamic>[];
  var tickets = 0;
  late HttpServer server;

  String get url => 'http://127.0.0.1:${server.port}';

  Future<void> start() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final body = await utf8.decodeStream(req);
      final path = req.uri.path;
      Object res;
      switch (path) {
        case '/api/v4/site/config/basic':
          res = {
            'code': 0,
            'data': {'title': 'Test', 'captcha_type': 'normal'}
          };
        case '/api/v4/site/config/login':
          res = {
            'code': 0,
            // 服务端 omitempty：未开启时没有该字段
            'data': {
              if (registerEnabled) 'register_enabled': true,
              'reg_captcha': true,
              'forget_captcha': true,
            }
          };
        case '/api/v4/site/captcha':
          tickets++;
          res = {
            'code': 0,
            'data': {
              'ticket': 't$tickets',
              'image': 'data:image/png;base64,$_png'
            }
          };
        case '/api/v4/user':
          registers.add(jsonDecode(body));
          res = {'code': 0, 'data': {}};
        case '/api/v4/user/reset':
          resets.add(jsonDecode(body));
          res = {'code': 0};
        default:
          res = {'code': 0};
      }
      req.response.headers.contentType = ContentType.json;
      req.response.write(jsonEncode(res));
      await req.response.close();
    });
  }
}

Future<void> _until(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 100 && !done(); i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 50));
  }
  expect(done(), isTrue);
}

Future<void> _see(WidgetTester tester, Finder f) =>
    _until(tester, () => f.evaluate().isNotEmpty);

Future<_Site> _open(WidgetTester tester, _Site site) async {
  SharedPreferences.setMockInitialValues({});
  FlutterSecureStorage.setMockInitialValues({});
  HttpOverrides.global = null;
  tester.view.physicalSize = const Size(500, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.runAsync(site.start);
  await tester.pumpWidget(const MaterialApp(home: Login()));
  final fields = find.byType(TextField);
  await tester.enterText(fields.at(0), site.url);
  await tester.enterText(fields.at(1), 'a@b.co');
  await tester.enterText(fields.at(2), 'secret');
  return site;
}

Future<void> _close(WidgetTester tester, _Site site) async {
  await tester.runAsync(() => site.server.close(force: true));
  await tester.pump(const Duration(seconds: 20));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('注册：站点开启时弹表单，带验证码提交', (tester) async {
    final site = await _open(tester, _Site());

    await tester.tap(find.text(l10n.createAccount).first);
    await _see(tester, find.text(l10n.passwordConfirm));

    final dialogFields = find.byType(TextField);
    await tester.enterText(dialogFields.at(3), 'new@b.co');
    await tester.enterText(dialogFields.at(4), 'secret1');
    await tester.enterText(dialogFields.at(5), 'secret1');
    await _until(tester, () => site.tickets >= 1);
    await tester.enterText(dialogFields.at(6), ' ab12 ');

    await tester.tap(find.text(l10n.ok).last);
    await _until(tester, () => site.registers.isNotEmpty);
    expect(site.registers, [
      {
        'email': 'new@b.co',
        'password': 'secret1',
        'language': 'zh',
        'captcha': 'ab12',
        'ticket': 't1'
      }
    ]);
    await _see(tester, find.text(l10n.accountCreated));

    await _close(tester, site);
  });

  testWidgets('注册：两次密码不一致时不提交并提示', (tester) async {
    final site = await _open(tester, _Site());

    await tester.tap(find.text(l10n.createAccount).first);
    await _see(tester, find.text(l10n.passwordConfirm));
    final dialogFields = find.byType(TextField);
    await tester.enterText(dialogFields.at(3), 'new@b.co');
    await tester.enterText(dialogFields.at(4), 'secret1');
    await tester.enterText(dialogFields.at(5), 'secret2');
    await _until(tester, () => site.tickets >= 1);

    await tester.tap(find.text(l10n.ok).last);
    await _see(tester, find.text(l10n.passwordMismatch));
    expect(site.registers, isEmpty);

    await _close(tester, site);
  });

  testWidgets('注册：站点未开放时提示', (tester) async {
    final site = await _open(tester, _Site(registerEnabled: false));

    await tester.tap(find.text(l10n.createAccount).first);
    await _see(tester, find.text(l10n.registerDisabled));
    expect(site.registers, isEmpty);

    await _close(tester, site);
  });

  testWidgets('找回密码：邮箱 + 验证码后发送重设邮件', (tester) async {
    final site = await _open(tester, _Site());

    await tester.tap(find.text(l10n.forgotPassword).first);
    // 等输入弹窗打开（「确定」只存在于弹窗）
    await _see(tester, find.text(l10n.ok));
    // 输入弹窗默认预填登录页邮箱
    await tester.tap(find.text(l10n.ok).last);
    // 图形验证码弹窗（_AppInput 关闭后有一帧过渡）
    await _see(tester, find.text(l10n.captchaRequired));
    await _until(tester, () => site.tickets >= 1);
    await tester.enterText(find.byType(TextField).last, 'ab12');
    await tester.tap(find.text(l10n.ok).last);

    await _until(tester, () => site.resets.isNotEmpty);
    expect(site.resets, [
      {
        'email': 'a@b.co',
        'language': 'zh',
        'captcha': 'ab12',
        'ticket': 't1'
      }
    ]);
    await _see(tester, find.text(l10n.resetEmailSent));

    await _close(tester, site);
  });
}
