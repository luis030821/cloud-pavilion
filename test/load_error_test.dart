import 'dart:convert';
import 'dart:io';

import 'package:cloudpavilion/api/FileApi.dart';
import 'package:cloudpavilion/config/AppWidgets.dart';
import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/page/index/category.dart';
import 'package:cloudpavilion/page/index/index.dart';
import 'package:cloudpavilion/page/index/shares.dart';
import 'package:cloudpavilion/page/index/trash.dart';
import 'package:cloudpavilion/util/ReveAudioHandler.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('短日期：非今年带年份', () {
    final year = DateTime.now().year;
    expect(formatDate('$year-03-05T12:00:00Z'), isNot(contains('$year')));
    expect(formatDate('2001-03-05T12:00:00Z'), contains('2001'));
    expect(formatDate(null), '');
  });

  for (final (name, page, empty) in [
    ('文件', () => Index(), () => l10n.emptyFolder),
    ('回收站', () => const TrashPage(), () => l10n.trashIsEmpty),
    ('分享', () => const SharesPage(), () => l10n.noShares),
    (
      '分类',
      () => const CategoryFilesPage(category: 'document', title: 'Docs'),
      () => l10n.noFiles
    ),
  ]) {
    testWidgets('$name：加载失败显示重试而不是空列表', (tester) async {
      var fail = true;
      late HttpServer server;
      await tester.runAsync(() async {
        server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        server.listen((req) async {
          await req.drain<void>();
          req.response.headers.contentType = ContentType.json;
          req.response.write(jsonEncode(fail
              ? {'code': 500, 'msg': 'boom'}
              : {
                  'code': 0,
                  'data': {'files': [], 'shares': [], 'pagination': {}}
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
          const MethodChannel(
              'dev.fluttercommunity.plus/connectivity_status'),
          (_) async => null);

      Future<void> waitFor(Finder f) async {
        for (var i = 0; i < 100 && f.evaluate().isEmpty; i++) {
          await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 20)));
          await tester.pump(const Duration(milliseconds: 300));
        }
        expect(f, findsOneWidget);
      }

      await tester.pumpWidget(MaterialApp(home: page()));
      await waitFor(find.text(l10n.retry));
      expect(find.text(empty()), findsNothing);

      fail = false;
      await tester.tap(find.text(l10n.retry));
      await waitFor(find.text(empty()));

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
      await tester.runAsync(() => server.close(force: true));
    });
  }
}
