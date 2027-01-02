import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/page/index/bottomBar.dart';
import 'package:cloudpavilion/page/index/gallery.dart';
import 'package:cloudpavilion/page/index/gallery_scrubber.dart';
import 'package:cloudpavilion/page/index/gallery_viewer.dart';
import 'package:cloudpavilion/util/PhotoTimeline.dart';
import 'package:cloudpavilion/util/ReveAudioHandler.dart';

const _channel = MethodChannel('com.fluttercandies/photo_manager');

void _mock(WidgetTester t, Object? Function(MethodCall) handler) {
  t.binding.defaultBinaryMessenger
      .setMockMethodCallHandler(_channel, (call) async => handler(call));
  addTearDown(() => t.binding.defaultBinaryMessenger
      .setMockMethodCallHandler(_channel, null));
}

/// 两天共 [count] 张照片
Object? _library(MethodCall call, int count) {
  final newest = DateTime(2020, 5, 20, 12).millisecondsSinceEpoch ~/ 1000;
  return switch (call.method) {
    'requestPermissionExtend' => 3, // authorized
    'getAssetPathList' => {
        'data': [
          {'id': 'all', 'name': 'Recent', 'isAll': true}
        ]
      },
    'getAssetCountFromPath' => count,
    'getAssetListRange' => {
        'data': [
          for (var i = 0; i < count; i++)
            {
              'id': '$i',
              'type': 1,
              'width': 100,
              'height': 100,
              'createDt': newest - (i < count ~/ 2 ? i : 86400 + i),
            }
        ]
      },
    _ => null,
  };
}

Future<void> _pinch(WidgetTester t, double from, double to) async {
  final center = t.getCenter(find.byType(ListView));
  final a = await t.startGesture(center - Offset(from, 0), pointer: 1);
  final b = await t.startGesture(center + Offset(from, 0), pointer: 2);
  await t.pump();
  await a.moveTo(center - Offset(to, 0));
  await b.moveTo(center + Offset(to, 0));
  await a.up();
  await b.up();
  await t.pumpAndSettle();
}

