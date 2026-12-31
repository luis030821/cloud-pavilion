import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/page/index/SideBar.dart';
import 'package:cloudpavilion/util/Pins.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'responsive_test.dart' as r;

void main() {
  setUp(() => r.fakePins = []);

  testWidgets('手机：从菜单收藏文件夹，在根目录打开，长按取消', (t) async {
    await r.openApp(t, 400);
    expect(find.byType(ActionChip), findsNothing);

    await t.longPress(find.text('Fotos'));
    await r.settle(t, 6);
    await t.tap(find.text(l10n.more));
    await r.settle(t);
    await t.tap(find.text(l10n.pinFolder));
    await r.settle(t);
    expect(r.fakePins, [
      {'uri': 'cloudreve://my/Fotos', 'name': 'Fotos'}
    ]);

    await t.tap(find.byType(ActionChip));
    await r.settle(t);
    expect(find.text('dentro.txt'), findsOneWidget);
    // 收藏栏只在根目录显示
    expect(find.byType(ActionChip), findsNothing);

    await t.tap(find.byIcon(Icons.arrow_back_ios_new));
    await r.settle(t);
    await t.longPress(find.byType(ActionChip));
    await r.settle(t);
    await t.tap(find.text(l10n.unpinFolder));
    await r.settle(t);
    expect(r.fakePins, isEmpty);
    expect(find.byType(ActionChip), findsNothing);
    await r.closeApp(t);
  });

  testWidgets('宽屏：收藏在侧边栏，从其他页面也能打开；忽略搜索与回收站', (t) async {
    r.fakePins = [
      {'uri': 'cloudreve://my/A%C3%B1o/Fotos'},
      {'uri': 'cloudreve://my?name=x', 'name': 'busqueda'},
      {'uri': 'cloudreve://trash', 'name': 'papelera'},
    ];
    await r.openApp(t, 1280);
    expect(Pins.list.value.map((p) => p.name), ['Fotos']);
    final side = find.byType(SideBar);
    await t.tap(
        find.descendant(of: side, matching: find.text(l10n.tabCategories)));
    await r.settle(t);
    await t.tap(find.descendant(of: side, matching: find.text('Fotos')));
    await r.settle(t);
    expect(r.row('dentro.txt'), findsOneWidget);
    // 面包屑逐级展开
    expect(find.text('Año'), findsOneWidget);
    await r.closeApp(t);
  });
}
