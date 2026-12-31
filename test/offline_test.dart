import 'dart:convert';
import 'dart:io';

import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/model/FileItemModel.dart';
import 'package:cloudpavilion/page/index/offline.dart';
import 'package:cloudpavilion/util/AppCache.dart';
import 'package:cloudpavilion/util/ExternalOpener.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late HttpServer server;
  late Directory support;
  late Directory root;
  // 模拟的云端：URI → (版本, 内容)
  final cloud = <String, (String, String)>{};
  var down = false;
  var downloadStatus = 200;
  var downloads = 0;

  const uri = 'cloudreve://my/a.txt';

  setUp(() async {
    HttpOverrides.global = null;
    cloud
      ..clear()
      ..[uri] = ('1', 'v1');
    down = false;
    downloadStatus = 200;
    downloads = 0;
    support = await Directory.systemTemp.createTemp('offline_test');
    root = Directory('${support.path}/open');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (call) async => call.method == 'getTemporaryDirectory'
                ? '${support.path}/tmp'
                : support.path);
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final base = 'http://127.0.0.1:${server.port}';
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({
      'CurrentBaseUrl': base,
      'currentUserName': 'u',
      'isLogin': true,
    });
    String? session;
    server.listen((req) async {
      final body = await utf8.decodeStream(req);
      final res = req.response;
      if (down) {
        res.statusCode = 503;
        await res.close();
        return;
      }
      if (req.uri.path == '/f') {
        downloads++;
        res.statusCode = downloadStatus;
        res.write(cloud[req.uri.queryParameters['uri']]!.$2);
        await res.close();
        return;
      }
      res.headers.contentType = ContentType.json;
      Object? data;
      var code = 0;
      if (req.uri.path == '/api/v4/file/info') {
        final f = cloud[req.uri.queryParameters['uri']];
        if (f == null) code = 40016;
        data = {'id': 'x', 'primary_entity': f?.$1, 'size': f?.$2.length};
      } else if (req.uri.path == '/api/v4/file/url') {
        final u = (jsonDecode(body)['uris'] as List).first as String;
        data = {
          'urls': [
            {'url': '$base/f?uri=${Uri.encodeQueryComponent(u)}'}
          ]
        };
      } else if (req.method == 'PUT') {
        session = jsonDecode(body)['uri'];
        data = {'session_id': 's', 'chunk_size': 0};
      } else if (req.uri.path == '/api/v4/file/upload/s/0') {
        cloud[session!] = ('up${cloud.length}$body', body);
      }
      res.write(jsonEncode({'code': code, 'data': data, 'msg': ''}));
      await res.close();
    });
  });
  tearDown(() async {
    await server.close(force: true);
    await support.delete(recursive: true);
    debugDefaultTargetPlatformOverride = null;
  });

  FileItemModel item({int type = 0}) => FileItemModel(
      type: type,
      id: 'x',
      name: 'a.txt',
      size: 2,
      path: uri,
      primaryEntity: '1');

  Future<String> content() async =>
      (await offlineFiles(root: root)).single.file.readAsString();

  /// 越过 15 分钟的间隔：换一个账号刷新一次
  Future<void> expireInterval() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString('currentUserName', 'z');
    await keepOffline([item()], root: root);
    await refreshOffline(root: root);
    await removeOffline('x', root: root);
    await sp.setString('currentUserName', 'u');
  }

  test('标记即下载；服务器不可用时仍可列出和打开；文件夹忽略', () async {
    expect(await keepOffline([item(), item(type: 1)], root: root), 0);
    down = true;
    final f = (await offlineFiles(root: root)).single;
    expect((f.name, f.size, f.gone), ('a.txt', 2, false));
    expect(await f.file.readAsString(), 'v1');
    expect(offlineIds, {'x'});
    expect(offlineAction([item()], () {}).label, l10n.offlineRemove);
  });

  test('版本变化时刷新；间隔内不重复请求', () async {
    await keepOffline([item()], root: root);
    await expireInterval();
    cloud[uri] = ('2', 'v2');
    await refreshOffline(root: root);
    expect(await content(), 'v2');
    cloud[uri] = ('3', 'v3');
    await refreshOffline(root: root);
    expect(await content(), 'v2');
  });

  test('刷新失败或断网时保留旧副本，恢复后下次即重试', () async {
    await keepOffline([item()], root: root);
    await expireInterval();
    cloud[uri] = ('2', 'v2');
    downloadStatus = 500;
    await refreshOffline(root: root);
    expect(await content(), 'v1');
    down = true;
    await refreshOffline(root: root);
    expect(await content(), 'v1');
    down = false;
    downloadStatus = 200;
    await refreshOffline(root: root);
    expect(await content(), 'v2');
  });

  test('首次下载失败保留登记，之后刷新补上', () async {
    downloadStatus = 500;
    expect(await keepOffline([item()], root: root), 1);
    expect((await offlineFiles(root: root)).single.file.existsSync(), isFalse);
    await expireInterval();
    downloadStatus = 200;
    await refreshOffline(root: root);
    expect(await content(), 'v1');
  });

  test('「仅 WiFi」时移动网络下不下载', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('dev.fluttercommunity.plus/connectivity'),
            (call) async => ['mobile']);
    (await SharedPreferences.getInstance()).setBool('wifiOnly', true);
    expect(await keepOffline([item()], root: root), 1);
    expect(downloads, 0);
  });

  test('云端删除后保留本地副本并标记', () async {
    await keepOffline([item()], root: root);
    await expireInterval();
    cloud.remove(uri);
    await refreshOffline(root: root);
    final f = (await offlineFiles(root: root)).single;
    expect(f.gone, isTrue);
    expect(await f.file.readAsString(), 'v1');
  });

  test('本地修改不会被刷新覆盖：上传失败时保留，冲突时另存后取回云端版本', () async {
    await keepOffline([item()], root: root);
    await expireInterval();
    final file = (await offlineFiles(root: root)).single.file;
    await file.writeAsString('mine');
    cloud[uri] = ('2', 'theirs');
    down = true;
    await refreshOffline(root: root);
    expect(await file.readAsString(), 'mine');
    down = false;
    await refreshOffline(root: root);
    final copy = cloud.keys.singleWhere((k) => k != uri);
    expect(cloud[copy]!.$2, 'mine');
    expect(cloud[uri]!.$2, 'theirs');
    expect(await content(), 'theirs');
  });

  test('账号之间互不可见、互不影响', () async {
    await keepOffline([item()], root: root);
    final sp = await SharedPreferences.getInstance();
    await sp.setString('currentUserName', 'other');
    expect(await offlineFiles(root: root), isEmpty);
    expect(offlineIds, isEmpty);
    await removeOffline('x', root: root);
    await sp.setString('currentUserName', 'u');
    expect(await content(), 'v1');
  });

  test('七天清理与清除缓存都保留离线文件', () async {
    await keepOffline([item()], root: root);
    await for (final e in root.list()) {
      if (e is File && e.path.endsWith('.json')) {
        await e.setLastModified(
            DateTime.now().subtract(const Duration(days: 30)));
      }
    }
    await uploadEdits(root: root);
    await AppCache.clearAllCache();
    expect(await content(), 'v1');
  });

  test('取消离线删除副本；有未上传修改时保留文件', () async {
    await keepOffline([item()], root: root);
    final file = (await offlineFiles(root: root)).single.file;
    expect(await removeOffline('x', root: root), isTrue);
    expect(file.existsSync(), isFalse);
    expect(await root.list().toList(), isEmpty);

    await keepOffline([item()], root: root);
    await file.writeAsString('mine');
    expect(await removeOffline('x', root: root), isFalse);
    expect(await file.readAsString(), 'mine');
    expect(await offlineFiles(root: root), isEmpty);
  });

  testWidgets('离线页面在断网时列出文件，可打开和删除', (tester) async {
    await tester.runAsync(() => keepOffline([item()]));
    down = true;
    Future<void> settle() async {
      for (var i = 0; i < 40; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await tester.pumpWidget(const MaterialApp(home: OfflinePage()));
    await settle();
    expect(find.text('a.txt'), findsOneWidget);
    await tester.tap(find.text('a.txt'));
    await settle();
    expect(find.text('v1'), findsOneWidget);
    await tester.pageBack();
    await settle();
    await tester.tap(find.byTooltip(l10n.offlineRemove));
    await settle();
    expect(find.text(l10n.offlineEmpty), findsOneWidget);
  });
}
