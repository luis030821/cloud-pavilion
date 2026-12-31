import 'dart:convert';
import 'dart:io';

import 'package:cloudpavilion/config/AppTheme.dart';
import 'package:cloudpavilion/api/FileApi.dart';
import 'package:cloudpavilion/config/FileTable.dart';
import 'package:cloudpavilion/config/AppWidgets.dart';
import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/page/index/SideBar.dart';
import 'package:cloudpavilion/page/index/account.dart';
import 'package:cloudpavilion/page/index/bottomBar.dart';
import 'package:cloudpavilion/util/AppCache.dart';
import 'package:cloudpavilion/util/DownloadManager.dart';
import 'package:cloudpavilion/util/ReveAudioHandler.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind, kPrimaryButton, kSecondaryButton;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final names = ['Fotos', 'a.txt', 'b.pdf', 'c.zip', 'd.docx'];

/// 假服务器收到的移动请求
final List<Map<String, dynamic>> fakeMoves = [];

/// 假服务器保存的收藏文件夹
List<Map<String, dynamic>> fakePins = [];

/// 本地假服务器：根目录返回 [names]，子目录返回一个文件
Future<HttpServer> fakeServer() async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((req) async {
    final uri = req.uri.queryParameters['uri'] ?? '';
    Map<String, Object> file(String name, int i) => {
          'type': name == 'Fotos' ? 1 : 0,
          'id': name,
          'name': name,
          'size': 1000 * i,
          'path': 'cloudreve://my/$name',
          'updated_at': '2026-12-0${i + 1}T10:00:00Z',
        };
    final body = await utf8.decodeStream(req);
    if (req.uri.path == '/api/v4/file/pin') {
      final pin = jsonDecode(body) as Map<String, dynamic>;
      req.method == 'PUT'
          ? fakePins.add(pin)
          : fakePins.removeWhere((p) => p['uri'] == pin['uri']);
    }
    if (req.uri.path == '/api/v4/file/move') {
      fakeMoves.add(jsonDecode(body) as Map<String, dynamic>);
    }
    final Object data = switch (req.uri.path) {
      '/api/v4/user/me' => {'pined': fakePins},
      '/api/v4/user/capacity' => {'used': 12 << 30, 'total': 50 << 30},
      '/api/v4/file/info' => file('a.txt', 1),
      '/api/v4/file' => {
          'files': uri.contains('Fotos')
              ? [file('dentro.txt', 1)]
              : [for (final (i, n) in names.indexed) file(n, i)],
        },
      _ => {},
    };
    req.response.headers.contentType = ContentType.json;
    req.response.write(jsonEncode({'code': 0, 'data': data}));
    await req.response.close();
  });
  return server;
}

Future<void> settle(WidgetTester t, [int rounds = 12]) async {
  for (var i = 0; i < rounds; i++) {
    await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 15)));
    await t.pump(const Duration(milliseconds: 60));
  }
}

Future<void> openApp(WidgetTester t, double width,
    {double height = 800, ThemeData? theme}) async {
  FlutterSecureStorage.setMockInitialValues({});
  HttpOverrides.global = null;
  FileApi.invalidateListCache();
  ReveAudioHandler.instance = ReveAudioHandler();
  t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
      (_) async => null);
  late HttpServer server;
  await t.runAsync(() async => server = await fakeServer());
  SharedPreferences.setMockInitialValues({
    'CurrentBaseUrl': 'http://127.0.0.1:${server.port}',
    'userInfo': '{"id":"1","nickname":"Ana","email":"a@b.co"}',
  });
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = Size(width, height);
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
      theme: theme, debugShowCheckedModeBanner: false, home: Bottom()));
  await settle(t);
}

Future<void> closeApp(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(minutes: 1));
}

List<String> selectedRows(WidgetTester t) => t
    .widgetList<FileTableRow>(find.byType(FileTableRow))
    .where((r) => r.selected)
    .map((r) => r.file.name)
    .toList();

Finder row(String name) =>
    find.descendant(of: find.byType(FileTableRow), matching: find.text(name));

