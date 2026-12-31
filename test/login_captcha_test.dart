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

/// 假的 Cloudreve：记录请求路径与登录请求体
class _Site {
  _Site({this.captcha = true, this.type = 'normal'});

  final bool captcha;
  final String type;
  bool brokenImage = false;
  bool brokenConfig = false;
  Map<String, Object?> loginReply = {'code': 40026, 'msg': 'CAPTCHA not match.'};
  final paths = <String>[];
  final logins = <dynamic>[];
  final otps = <dynamic>[];
  var tickets = 0;
  late HttpServer server;

  String get url => 'http://127.0.0.1:${server.port}';

  Future<void> start() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final body = await utf8.decodeStream(req);
      final path = req.uri.path;
      paths.add(path);
      Object res;
      switch (path) {
        case '/api/v4/site/config/basic':
          res = {
            'code': 0,
            'data': {'title': 'Test', 'captcha_type': type}
          };
        case '/api/v4/site/config/login':
          res = brokenConfig
              ? {'code': 500, 'msg': 'boom'}
              : {
                  'code': 0,
                  // 服务端 omitempty：未开启时没有该字段
                  'data': {if (captcha) 'login_captcha': true}
                };
        case '/api/v4/site/captcha':
          tickets++;
          res = {
            'code': 0,
            'data': {
              'ticket': 't$tickets',
              'image': brokenImage
                  ? 'data:image/png;base64,???'
                  : 'data:image/png;base64,$_png'
            }
          };
        case '/api/v4/session/token':
          logins.add(jsonDecode(body));
          res = loginReply;
        default:
          otps.add(jsonDecode(body));
          res = {'code': 40022, 'msg': 'Incorrect 2FA code'};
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
  HttpOverrides.global = null; // 允许访问本地假服务器
  // 窄屏：appSnack 在宽屏设 width，需要应用主题的 floating 行为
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

Future<void> _submit(WidgetTester tester) async {
  await tester.ensureVisible(find.text(l10n.logIn).last);
  await tester.tap(find.text(l10n.logIn).last);
}

Future<void> _close(WidgetTester tester, _Site site) async {
  await tester.runAsync(() => site.server.close(force: true));
  // 让 SnackBar 和 HttpClient 的 keep-alive 定时器到期
  await tester.pump(const Duration(seconds: 20));
  await tester.pumpAndSettle();
}

Finder get _image => find.bySemanticsLabel(l10n.captchaImageLabel);
Finder get _answer => find.byType(TextField).at(3);

void main() {
  test('normalizeSiteUrl: añade https, recorta y rechaza lo inválido', () {
    expect(normalizeSiteUrl(' minube.com/ '), 'https://minube.com');
    expect(normalizeSiteUrl('minube.com:5212'), 'https://minube.com:5212');
    expect(normalizeSiteUrl('http://192.168.1.5/'), 'http://192.168.1.5');
    expect(normalizeSiteUrl(''), isNull);
    expect(normalizeSiteUrl('https://'), isNull);
  });

  testWidgets('需要验证码：显示图片、点图刷新、带字段登录，失败后换图', (tester) async {
    final semantics = tester.ensureSemantics();
    final site = await _open(tester, _Site());

    await _submit(tester);
    await _see(tester, _image);
    expect(site.logins, isEmpty);
    expect(find.text(l10n.captchaRequired), findsOneWidget);

    await tester.ensureVisible(_image);
    await tester.tap(_image);
    await _until(tester, () => site.tickets == 2);
    await _see(tester, _image);

    await tester.enterText(_answer, ' ab12 ');
    // 键盘回车即可提交
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await _until(tester, () => site.tickets == 3);
    expect(site.logins, [
      {'email': 'a@b.co', 'password': 'secret', 'captcha': 'ab12', 'ticket': 't2'}
    ]);
    await _see(tester, _image);
    expect(tester.widget<TextField>(_answer).controller!.text, isEmpty);
    semantics.dispose();
    await _close(tester, site);
  });

  testWidgets('验证码后接两步验证；取消后需用新 ticket', (tester) async {
    final site = await _open(tester, _Site());
    site.loginReply = {'code': 203, 'data': 'sess-1'};

    await _submit(tester);
    await _see(tester, find.byType(Image));
    await tester.enterText(_answer, 'ab12');
    await _submit(tester);
    await _see(tester, find.text(l10n.twoFactorHint));
    await tester.enterText(find.byType(TextField).last, '123456');
    await tester.tap(find.text(l10n.ok));
    await _see(tester, find.text(l10n.twoFactorWrongCode));
    expect(site.otps, [
      {'otp': '123456', 'session_id': 'sess-1'}
    ]);
    expect(site.logins.single['ticket'], 't1');
    expect(site.tickets, 2);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text(l10n.cancel));
    await _until(tester, () => find.text(l10n.twoFactorTitle).evaluate().isEmpty);
    await _close(tester, site);
  });

  testWidgets('无验证码站点：一次提交直接登录，请求体不变', (tester) async {
    final site = await _open(tester, _Site(captcha: false));
    await _submit(tester);
    await _see(tester, find.text('CAPTCHA not match.'));
    expect(site.logins, [
      {'email': 'a@b.co', 'password': 'secret'}
    ]);
    expect(find.byType(TextField), findsNWidgets(3));
    expect(site.tickets, 0);
    await _close(tester, site);
  });

  testWidgets('配置查询失败不阻塞登录', (tester) async {
    final site = _Site()..brokenConfig = true;
    await _open(tester, site);
    await _submit(tester);
    await _until(tester, () => site.logins.isNotEmpty);
    expect((site.logins.single as Map).containsKey('ticket'), isFalse);
    await _close(tester, site);
  });

  testWidgets('不支持的验证码类型：提示且不登录、不改当前站点', (tester) async {
    final site = await _open(tester, _Site(type: 'turnstile'));
    await _submit(tester);
    await _see(tester, find.text(l10n.captchaUnsupported));
    expect(site.logins, isEmpty);
    expect(site.tickets, 0);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('CurrentBaseUrl'), isNull);
    await _close(tester, site);
  });

  testWidgets('图片加载失败显示重试', (tester) async {
    final site = _Site()..brokenImage = true;
    await _open(tester, site);
    final retry = find.textContaining(l10n.captchaLoadFailed);
    await _submit(tester);
    await _see(tester, retry);
    site.brokenImage = false;
    await tester.ensureVisible(retry);
    await tester.tap(retry);
    await _see(tester, find.byType(Image));
    expect(tester.takeException(), isNull);
    await _close(tester, site);
  });
}
