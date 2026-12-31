import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/page/index/bottomBar.dart';
import 'package:cloudpavilion/page/tools/SyncFoldersPage.dart';
import 'package:cloudpavilion/util/ReveAudioHandler.dart';
import 'package:cloudpavilion/util/SyncManager.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('「电脑」页：同步文件夹之外也能新建', (t) async {
    ReveAudioHandler.instance = ReveAudioHandler();
    // 上次保存的空列表：冷启动直接显示空状态，无需等待服务端
    SharedPreferences.setMockInitialValues({
      'list_snapshot_cloudreve://my/Computer':
          '{"owner":"default|","order":"|","data":{}}',
    });
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(400, 800);
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: Bottom()));
    await t.pump();
    expect(find.byType(FloatingActionButton), findsOneWidget);
    await t.tap(find.text(l10n.tabComputer));
    await t.pump();
    await t.pump(); // 页面首帧之后才读到快照
    expect(find.text(l10n.computerEmpty), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsOneWidget);
    await t.pump(const Duration(minutes: 1));
  });

  testWidgets('批量删除暂停时显示数量，确认后才授权', (t) async {
    final f = SyncFolder('/home/x/Docs', 'cloudreve://my/Computer/pc/Docs')
      ..pendingDeletes = {for (var i = 0; i < 25; i++) 'deleteLocal f$i'};
    SyncManager.instance.folders.add(f);
    addTearDown(SyncManager.instance.folders.clear);
    await t.pumpWidget(const MaterialApp(home: SyncFoldersPage()));
    expect(find.text(l10n.syncPaused(25)), findsOneWidget);
    expect(find.text(l10n.syncStop), findsOneWidget);

    await t.tap(find.text(l10n.syncDeleteFiles));
    await t.pumpAndSettle();
    await t.tap(find.text(l10n.cancel));
    await t.pumpAndSettle();
    expect(f.approvedDeletes, isNull);

    await t.tap(find.text(l10n.syncDeleteFiles));
    await t.pumpAndSettle();
    final plan = f.pendingDeletes;
    await t.tap(find.text(l10n.syncDeleteFiles).last);
    await t.pumpAndSettle();
    expect(f.approvedDeletes, same(plan));
  });

  testWidgets('编辑排除项：逗号分隔、拒绝路径、写入持久化', (t) async {
    SharedPreferences.setMockInitialValues({});
    final f = SyncFolder('/home/x/Docs', 'cloudreve://my/Computer/pc/Docs',
        exclude: ['.git']);
    SyncManager.instance.folders.add(f);
    addTearDown(SyncManager.instance.folders.clear);
    await t.pumpWidget(MaterialApp(
        theme: ThemeData(
            snackBarTheme: const SnackBarThemeData(
                behavior: SnackBarBehavior.floating)),
        home: const SyncFoldersPage()));

    Future<void> enter(String text) async {
      await t.tap(find.byTooltip(l10n.syncExclude));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), text);
      await t.tap(find.text(l10n.ok));
      await t.pumpAndSettle();
    }

    await enter('a/b');
    expect(f.exclude, ['.git']);
    expect(find.text(l10n.syncExcludeInvalid), findsOneWidget);
    await enter('.git, node_modules ,, ');
    expect(f.exclude, ['.git', 'node_modules']);
    final saved = await SharedPreferences.getInstance();
    expect(saved.getString('syncFolders_'), contains('node_modules'));
  });

  testWidgets('同步文件夹页显示状态与错误，确认后才移除', (t) async {
    final f = SyncFolder('/home/x/Docs', 'cloudreve://my/Computer/pc/Docs');
    SyncManager.instance.folders.add(f);
    addTearDown(SyncManager.instance.folders.clear);
    await t.pumpWidget(const MaterialApp(home: SyncFoldersPage()));
    expect(find.text('/home/x/Docs'), findsOneWidget);
    expect(find.text(l10n.syncPending), findsOneWidget);
    // 已有文件夹时仍可继续添加
    expect(find.text(l10n.syncAddFolder), findsOneWidget);
    f.error = 'boom';
    await t.pumpWidget(const MaterialApp(home: SyncFoldersPage(key: Key('2'))));
    expect(find.text('boom'), findsOneWidget);

    await t.tap(find.byIcon(Icons.close));
    await t.pumpAndSettle();
    expect(SyncManager.instance.folders, isNotEmpty);
    await t.tap(find.text(l10n.syncStop).last);
    await t.pumpAndSettle();
    expect(find.text('/home/x/Docs'), findsNothing);
  });
}
