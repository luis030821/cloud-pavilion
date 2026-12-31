import 'dart:convert';
import 'dart:io';

import 'package:cloudpavilion/api/FileApi.dart';
import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/model/FileItemModel.dart';
import 'package:cloudpavilion/page/index/category.dart';
import 'package:cloudpavilion/util/PhotoTimeline.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'responsive_test.dart' show settle;

Map<String, dynamic> photo(String name, String updated, [String? taken]) => {
      'type': 0,
      'id': name,
      'name': name,
      'size': 1,
      'path': 'cloudreve://my/$name',
      'updated_at': updated,
      if (taken != null) 'metadata': {'exif:taken_at': taken},
    };

void main() {
  test('按拍摄时间分组：EXIF 优先且不换算时区，无效时用修改时间', () {
    final files = [
      photo('mod', '2026-03-15T12:00:00Z'),
      // 月末 23:30：若按时区换算会落到别的月份
      photo('exif', '2026-09-01T00:00:00Z', '2026-03-31T23:30:00Z'),
      photo('malo', '2025-01-15T12:00:00Z', 'xxxxxxxxxxxxxxxxxxxxx'),
    ].map(FileItemModel.fromJson).toList();
    List<String> flat(List<MonthGroup> g) => [
          for (final m in g)
            '${m.month.year}-${m.month.month}: '
                '${m.files.map((f) => f.name).join(',')}'
        ];
    expect(flat(groupByMonth(files)), ['2026-3: exif,mod', '2025-1: malo']);
    expect(flat(groupByMonth(files, ascending: true)),
        ['2025-1: malo', '2026-3: mod,exif']);
  });

  Future<HttpServer> open(WidgetTester t, String category) async {
    FileApi.invalidateListCache();
    HttpOverrides.global = null;
    FlutterSecureStorage.setMockInitialValues({});
    late HttpServer server;
    await t.runAsync(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) async {
        final second = req.uri.queryParameters['next_page_token'] == 't2';
        req.response.headers.contentType = ContentType.json;
        req.response.write(jsonEncode(req.uri.path != '/api/v4/file'
            ? {'code': 1}
            : {
                'code': 0,
                'data': {
                  // 第二页（更深的文件夹）里有更新的照片
                  'files': second
                      ? [photo('nueva', '2026-12-10T12:00:00Z')]
                      : [
                          for (var i = 0; i < 60; i++)
                            photo('b$i', '2026-06-10T12:00:00Z'),
                          photo('vieja', '2020-02-10T12:00:00Z'),
                        ],
                  'pagination': {'next_token': second ? '' : 't2'},
                }
              }));
        await req.response.close();
      });
    });
    SharedPreferences.setMockInitialValues({
      'CurrentBaseUrl': 'http://127.0.0.1:${server.port}',
      'categoryGallery': true,
    });
    await t.pumpWidget(MaterialApp(
        home: CategoryFilesPage(category: category, title: 'T')));
    await settle(t);
    return server;
  }

  Future<void> close(WidgetTester t, HttpServer server) async {
    await t.pumpWidget(const SizedBox());
    await t.runAsync(() => server.close(force: true));
    await t.pump(const Duration(minutes: 1));
  }

  testWidgets('画廊取齐各页后按月排序，可跳到指定月份', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(400, 800);
    addTearDown(t.view.reset);
    final server = await open(t, 'image');
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('June 2026'), findsOneWidget);
    expect(t.getTopLeft(find.text('December 2026')).dy,
        lessThan(t.getTopLeft(find.text('June 2026')).dy));
    // 视口之外的行不会构建
    expect(find.text('February 2020'), findsNothing);
    expect(find.byKey(const ValueKey('cloudreve://my/vieja')), findsNothing);

    await t.tap(find.text('June 2026'));
    await settle(t);
    await t.tap(find.text('February 2020 · 1'));
    await settle(t);
    expect(find.text('February 2020'), findsOneWidget);
    expect(find.byKey(const ValueKey('cloudreve://my/vieja')), findsOneWidget);
    await close(t, server);
  });

  testWidgets('画廊选择会被记住；文档分类没有画廊', (t) async {
    var server = await open(t, 'image');
    await t.tap(find.byTooltip(l10n.changeView)); // 画廊 → 列表
    await settle(t);
    final sp = await SharedPreferences.getInstance();
    expect(sp.getBool('categoryGallery'), isFalse);
    await t.tap(find.byTooltip(l10n.changeView)); // → 网格
    await settle(t);
    await t.tap(find.byTooltip(l10n.changeView)); // → 画廊
    await settle(t);
    expect(sp.getBool('categoryGallery'), isTrue);
    expect(find.text('December 2026'), findsOneWidget);
    await close(t, server);

    server = await open(t, 'document');
    expect(find.text('b0'), findsOneWidget); // 列表显示文件名
    await close(t, server);
  });
}
