import 'dart:convert';
import 'dart:io';

import 'package:cloudpavilion/api/FileApi.dart';
import 'package:cloudpavilion/config/AppTheme.dart';
import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/page/preview/PreviewPage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'responsive_test.dart' show settle;

void main() {
  late HttpServer server;
  late List<String> versions;
  late bool fail;

  Future<void> open(WidgetTester t) async {
    versions = ['original'];
    fail = false;
    FileApi.clearUrlCacheForTest();
    HttpOverrides.global = null;
    FlutterSecureStorage.setMockInitialValues({});
    await t.runAsync(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) async {
        final body = await utf8.decodeStream(req);
        final res = req.response;
        if (req.uri.path.startsWith('/v/')) {
          if (fail) res.statusCode = 502;
          // 与真实直链一样绑定具体版本
          res.write(versions[int.parse(req.uri.pathSegments.last)]);
        } else {
          if (req.method == 'PUT') versions.add(body);
          res.headers.contentType = ContentType.json;
          res.write(jsonEncode({
            'code': 0,
            'data': {
              'urls': [
                {
                  'url': 'http://127.0.0.1:${server.port}'
                      '/v/${versions.length - 1}'
                }
              ]
            }
          }));
        }
        await res.close();
      });
    });
    SharedPreferences.setMockInitialValues(
        {'CurrentBaseUrl': 'http://127.0.0.1:${server.port}'});
    await t.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: const PreviewPage(fileUri: 'cloudreve://my/a.txt', fileName: 'a.txt')));
    await settle(t);
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.runAsync(() => server.close(force: true));
    await t.pump(const Duration(minutes: 1));
  }

  testWidgets('读取失败时不进入编辑，原文件不变', (t) async {
    await open(t);
    fail = true;
    await t.tap(find.text(l10n.edit));
    await t.pump();
    // 加载期间点保存也不得写入
    await t.tap(find.text(l10n.save));
    await settle(t);
    expect(find.byType(TextField), findsNothing);
    expect(find.text(l10n.save), findsNothing);
    expect(versions, ['original']);
    await close(t);
  });

  testWidgets('保存后再次编辑读取的是新内容', (t) async {
    await open(t);
    await t.tap(find.text(l10n.edit));
    await settle(t);
    await t.enterText(find.byType(TextField), 'nuevo');
    await t.tap(find.text(l10n.save));
    await settle(t);
    expect(versions, ['original', 'nuevo']);
    await t.tap(find.text(l10n.edit));
    await settle(t);
    expect(find.widgetWithText(TextField, 'nuevo'), findsOneWidget);
    await close(t);
  });
}
