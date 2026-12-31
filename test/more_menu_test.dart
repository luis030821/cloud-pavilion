import 'dart:io';

import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/util/ExternalOpener.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'responsive_test.dart' as r;

void main() {
  tearDown(offlineIds.clear);

  Future<void> openMenu(WidgetTester t, String name) async {
    await t.longPress(find.text(name));
    await r.settle(t, 6);
    await t.tap(find.text(l10n.more));
    await r.settle(t);
  }

  // 溢出会以异常形式使测试失败
  testWidgets('手机「更多」菜单：小屏不溢出，最后一项可点', (t) async {
    await r.openApp(t, 360, height: 560);
    for (final name in ['Fotos', 'c.zip']) {
      await openMenu(t, name);
      await t.ensureVisible(find.text(l10n.details));
      await t.pumpAndSettle();
      expect(find.text(l10n.details).hitTestable(), findsOneWidget);
      // 文件夹不支持离线
      expect(find.text(l10n.offlineKeep),
          name == 'Fotos' ? findsNothing : findsOneWidget);
      await t.binding.handlePopRoute();
      await r.settle(t);
      await t.binding.handlePopRoute();
      await r.settle(t);
    }
    await r.closeApp(t);
  });

  testWidgets('手机「更多」菜单可删除离线副本', (t) async {
    final dir = Directory.systemTemp.createTempSync('more_menu');
    addTearDown(() => dir.deleteSync(recursive: true));
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => dir.path);
    await r.openApp(t, 400);
    offlineIds.add('a.txt');
    await openMenu(t, 'a.txt');
    await t.tap(find.text(l10n.offlineRemove));
    await r.settle(t);
    expect(offlineIds, isEmpty);
    expect(find.text(l10n.more), findsNothing); // 已退出多选
    await r.closeApp(t);
  });
}