void main() {
  final linux = TargetPlatformVariant.only(TargetPlatform.linux);

  testWidgets('手机保持底部导航与悬浮按钮，平板 / 桌面使用侧边栏', (t) async {
    await openApp(t, 400);
    expect(find.byType(SideBar), findsNothing);
    expect(find.byType(FloatingActionButton), findsOneWidget);
    expect(find.byType(FileTableRow), findsNothing);
    for (final (width, bar) in [(800.0, 72.0), (1280.0, 220.0), (1920.0, 220.0)]) {
      t.view.physicalSize = Size(width, 800);
      await settle(t);
      expect(t.getSize(find.byType(SideBar)).width, bar);
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.byType(FileTableRow), findsNWidgets(names.length));
    }
    await closeApp(t);
  });

  testWidgets('侧边栏进入「文件」回到根目录', (t) async {
    await openApp(t, 1280);
    await t.tap(row('Fotos'));
    await t.pump(const Duration(milliseconds: 50));
    await t.tap(row('Fotos'));
    await settle(t);
    expect(row('dentro.txt'), findsOneWidget);
    await t.tap(find.descendant(
        of: find.byType(SideBar), matching: find.text(l10n.tabFiles)));
    await settle(t);
    expect(row('dentro.txt'), findsNothing);
    expect(row('a.txt'), findsOneWidget);
    await closeApp(t);
  }, variant: linux);

  for (final os in [TargetPlatform.android, TargetPlatform.linux]) {
    testWidgets('窄屏：传输入口在文件页顶部，不在底部导航（$os）', (t) async {
      await openApp(t, 360);
      expect(find.text(l10n.tabTransfers), findsNothing);
      await t.tap(find.byIcon(Icons.import_export));
      await settle(t);
      expect(find.text(l10n.transfersSubtitle), findsOneWidget);
      await t.tap(find.byIcon(Icons.arrow_back_ios_new));
      await settle(t);
      expect(find.text(l10n.transfersSubtitle), findsNothing);
      await t.tap(find.text(l10n.tabAccount));
      await settle(t);
      expect(find.byType(Account), findsOneWidget);
      await closeApp(t);
    }, variant: TargetPlatformVariant.only(os));
  }

  testWidgets('触屏平板：单击直接打开文件夹', (t) async {
    await openApp(t, 800);
    await t.tap(row('Fotos'));
    await settle(t);
    expect(row('dentro.txt'), findsOneWidget);
    await closeApp(t);
  });

  testWidgets('桌面：单击选中、Ctrl / Shift 多选、Ctrl+A、Esc、双击打开', (t) async {
    await openApp(t, 1280);
    await t.tap(row('a.txt'));
    await settle(t, 6);
    expect(selectedRows(t), ['a.txt']);

    await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await t.tap(row('c.zip'));
    await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settle(t, 2);
    expect(selectedRows(t), ['a.txt', 'c.zip']);

    await t.tap(row('a.txt'));
    await settle(t, 6);
    await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await t.tap(row('d.docx'));
    await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await settle(t, 2);
    expect(selectedRows(t), ['a.txt', 'b.pdf', 'c.zip', 'd.docx']);

    await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.keyA);
    await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settle(t, 2);
    expect(selectedRows(t), names);

    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(t, 2);
    expect(selectedRows(t), isEmpty);

    await t.tap(row('Fotos'));
    await t.pump(const Duration(milliseconds: 40));
    await t.tap(row('Fotos'));
    await settle(t);
    expect(row('dentro.txt'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.backspace);
    await settle(t);
    expect(row('a.txt'), findsOneWidget);
    await closeApp(t);
  }, variant: linux);

  testWidgets('桌面：右键菜单作用于该文件，F2 重命名，详情面板显示', (t) async {
    await openApp(t, 1280);
    await t.tap(row('b.pdf'), buttons: kSecondaryButton);
    await settle(t, 6);
    expect(find.text(l10n.compressToZip), findsOneWidget);
    expect(selectedRows(t), ['b.pdf']);
    expect(find.byType(FileDetails), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(t);
    expect(find.text(l10n.compressToZip), findsNothing);
    expect(selectedRows(t), ['b.pdf']);

    await t.sendKeyEvent(LogicalKeyboardKey.f2);
    await settle(t, 6);
    expect(find.widgetWithText(TextField, 'b.pdf'), findsOneWidget);
    // 输入框内按 Delete 不得触发删除文件
    await t.sendKeyEvent(LogicalKeyboardKey.delete);
    await settle(t, 3);
    expect(find.byType(Dialog), findsOneWidget);
    await closeApp(t);
  }, variant: linux);

  testWidgets('桌面：方向键移动选中，Shift 扩选，Enter 打开', (t) async {
    await openApp(t, 1280);
    Future<void> press(LogicalKeyboardKey key) async {
      await t.sendKeyEvent(key);
      await settle(t, 3);
    }

    await press(LogicalKeyboardKey.arrowDown);
    expect(selectedRows(t), ['Fotos']);
    await press(LogicalKeyboardKey.arrowDown);
    expect(selectedRows(t), ['a.txt']);
    await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await press(LogicalKeyboardKey.arrowDown);
    await press(LogicalKeyboardKey.arrowDown);
    expect(selectedRows(t), ['a.txt', 'b.pdf', 'c.zip']);
    await press(LogicalKeyboardKey.arrowUp);
    expect(selectedRows(t), ['a.txt', 'b.pdf']);
    await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await press(LogicalKeyboardKey.arrowUp);
    expect(selectedRows(t), ['a.txt']);
    await press(LogicalKeyboardKey.arrowUp);
    await press(LogicalKeyboardKey.arrowUp); // 已在首行
    expect(selectedRows(t), ['Fotos']);
    await press(LogicalKeyboardKey.enter);
    await settle(t);
    expect(row('dentro.txt'), findsOneWidget);
    await closeApp(t);
  }, variant: linux);

  testWidgets('桌面：拖动已选中的文件到文件夹即移动', (t) async {
    fakeMoves.clear();
    // 宽屏 SnackBar 需要应用主题（floating）
    await openApp(t, 1280, theme: AppTheme.light);
    await t.tap(row('a.txt'));
    await settle(t, 8);
    expect(selectedRows(t), ['a.txt']);
    final g = await t.startGesture(t.getCenter(row('a.txt')),
        kind: PointerDeviceKind.mouse, buttons: kPrimaryButton);
    await g.moveTo(t.getCenter(row('Fotos')));
    await t.pump();
    await g.up();
    await settle(t);
    expect(fakeMoves.single['uris'], ['cloudreve://my/a.txt']);
    expect(fakeMoves.single['dst'], 'cloudreve://my/Fotos');
    await closeApp(t);
  }, variant: linux);

  testWidgets('桌面：按住左键拖动框选', (t) async {
    await openApp(t, 1280);
    final g = await t.startGesture(t.getCenter(row('a.txt')),
        kind: PointerDeviceKind.mouse, buttons: kPrimaryButton);
    await g.moveTo(t.getCenter(row('c.zip')));
    await t.pump();
    expect(selectedRows(t), ['a.txt', 'b.pdf', 'c.zip']);
    await g.moveTo(t.getCenter(row('b.pdf'))); // 缩小框选范围
    await g.up();
    await settle(t, 6);
    expect(selectedRows(t), ['a.txt', 'b.pdf']);
    expect(find.text(l10n.compressToZip), findsNothing);

    await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    final add = await t.startGesture(t.getCenter(row('d.docx')),
        kind: PointerDeviceKind.mouse, buttons: kPrimaryButton);
    await add.moveBy(const Offset(40, 0));
    await add.up();
    await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settle(t, 2);
    expect(selectedRows(t), ['a.txt', 'b.pdf', 'd.docx']);
    await closeApp(t);
  }, variant: linux);

  testWidgets('桌面：框选拖到边缘时自动滚动，滚出的项目保持选中', (t) async {
    final original = [...names];
    names.addAll([for (var i = 0; i < 60; i++) 'f$i.txt']);
    addTearDown(() => names
      ..clear()
      ..addAll(original));
    await openApp(t, 1280);
    // 拖动滚动条不触发框选
    final list = t.getRect(find
        .ancestor(of: row('a.txt'), matching: find.byType(Scrollable))
        .first);
    final bar = await t.startGesture(list.topRight + const Offset(-6, 10),
        kind: PointerDeviceKind.mouse);
    await bar.moveBy(const Offset(0, 100));
    await t.pump();
    expect(selectedRows(t), isEmpty);
    await bar.moveBy(const Offset(0, -100));
    await bar.up();
    await settle(t, 2);
    final g = await t.startGesture(t.getCenter(row('a.txt')),
        kind: PointerDeviceKind.mouse, buttons: kPrimaryButton);
    await g.moveTo(const Offset(700, 799));
    for (var i = 0; i < 300; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(row('a.txt'), findsNothing);
    expect(row('f59.txt'), findsOneWidget);
    await g.up();
    await settle(t, 2);
    expect(find.text(l10n.selectedCount(names.length - 1)), findsWidgets);
    await closeApp(t);
  }, variant: linux);

  test('桌面下载：同名自动编号，不覆盖，也不写到目录之外', () async {
    final tmp = await Directory.systemTemp.createTemp('dl');
    addTearDown(() => tmp.delete(recursive: true));
    final dir = Directory('${tmp.path}/Descargas');
    Future<String> save(String name, String text) async {
      final f = File('${tmp.path}/src')..writeAsStringSync(text);
      final dest = await moveIntoDirectory(f, dir, name);
      expect(f.existsSync(), isFalse);
      return dest.substring(dir.path.length + 1);
    }

    expect(await save('a.txt', '1'), 'a.txt');
    expect(await save('a.txt', '2'), 'a (1).txt');
    expect(File('${dir.path}/a.txt').readAsStringSync(), '1');
    expect(await save('../x', '3'), '.._x');
  });

  test('iOS 下载存入文档目录，不调用 Android 专有通道', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = null;
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    // 旧设置为「应用目录」时同样生效
    SharedPreferences.setMockInitialValues({'downloadDirMode': 'app'});
    final tmp = await Directory.systemTemp.createTemp('ios_dl');
    addTearDown(() => tmp.delete(recursive: true));
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (call) async => '${tmp.path}/${call.method}');
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((req) {
      req.response
        ..write('hola')
        ..close();
    });

    await DownloadManager.instance
        .startDownload('a.txt', 'http://127.0.0.1:${server.port}/f');

    final task = DownloadManager.instance.tasks.last;
    expect(task.error, isNull);
    expect(task.savePath, '${tmp.path}/getApplicationDocumentsDirectory/a.txt');
    expect(File(task.savePath).readAsStringSync(), 'hola');
    await DownloadManager.instance.remove(task);
  });

  test('桌面清理缓存绝不包含系统共用的临时目录', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (c) async => c.method == 'getTemporaryDirectory' ? '/tmp' : '/data');
    final dirs = (await AppCache.cacheDirs()).map((d) => d.path);
    expect(dirs, isNot(contains('/tmp')));
    expect(dirs, contains('/data/downloads'));
  }, skip: !(Platform.isLinux || Platform.isMacOS));
}
