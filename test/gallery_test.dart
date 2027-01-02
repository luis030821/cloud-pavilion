import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/page/index/gallery.dart';

void main() {
  testWidgets('相册顶部显示备份状态；未授权时提示授权', (t) async {
    SharedPreferences.setMockInitialValues({});
    const channel = MethodChannel('com.fluttercandies/photo_manager');
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel, (_) async => 2); // PermissionState.denied
    addTearDown(() => t.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));
    await t.pumpWidget(const MaterialApp(home: GalleryPage()));
    await t.pumpAndSettle();
    expect(find.text(l10n.backupOff), findsOneWidget);
    expect(find.text(l10n.grantPermission), findsOneWidget);
  });
}
