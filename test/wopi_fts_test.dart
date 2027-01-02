import 'dart:convert';
import 'dart:io';

import 'package:cloudpavilion/api/FileApi.dart';
import 'package:cloudpavilion/config/AppWidgets.dart';
import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/page/index/search.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 假站点：explorer 配置（全文搜索 + WOPI 查看器）、查看会话、全文搜索
class _Site {
  var sessions = 0;
  late HttpServer server;

  String get url => 'http://127.0.0.1:${server.port}';

  Future<void> start({
    bool fts = true,
    Map<String, Object?>? mapping,
  }) async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      await utf8.decodeStream(req);
      final path = req.uri.path;
      Object res;
      switch (path) {
        case '/api/v4/site/config/explorer':
          res = {
            'code': 0,
            'data': {
              if (fts) 'full_text_search': true,
              'file_viewers': [
                {
                  'viewers': [
                    {
                      'id': 'wopi1',
                      'type': 'wopi',
                      'exts': ['docx'],
                    },
                    {
                      'id': 'wopi2',
                      'type': 'wopi',
                      'disabled': true,
                      'exts': ['docx'],
                    },
                  ],
                }
              ],
              if (mapping != null) 'default_viewer_mapping': mapping,
            }
          };
        case '/api/v4/file/viewerSession':
          sessions++;
          res = {
            'code': 0,
            'data': {
              'session': {'access_token': 'tok123', 'expires': 1700000000000},
              'wopi_src':
                  'https://office.example/p/x?WOPISrc=https%3A%2F%2Fs%2Fw'
                  '&lang=lng&THEME_ID=darkmode',
            }
          };
        case '/api/v4/file/search':
          res = {
            'code': 0,
            'data': {
              'hits': [
                {
                  'file': {
                    'type': 0,
                    'id': 'f1',
                    'name': 'notes.txt',
                    'size': 12,
                    'path': 'cloudreve://my/notes.txt',
                  },
                  'content': 'the quick brown  fox',
                }
              ],
              'total': 1,
            }
          };
        default:
          res = {'code': 0, 'data': {}};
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

Future<void> _env(_Site site) async {
  SharedPreferences.setMockInitialValues({
    'CurrentBaseUrl': site.url,
    'currentUserName': 'u',
  });
  FlutterSecureStorage.setMockInitialValues({});
  HttpOverrides.global = null;
}

void main() {
  test('buildWopiUrl：填入语言与主题占位符并追加 token，保留 WOPISrc', () {
    // 服务端处理过的动作地址：lang/UI_LLCC/DC_LLCC='lng'，THEME_ID='darkmode'
    final url = FileApi.buildWopiUrl(
      'https://office.example/p/x?WOPISrc=https%3A%2F%2Fs%2Fw'
      '&lang=lng&UI_LLCC=lng&DC_LLCC=lng&THEME_ID=darkmode',
      {'access_token': 'tok123', 'expires': 1700000000000},
      dark: true,
      lang: 'zh-CN',
    );
    final u = Uri.parse(url);
    expect(u.host, 'office.example');
    expect(u.queryParameters['WOPISrc'], 'https://s/w');
    expect(u.queryParameters['lang'], 'zh-cn');
    expect(u.queryParameters['UI_LLCC'], 'zh-cn');
    expect(u.queryParameters['DC_LLCC'], 'zh-cn');
    expect(u.queryParameters['THEME_ID'], '2');
    expect(u.queryParameters['access_token'], 'tok123');
    expect(u.queryParameters['access_token_ttl'], '1700000000000');
  });

  test('WOPI：按映射选择查看器，创建会话并拼出打开地址', () async {
    final site = _Site();
    await site.start(mapping: {'docx': 'wopi2'});
    await _env(site);
    addTearDown(() => site.server.close(force: true));

    expect(await FileApi.hasOfficeViewer('docx'), isTrue);
    expect(await FileApi.hasOfficeViewer('txt'), isFalse);

    final url = await FileApi.openInOfficeUrl('cloudreve://my/a.docx', 'docx',
        dark: false, lang: 'en');
    expect(url, isNotNull);
    final u = Uri.parse(url!);
    expect(u.host, 'office.example');
    expect(u.queryParameters['access_token'], 'tok123');
    expect(u.queryParameters['THEME_ID'], '1');
    expect(u.queryParameters['lang'], 'en');
    expect(site.sessions, 1);
  });

  test('全文搜索开关与结果', () async {
    final site = _Site();
    await site.start();
    await _env(site);
    addTearDown(() => site.server.close(force: true));

    expect(await FileApi.isFtsEnabled(), isTrue);
    final data = await FileApi.searchFullText('hola');
    expect(data['total'], 1);
    expect((data['hits'] as List).first['file']['name'], 'notes.txt');
  });

  testWidgets('搜索页：站点启用时显示内容搜索并展示片段', (tester) async {
    final site = _Site();
    await site.start();
    await _env(site);

    await tester.pumpWidget(const MaterialApp(home: SearchPage()));
    await _see(tester, find.text(l10n.searchContent));

    await tester.tap(find.text(l10n.searchContent));
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, 'hola');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await _until(tester, () => find.byType(FileRow).evaluate().isNotEmpty);
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('notes.txt'), findsOneWidget);
    expect(find.text('the quick brown fox'), findsOneWidget);

    // close 取消 idle 计时器是同步的；其 future 依赖真实事件循环，
    // 在 fakeAsync 内 await 会死锁，故不 await。
    site.server.close(force: true);
    await tester.pump(const Duration(seconds: 20));
    await tester.pumpAndSettle();
  });
}
