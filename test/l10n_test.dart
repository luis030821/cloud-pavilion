import 'dart:convert';
import 'dart:io';

import 'package:cloudpavilion/l10n/generated/app_localizations.dart';
import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Map<String, dynamic> arb(File f) => jsonDecode(f.readAsStringSync());
  Set<String> keys(Map<String, dynamic> m) =>
      m.keys.where((k) => !k.startsWith('@')).toSet();

  test('每个 arb 的 key 与模板一致', () {
    final template = keys(arb(File('lib/l10n/app_es.arb')));
    final files = Directory('lib/l10n')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.arb'));
    expect(files.length, AppLocalizations.supportedLocales.length);
    for (final f in files) {
      expect(keys(arb(f)), template, reason: f.path);
    }
  });

  test('界面代码中没有写死的中文', () {
    final literal = RegExp(r"'[^'\n]*[\u4e00-\u9fff][^'\n]*'");
    final comment = RegExp(r'(?<!:)//.*$', multiLine: true);
    // 日志语句、资源路径、匹配服务端中文错误
    final allowed = RegExp(r"debugPrint\([^;]*;|'images/[^']*'|contains\('同名'\)");
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      if (f.path.contains('l10n')) continue;
      final code = f
          .readAsStringSync()
          .replaceAll(comment, '')
          .replaceAll(allowed, '');
      expect(literal.allMatches(code).map((m) => m[0]), isEmpty,
          reason: f.path);
    }
  });

  test('西语单复数', () {
    final es = lookupAppLocalizations(const Locale('es'));
    expect(es.fileCount(1), '1 archivo');
    expect(es.fileCount(2), '2 archivos');
  });

  testWidgets('跟随系统、不支持的语言回退英语、运行中切换并持久化', (t) async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(t.platformDispatcher.clearLocalesTestValue);
    t.platformDispatcher.localesTestValue = const [Locale('fr', 'FR')];
    await LocaleController.load();
    await t.pumpWidget(const MyApp(isLogin: false));
    await t.pump();
    expect(find.text('Server address'), findsOneWidget);

    t.platformDispatcher.localesTestValue = const [Locale('es', 'ES')];
    await t.pump();
    expect(find.text('Dirección del servidor'), findsOneWidget);

    await LocaleController.set('zh');
    await t.pump();
    expect(find.text('站点地址'), findsOneWidget);
    expect(find.text('Dirección del servidor'), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('appLanguage'), 'zh');

    await LocaleController.set('');
    await t.pump();
    expect(find.text('Dirección del servidor'), findsOneWidget);

    // 系统语言变化即时生效
    t.platformDispatcher.localesTestValue = const [Locale('zh', 'CN')];
    await t.pump();
    expect(find.text('站点地址'), findsOneWidget);
  });
}
