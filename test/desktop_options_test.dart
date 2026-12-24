import 'dart:io';

import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/page/index/DesktopOptions.dart';
import 'package:cloudpavilion/util/DesktopBackground.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('三个选项互不影响；隐藏启动依赖开机启动', (t) async {
    SharedPreferences.setMockInitialValues({});
    final dir = Directory.systemTemp.createTempSync('autostart_test');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/autostart/app.desktop');
    DesktopBackground.autostartFile = file;
    await t.pumpWidget(
        const MaterialApp(home: Scaffold(body: DesktopOptions())));
    await t.pumpAndSettle();

    Future<void> tap(String label) async {
      await t.tap(find.text(label));
      await t.pumpAndSettle();
    }

    await tap(l10n.startHidden);
    expect(file.existsSync(), isFalse);
    await tap(l10n.autostart);
    expect(file.readAsStringSync(), isNot(contains('--background')));
    await tap(l10n.startHidden);
    expect(file.readAsStringSync(), contains('" --background\n'));
    expect(await DesktopBackground.keepRunning(), isFalse);
    await tap(l10n.keepRunning);
    await tap(l10n.autostart);
    expect(file.existsSync(), isFalse);
    expect(await DesktopBackground.keepRunning(), isTrue);
  });
}