void main() {
  test('时间线按日 / 月 / 年分行', () {
    final dates = [
      DateTime(2020, 5, 20, 12),
      DateTime(2020, 5, 20, 11),
      DateTime(2020, 5, 19),
      DateTime(2019, 1, 1),
    ];
    final day = galleryRows(dates, GalleryLevel.day);
    expect(day.where((r) => r.header).map((r) => r.count), [2, 1, 1]);
    expect(
        galleryRows(dates, GalleryLevel.month)
            .where((r) => r.header)
            .map((r) => r.count),
        [3, 1]);
    expect(
        galleryRows(dates, GalleryLevel.year)
            .where((r) => r.header)
            .map((r) => r.period),
        [DateTime(2020), DateTime(2019)]);
    final rows = galleryRows(List.filled(7, DateTime(2020)), GalleryLevel.day);
    expect(
        rows.skip(1).map((r) => (r.start, r.count)), [(0, 3), (3, 3), (6, 1)]);
  });

  testWidgets('标题栏显示备份状态图标；未授权时提示授权', (t) async {
    SharedPreferences.setMockInitialValues({});
    _mock(t, (_) => 2); // PermissionState.denied
    await t.pumpWidget(const MaterialApp(home: GalleryPage()));
    await t.pumpAndSettle();
    expect(find.byIcon(Icons.cloud_off_outlined), findsOneWidget);
    expect(find.text(l10n.grantPermission), findsOneWidget);
  });

  testWidgets('捏合切换日 / 月 / 年，长按进入选择', (t) async {
    SharedPreferences.setMockInitialValues({});
    _mock(t, (call) => _library(call, 6));
    await t.pumpWidget(const MaterialApp(home: GalleryPage()));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    // 两天两个标题
    expect(find.textContaining('May'), findsNWidgets(2));

    await _pinch(t, 150, 105); // → 紧凑
    await _pinch(t, 150, 105); // → 月
    expect(find.text('May 2020'), findsOneWidget);
    await _pinch(t, 150, 105); // → 年
    expect(find.text('2020'), findsOneWidget);
    await _pinch(t, 100, 145); // → 月
    expect(find.text('May 2020'), findsOneWidget);

    final list = t.getTopLeft(find.byType(ListView));
    await t.longPressAt(list + const Offset(20, 70));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text(l10n.gallerySelected(1)), findsOneWidget);
    await t.tap(find.byType(Checkbox)); // 整组
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text(l10n.gallerySelected(6)), findsOneWidget);
  });

  testWidgets('查看器：上滑出详情，下滑先收起详情再关闭', (t) async {
    SharedPreferences.setMockInitialValues({});
    _mock(t, (call) => _library(call, 2));
    await t.pumpWidget(const MaterialApp(home: GalleryPage()));
    await t.pumpAndSettle();
    final list = t.getTopLeft(find.byType(ListView));
    await t.tapAt(list + const Offset(20, 70));
    await t.pumpAndSettle();
    expect(find.byType(GalleryViewer), findsOneWidget);
    final panel = find.byIcon(Icons.event_outlined);
    final height = t.view.physicalSize.height / t.view.devicePixelRatio;
    const middle = Offset(400, 200);
    await t.flingFrom(middle, const Offset(0, -150), 1000);
    await t.pumpAndSettle();
    expect(t.getTopLeft(panel).dy, lessThan(height));
    await t.flingFrom(middle, const Offset(0, 150), 1000);
    await t.pumpAndSettle();
    expect(find.byType(GalleryViewer), findsOneWidget); // 只收起了详情
    expect(panel, findsNothing);
    await t.flingFrom(middle, const Offset(0, 150), 1000);
    await t.pumpAndSettle();
    expect(find.byType(GalleryViewer), findsNothing);
  });

  testWidgets('拖动滚动条直达，显示月份和年份', (t) async {
    SharedPreferences.setMockInitialValues({});
    _mock(t, (call) => _library(call, 200));
    await t.pumpWidget(const MaterialApp(home: GalleryPage()));
    await t.pumpAndSettle();
    final scroll = t.widget<ListView>(find.byType(ListView)).controller!;
    expect(find.textContaining('May 2020'), findsNothing);
    final drag = await t
        .startGesture(t.getCenter(find.byKey(GalleryScrubber.handleKey)));
    await drag.moveBy(const Offset(0, 30));
    await drag.moveBy(const Offset(0, 1000));
    await t.pumpAndSettle();
    final view = t.getSize(find.byType(ListView)).height;
    // 末尾：最后一行贴着底部
    expect(scroll.position.extentAfter, moreOrLessEquals(0, epsilon: 1));
    expect(scroll.offset, greaterThan(view * 10));
    expect(find.text('May 2020'), findsOneWidget); // 气泡
    expect(find.text('2020'), findsOneWidget); // 年份刻度
    await drag.up();
    await t.pumpAndSettle();
    expect(find.text('May 2020'), findsNothing);
  });

  testWidgets('相册默认只在分类里，可在高级选项固定到导航栏', (t) async {
    ReveAudioHandler.instance = ReveAudioHandler();
    SharedPreferences.setMockInitialValues({});
    _mock(t, (_) => 2);
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(400, 800);
    addTearDown(t.view.reset);
    addTearDown(() => galleryInNav.value = false);
    await t.pumpWidget(MaterialApp(home: Bottom()));
    await t.pump();
    await t.tap(find.text(l10n.tabCategories));
    await t.pump();
    expect(find.text(l10n.tabGallery), findsOneWidget); // 只有分类卡片
    await t.tap(find.text(l10n.tabGallery));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip(l10n.galleryView));
    await t.pumpAndSettle();
    await t.tap(find.text(l10n.galleryAdvanced));
    await t.pumpAndSettle();
    await t.tap(find.byType(SwitchListTile));
    await t.pumpAndSettle();
    // 关闭弹层与相册页，仍停在分类，导航栏多出相册
    await t.tapAt(const Offset(200, 100));
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.arrow_back_ios_new));
    await t.pumpAndSettle();
    expect(find.text(l10n.categoriesSubtitle), findsOneWidget);
    expect(find.text(l10n.tabGallery), findsNWidgets(2));
    await t.tap(find.text(l10n.tabGallery).last);
    await t.pumpAndSettle();
    expect(find.byIcon(Icons.cloud_off_outlined), findsOneWidget);
    // 关闭开关：回到分类
    galleryInNav.value = false;
    await t.pumpAndSettle();
    expect(find.text(l10n.categoriesSubtitle), findsOneWidget);
    await t.pump(const Duration(minutes: 1));
  });
}
