import 'dart:convert';
import 'dart:io';

import 'package:cloudpavilion/api/FileApi.dart';
import 'package:cloudpavilion/config/AppTheme.dart';
import 'package:cloudpavilion/config/AppWidgets.dart';
import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/page/index/index.dart';
import 'package:cloudpavilion/page/index/search.dart';
import 'package:cloudpavilion/util/ReveAudioHandler.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  indexPage();
  testWidgets('边输边搜：防抖、不记入历史、清空复位、⌘A 全选、翻页失败提示', (tester) async {
    final uris = <String>[];
    late HttpServer server;
    await tester.runAsync(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) async {
        // 只记录搜索请求（uri 参数）；忽略新增的配置探测
        final u = req.uri.queryParameters['uri'];
        if (u != null) uris.add(u);
        final second = req.uri.queryParameters['next_page_token'] != null;
        req.response.headers.contentType = ContentType.json;
        req.response.write(jsonEncode(second
            ? {'code': 500, 'msg': 'boom'}
            : {
                'code': 0,
                'data': {
                  'files': [
                    for (var i = 0; i < 20; i++)
                      {'type': 0, 'id': '$i', 'name': 'f$i.txt', 'path': 'cloudreve://my/f$i.txt'}
                  ],
                  'pagination': {'next_token': 't2'},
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

    Future<void> settle() async {
      for (var i = 0; i < 15; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: const SearchPage()));
    await tester.enterText(find.byType(TextField), 'f');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.enterText(find.byType(TextField), 'fi');
    await tester.pump(const Duration(milliseconds: 200));
    expect(uris, isEmpty);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(FileSkeleton), findsOneWidget);
    await settle();
    expect(uris, ['cloudreve://my?name=fi']);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys().where((k) => k.startsWith('search_recents')), isEmpty);

    // 焦点移到结果区后 ⌘A 全选
    await tester.tap(find.text('f0.txt'));
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(l10n.selectedCount(20)), findsOneWidget);

    // 桌面端拖拽是框选，直接滚到底
    final list = tester.state<ScrollableState>(find
        .descendant(
            of: find.byType(ListView).last, matching: find.byType(Scrollable))
        .first);
    list.position.jumpTo(list.position.maxScrollExtent);
    await settle();
    expect(find.text(l10n.loadMoreFailedRetry), findsOneWidget);

    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    expect(find.text(l10n.searchPrompt), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
    await tester.runAsync(() => server.close(force: true));
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
}
// 文件页：拖拽提示与 Ctrl+Shift+N
void indexPage() {
  testWidgets('文件页：拖拽时提示目标文件夹，Ctrl+Shift+N 新建文件夹', (tester) async {
    late HttpServer server;
    await tester.runAsync(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) async {
        await req.drain<void>();
        req.response.headers.contentType = ContentType.json;
        req.response.write(jsonEncode({
          'code': 0,
          'data': {'files': [], 'pagination': {}}
        }));
        await req.response.close();
      });
    });
    SharedPreferences.setMockInitialValues(
        {'CurrentBaseUrl': 'http://127.0.0.1:${server.port}'});
    FlutterSecureStorage.setMockInitialValues({});
    HttpOverrides.global = null;
    FileApi.clearAllCache();
    ReveAudioHandler.instance = ReveAudioHandler();
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
        (_) async => null);

    await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: Index()));
    for (var i = 0; i < 15; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 300));
    }

    final drop = tester.widget<DropTarget>(find.byType(DropTarget));
    final at = DropEventDetails(
        localPosition: Offset.zero, globalPosition: Offset.zero);
    drop.onDragEntered!(at);
    await tester.pump();
    expect(find.text(l10n.dropToUpload(l10n.myFiles)), findsOneWidget);
    drop.onDragExited!(at);
    await tester.pump();
    expect(find.text(l10n.dropToUpload(l10n.myFiles)), findsNothing);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(TextField), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
    await tester.runAsync(() => server.close(force: true));
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
}
