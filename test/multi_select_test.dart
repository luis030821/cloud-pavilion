import 'dart:convert';
import 'dart:io';

import 'package:cloudpavilion/api/FileApi.dart';
import 'package:cloudpavilion/config/AppTheme.dart';
import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/page/index/search.dart';
import 'package:cloudpavilion/page/index/trash.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late HttpServer server;
  final restored = <String>[];

  Future<void> serve(WidgetTester tester) async {
    await tester.runAsync(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) async {
        final body = await utf8.decodeStream(req);
        if (req.uri.path == '/api/v4/file/restore') {
          restored.addAll((jsonDecode(body)['uris'] as List).cast());
        }
        req.response.headers.contentType = ContentType.json;
        req.response.write(jsonEncode({
          'code': 0,
          'data': {
            'files': [
              for (final n in ['uno.txt', 'dos.txt'])
                {'type': 0, 'id': n, 'name': n, 'path': 'cloudreve://my/$n'}
            ],
            'pagination': {},
          }
        }));
        await req.response.close();
      });
    });
    SharedPreferences.setMockInitialValues(
        {'CurrentBaseUrl': 'http://127.0.0.1:${server.port}'});
    FlutterSecureStorage.setMockInitialValues({});
    HttpOverrides.global = null;
    FileApi.clearAllCache();
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 15; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
    await tester.runAsync(() => server.close(force: true));
  }

  testWidgets('回收站：选中多项后一次恢复', (tester) async {
    await serve(tester);
    await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: const TrashPage()));
    await settle(tester);
    await tester.tap(find.text('uno.txt'));
    await tester.pump();
    await tester.tap(find.text('dos.txt'));
    await tester.pump();
    expect(find.text(l10n.selectedCount(2)), findsOneWidget);
    await tester.tap(find.byTooltip(l10n.restore));
    // 不能用 settle：它推进的时间超过提示条的停留时间
    for (var i = 0; i < 15; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(restored, ['cloudreve://my/uno.txt', 'cloudreve://my/dos.txt']);
    expect(find.text(l10n.itemsRestored(2)), findsOneWidget);
    await close(tester);
  });

  testWidgets('搜索：长按进入多选', (tester) async {
    await serve(tester);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 800);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: const SearchPage()));
    await tester.enterText(find.byType(TextField), 'txt');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await settle(tester);
    await tester.longPress(find.text('uno.txt'));
    await tester.pump();
    await tester.tap(find.text('dos.txt'));
    await tester.pump();
    expect(find.text(l10n.selectedCount(2)), findsOneWidget);
    expect(find.text(l10n.more), findsOneWidget);
    await close(tester);
  });
}
