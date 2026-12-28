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

  testWidgets('「电脑」页：前两层不提供新建按钮，存储页不受影响', (t) async {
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
    expect(find.byType(FloatingActionButton), findsNothing);
    await t.pump(const Duration(minutes: 1));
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
