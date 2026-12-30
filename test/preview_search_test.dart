import 'dart:convert';
import 'dart:io';

import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/page/index/search.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('搜索按类型过滤（跨页自动续拉），并可限定当前文件夹', (tester) async {
    final uris = <String>[];
    late HttpServer server;
    await tester.runAsync(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) async {
        uris.add(req.uri.queryParameters['uri'] ?? '');
        final second = req.uri.queryParameters['next_page_token'] == 't2';
        Map<String, dynamic> file(String name) => {
              'type': 0,
              'id': name,
              'name': name,
              'size': 1,
              'path': 'cloudreve://my/$name'
            };
        req.response.headers.contentType = ContentType.json;
        req.response.write(jsonEncode({
          'code': 0,
          'data': {
            'files': [file(second ? 'informe.pdf' : 'informe.mp3')],
            'pagination': {'next_token': second ? '' : 't2'},
          }
        }));
        await req.response.close();
      });
    });
    SharedPreferences.setMockInitialValues(
        {'CurrentBaseUrl': 'http://127.0.0.1:${server.port}'});
    FlutterSecureStorage.setMockInitialValues({});
    HttpOverrides.global = null;

    Future<void> settle() async {
      for (var i = 0; i < 15; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await tester.pumpWidget(const MaterialApp(
        home: SearchPage(folderUri: 'cloudreve://my/Docs')));
    await tester.tap(find.text(l10n.documents));
    await tester.enterText(find.byType(TextField), 'informe');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await settle();
    expect(find.text('informe.pdf'), findsOneWidget);
    expect(find.text('informe.mp3'), findsNothing);
    expect(uris.last, 'cloudreve://my?name=informe');

    await tester.tap(find.text(l10n.searchInFolder));
    await settle();
    expect(uris.last, 'cloudreve://my/Docs?name=informe');

    await tester.runAsync(() => server.close(force: true));
    await tester.pump(const Duration(seconds: 5));
  });
}
