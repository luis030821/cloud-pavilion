import 'dart:convert';
import 'dart:io';

import 'package:cloudpavilion/api/FileApi.dart';
import 'package:cloudpavilion/config/AppWidgets.dart';
import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/util/DownloadManager.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const uri = 'cloudreve://my/a.txt';

/// 位 7（下载）、8（元数据）、20（版本控制）
final allCaps = base64Encode([0x80, 0x01, 0x10]);

void main() {
  late HttpServer server;
  late List<(String, String, Object?)> calls;
  late Map<String, dynamic> info;

  /// 非 GET 请求的应答
  late Object Function(String path) answer;

  Map<String, dynamic> version(String id, String day, String by) => {
        'id': id,
        'type': 0,
        'size': 2048,
        'created_at': '2026-01-${day}T10:00:00Z',
        'created_by': {'nickname': by},
      };

  setUp(() {
    FileApi.clearUrlCacheForTest();
    calls = [];
    answer = (path) => {
          'code': 0,
          'data': {
            'urls': [
              {'url': 'http://127.0.0.1:1/f'}
            ]
          }
        };
    info = {
      'type': 0,
      'size': 2048,
      'path': uri,
      'owned': true,
      'capability': allCaps,
      'primary_entity': 'v2',
      'extended_info': {
        'entities': [
          version('v1', '01', 'ana'),
          version('v2', '02', 'bob'),
          {'id': 'thumb', 'type': 1, 'size': 1},
        ]
      },
    };
  });

  Future<void> serve() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final text = await utf8.decodeStream(req);
      calls.add(
          (req.method, req.uri.path, text.isEmpty ? null : jsonDecode(text)));
      req.response.headers.contentType = ContentType.json;
      req.response.write(jsonEncode(req.method == 'GET'
          ? {'code': 0, 'data': info}
          : answer(req.uri.path)));
      await req.response.close();
    });
    SharedPreferences.setMockInitialValues(
        {'CurrentBaseUrl': 'http://127.0.0.1:${server.port}'});
    FlutterSecureStorage.setMockInitialValues({});
    HttpOverrides.global = null;
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 15; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> open(WidgetTester tester) async {
    await tester.runAsync(serve);
    FileApi.clearAllCache();
    await tester.pumpWidget(MaterialApp(
      builder: FlutterSmartDialog.init(),
      navigatorObservers: [FlutterSmartDialog.observer],
      home: const Scaffold(body: FileDetails(uri: uri, name: 'a.txt')),
    ));
    await settle(tester);
  }

  Future<void> close(WidgetTester tester) async {
    // SmartDialog 的提示队列是全局的，不清掉会带进下一个用例
    SmartDialog.dismiss(status: SmartStatus.allToast);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() => server.close(force: true));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(seconds: 5));
    }
  }

  Iterable<(String, String, Object?)> writes() =>
      calls.where((c) => c.$1 != 'GET');

  Future<void> choose(WidgetTester tester, int row, String item) async {
    final menu = find.byTooltip(l10n.versionActions).at(row);
    await tester.ensureVisible(menu);
    await tester.pumpAndSettle();
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text(item));
    await settle(tester);
  }

  testWidgets('版本接口的方法、路径与请求体；指定版本直链不污染缓存', (tester) async {
    await tester.runAsync(() async {
      await serve();
      await FileApi.setCurrentVersion(uri, 'v1');
      await FileApi.deleteVersion(uri, 'v1');
      await FileApi.getEntityDownloadUrl(uri, 'v1');
    });
    expect(calls.map((c) => '${c.$1} ${c.$2}'), [
      'POST /api/v4/file/version/current',
      'DELETE /api/v4/file/version',
      'POST /api/v4/file/url',
    ]);
    expect(calls[0].$3, {'uri': uri, 'version': 'v1'});
    expect(calls[1].$3, {'uri': uri, 'version': 'v1'});
    expect(calls[2].$3, {
      'uris': [uri],
      'download': true,
      'entity': 'v1'
    });
    await close(tester);
  });

  testWidgets('恢复版本后丢弃该文件的直链与详情缓存', (tester) async {
    await tester.runAsync(() async {
      await serve();
      await FileApi.getDownloadUrl(uri);
      await FileApi.getFileInfo(uri);
      await FileApi.setCurrentVersion(uri, 'v1');
      await FileApi.getDownloadUrl(uri);
      await FileApi.getFileInfo(uri);
    });
    expect(calls.where((c) => c.$2 == '/api/v4/file/url'), hasLength(2));
    expect(calls.where((c) => c.$2 == '/api/v4/file/info'), hasLength(2));
    await close(tester);
  });

  testWidgets('历史版本：列表、恢复与删除需确认并刷新', (tester) async {
    await open(tester);
    expect(find.text(l10n.versionHistory), findsOneWidget);
    expect(find.text(l10n.versionCurrent), findsOneWidget);
    expect(find.text('2.0 KB · ana'), findsOneWidget);
    expect(find.byTooltip(l10n.versionActions), findsNWidgets(2));
    expect(tester
            .getSize(find.ancestor(
                of: find.byTooltip(l10n.versionActions).first,
                matching: find.byType(IconButton)))
            .height,
        greaterThanOrEqualTo(48));

    // 当前版本（排在最前）只能下载
    await tester.ensureVisible(find.byTooltip(l10n.versionActions).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(l10n.versionActions).first);
    await tester.pumpAndSettle();
    expect(find.text(l10n.download), findsOneWidget);
    expect(find.text(l10n.restoreVersion), findsNothing);
    expect(find.text(l10n.deleteVersion), findsNothing);
    await tester.tapAt(Offset.zero);
    await tester.pumpAndSettle();

    await choose(tester, 1, l10n.restoreVersion);
    expect(writes(), isEmpty);
    await tester.tap(find.text(l10n.ok));
    await settle(tester);
    expect(writes().single.$2, '/api/v4/file/version/current');
    expect(calls.where((c) => c.$1 == 'GET'), hasLength(2));

    calls.clear();
    await choose(tester, 1, l10n.deleteVersion);
    expect(find.textContaining('无法恢复'), findsOneWidget);
    await tester.tap(find.text(l10n.cancel));
    await settle(tester);
    expect(writes(), isEmpty);
    await choose(tester, 1, l10n.deleteVersion);
    await tester.tap(find.text(l10n.delete));
    await settle(tester);
    expect(writes().single.$1, 'DELETE');
    expect(writes().single.$3, {'uri': uri, 'version': 'v1'});
    await close(tester);
  });

  testWidgets('下载旧版本不带 sourceUri，避免续传换成当前版本', (tester) async {
    await open(tester);
    await choose(tester, 1, l10n.download);
    expect((writes().single.$3 as Map)['entity'], 'v1');
    final task = DownloadManager.instance.tasks.last;
    expect(task.sourceUri, isEmpty);
    DownloadManager.instance.tasks.clear();
    await close(tester);
  });

  testWidgets('非所有者没有恢复 / 删除；单一版本不显示历史', (tester) async {
    info['owned'] = false;
    await open(tester);
    await tester.ensureVisible(find.byTooltip(l10n.versionActions).last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(l10n.versionActions).last);
    await tester.pumpAndSettle();
    expect(find.text(l10n.download), findsOneWidget);
    expect(find.text(l10n.restoreVersion), findsNothing);
    await tester.tapAt(Offset.zero);
    await tester.pumpAndSettle();
    await close(tester);

    (info['extended_info'] as Map)['entities'] = [version('v2', '02', 'bob')];
    await open(tester);
    expect(find.text(l10n.versionHistory), findsNothing);
    await close(tester);
  });

  testWidgets('标签接口只改动 tag: 键', (tester) async {
    await tester.runAsync(() async {
      await serve();
      await FileApi.patchTag(uri, '工作');
      await FileApi.patchTag(uri, '工作', remove: true);
    });
    expect(calls.map((c) => '${c.$1} ${c.$2}').toSet(),
        {'PATCH /api/v4/file/metadata'});
    expect(calls[0].$3, {
      'uris': [uri],
      'patches': [
        {'key': 'tag:工作', 'value': ''}
      ]
    });
    expect(calls[1].$3, {
      'uris': [uri],
      'patches': [
        {'key': 'tag:工作', 'remove': true}
      ]
    });
    await close(tester);
  });

  testWidgets('标签：显示、添加、移除；已有标签不覆盖颜色', (tester) async {
    info['metadata'] = {'tag:work': '#ff0000', 'music:title': 'x'};
    await open(tester);
    expect(find.text('work'), findsOneWidget);
    expect(find.text('x'), findsNothing);
    expect(find.byIcon(Icons.circle), findsOneWidget);
    for (final tip in [l10n.addTag, l10n.removeTag('work')]) {
      final button =
          find.ancestor(of: find.byTooltip(tip), matching: find.byType(IconButton));
      expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
    }

    Future<void> add(String name) async {
      await tester.tap(find.byTooltip(l10n.addTag));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), name);
      await tester.tap(find.text(l10n.ok));
      await settle(tester);
    }

    await add('work');
    expect(writes(), isEmpty);
    await add(' home ');
    expect((writes().single.$3 as Map)['patches'], [
      {'key': 'tag:home', 'value': ''}
    ]);

    calls.clear();
    await tester.tap(find.byTooltip(l10n.removeTag('work')));
    await settle(tester);
    expect((writes().single.$3 as Map)['patches'], [
      {'key': 'tag:work', 'remove': true}
    ]);
    expect(calls.where((c) => c.$1 == 'GET'), hasLength(1));
    await close(tester);
  });

  testWidgets('非所有者只能查看标签', (tester) async {
    info['owned'] = false;
    info['metadata'] = {'tag:work': ''};
    await open(tester);
    expect(find.text('work'), findsOneWidget);
    expect(find.byTooltip(l10n.addTag), findsNothing);
    expect(find.byTooltip(l10n.removeTag('work')), findsNothing);
    await close(tester);
  });

  testWidgets('文件夹显示汇总大小；统计不完整时标 ≥', (tester) async {
    info = {'type': 1, 'size': 0, 'path': uri};
    for (final (completed, text) in [(true, '3.0 KB'), (false, '≥ 3.0 KB')]) {
      info['folder_summary'] = {'size': 3072, 'completed': completed};
      await open(tester);
      expect(find.text(text), findsOneWidget);
      await close(tester);
    }
  });

  testWidgets('直链：确认后请求并复制到剪贴板', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    answer = (_) => {
          'code': 0,
          'data': [
            {'link': 'https://x/f/abc/a.txt', 'file_url': uri}
          ]
        };
    await open(tester);
    final button = find.text(l10n.copyDirectLink);
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text(l10n.directLinkConfirm), findsOneWidget);
    await tester.tap(find.text(l10n.cancel));
    await settle(tester);
    expect(writes(), isEmpty);

    await tester.tap(button);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.ok));
    await settle(tester);
    final call = writes().single;
    expect((call.$1, call.$2), ('PUT', '/api/v4/file/source'));
    expect(call.$3, {
      'uris': [uri]
    });
    expect(copied, 'https://x/f/abc/a.txt');
    expect(find.text(l10n.linkCopied(copied!)), findsOneWidget);
    await close(tester);
  });

  testWidgets('直链：用户组不允许时提示原因', (tester) async {
    answer = (_) => {'code': 40007, 'msg': ''};
    await open(tester);
    await tester.ensureVisible(find.text(l10n.copyDirectLink));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.copyDirectLink));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.ok));
    await settle(tester);
    expect(find.text(l10n.directLinkNotAllowed), findsOneWidget);
    await close(tester);
  });
}
