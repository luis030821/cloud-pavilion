import 'responsive_test.dart' as r;
import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloudpavilion/page/login/login.dart';

void main() {
  testWidgets('登录、文件与账户页的可点击控件都有读屏标签', (t) async {
    final semantics = t.ensureSemantics();
    SharedPreferences.setMockInitialValues({});
    await t.pumpWidget(const MaterialApp(home: Login()));
    await t.pumpAndSettle();
    await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
    await r.openApp(t, 400);
    await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
    await t.tap(find.text(l10n.tabAccount));
    await r.settle(t);
    await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
    await r.closeApp(t);
    semantics.dispose();
  });
}
