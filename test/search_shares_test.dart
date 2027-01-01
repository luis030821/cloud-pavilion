import 'dart:convert';
import 'dart:io';

import 'package:cloudpavilion/api/ShareApi.dart';
import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/page/index/search.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late HttpServer server;
  var failSearch = true;

  Future<void> serve() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final q = req.uri.queryParameters;
      Object res;
      if (req.uri.path == '/api/v4/share') {
        final second = q['next_page_token'] == 't2';
        res = {
          'code': 0,
          'data': {
            'shares': List.filled(second ? 1 : 100, {'id': 'x'}),
            'pagination': {'next_token': second ? '' : 't2'},
          }
        };
      } else {
        res = failSearch
            ? {'code': 500, 'msg': 'boom'}
            : {
                'code': 0,
                'data': {'files': []}
              };
      }
      req.response.headers.contentType = ContentType.json;
      req.response.write(jsonEncode(res));
      await req.response.close();
    });
    SharedPreferences.setMockInitialValues(
        {'CurrentBaseUrl': 'http://127.0.0.1:${server.port}'});
    FlutterSecureStorage.setMockInitialValues({});
    HttpOverrides.global = null;
  }

  testWidgets('分享列表翻页取完', (tester) async {
    await tester.runAsync(() async {
      await serve();
      expect(await ShareApi.listMyShares(), hasLength(101));
      await server.close(force: true);
    });
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('搜索失败显示错误并可重试，最近搜索持久化', (tester) async {
    await tester.runAsync(serve);

    Future<void> waitFor(Finder f) async {
      for (var i = 0; i < 100 && f.evaluate().isEmpty; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(f, findsOneWidget);
    }

    await tester.pumpWidget(const MaterialApp(home: SearchPage()));
    await tester.enterText(find.byType(TextField), 'informe');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await waitFor(find.text(l10n.retry));
    expect(find.text(l10n.noSearchResults), findsNothing);

    failSearch = false;
    await tester.tap(find.text(l10n.retry));
    await waitFor(find.text(l10n.noSearchResults));

    // 重新进入页面仍能看到最近搜索
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(const MaterialApp(home: SearchPage()));
    await waitFor(find.text('informe'));
    await tester.runAsync(() => server.close(force: true));
    // 连接池的保活计时器最长 60s，需走到期再收尾
    await tester.pump(const Duration(seconds: 70));
  });
}
