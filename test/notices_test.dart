import 'package:cloudpavilion/config/AppTheme.dart';
import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/page/index/trash.dart';
import 'package:cloudpavilion/page/tools/notices.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('删除提示：按钮打开回收站，且会自动消失', (tester) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    late BuildContext page;
    await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: Scaffold(body: Builder(
      builder: (context) {
        page = context;
        return const SizedBox();
      },
    ))));
    void show() =>
        ScaffoldMessenger.of(page).showSnackBar(trashedSnack(page, 2));

    show();
    await tester.pumpAndSettle();
    expect(find.text(l10n.movedToTrash(2)), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text(l10n.movedToTrash(2)), findsNothing);

    show();
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.view));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(TrashPage), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
  });
}
