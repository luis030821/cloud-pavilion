import 'dart:convert';
import 'dart:io';

import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/model/FileItemModel.dart';
import 'package:cloudpavilion/page/preview/PreviewPage.dart';
import 'package:cloudpavilion/util/ExternalOpener.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late HttpServer server;
  late Directory root;
  late String base;
  // 模拟的云端：URI → (版本, 内容)
  final cloud = <String, (String, String)>{};
  var hits = 0;
  var downloadStatus = 200;
  var rejectUploads = false;
  Map? session;

  const uri = 'cloudreve://my/a%20b.docx';

  setUp(() async {
    HttpOverrides.global = null;
    cloud
      ..clear()
      ..[uri] = ('1', 'v1');
    hits = 0;
    downloadStatus = 200;
    rejectUploads = false;
    root = await Directory.systemTemp.createTemp('open_test');
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    base = 'http://127.0.0.1:${server.port}';
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({
      'CurrentBaseUrl': base,
      'currentUserName': 'u',
      'isLogin': true,
    });
    server.listen((req) async {
      final body = await utf8.decodeStream(req);
      final res = req.response;
      if (req.uri.path == '/f') {
        hits++;
        res.statusCode = downloadStatus;
        res.write(cloud[uri]!.$2);
        await res.close();
        return;
      }
      res.headers.contentType = ContentType.json;
      Object? data;
      var code = 0;
      if (req.uri.path == '/api/v4/file/info') {
        final f = cloud[req.uri.queryParameters['uri']];
        if (f == null) code = 40016;
        data = {'primary_entity': f?.$1, 'size': f?.$2.length};
      } else if (req.method == 'PUT') {
        session = jsonDecode(body);
        if (rejectUploads) code = 50000;
        data = {'session_id': 's', 'chunk_size': 0};
      } else if (req.uri.path == '/api/v4/file/upload/s/0') {
        cloud[session!['uri']] = ('up${cloud.length}$body', body);
      }
      res.write(jsonEncode({'code': code, 'data': data, 'msg': ''}));
      await res.close();
    });
  });
  tearDown(() async {
    await server.close(force: true);
    await root.delete(recursive: true);
  });

  FileItemModel item([String name = 'a b.docx']) => FileItemModel(
      type: 0,
      id: 'x',
      name: name,
      size: 2,
      path: uri,
      primaryEntity: cloud[uri]!.$1);
  Future<File> fetch([FileItemModel? i]) =>
      fetchForOpen(i ?? item(), root, () async => '$base/f');

  test('同版本复用本地副本，新版本重新下载，文件名不会越出目录', () async {
    final first = await fetch();
    expect(first.path, endsWith('/a b.docx'));
    expect(await first.readAsString(), 'v1');
    await fetch();
    expect(hits, 1);
    cloud[uri] = ('2', 'v2');
    expect(await (await fetch()).readAsString(), 'v2');
    final evil = await fetch(item('../../x.pdf'));
    expect(evil.parent.parent.path, root.path);
  });

  test('下载失败不会留下可复用的文件', () async {
    downloadStatus = 500;
    await expectLater(fetch(), throwsA(isA<DioException>()));
    downloadStatus = 200;
    expect(await (await fetch()).readAsString(), 'v1');
  });

  test('外部修改覆盖云端旧版本；未修改时不上传', () async {
    session = null;
    final f = await fetch();
    await uploadEdits(root: root);
    expect(session, isNull);
    await f.writeAsString('edited');
    await uploadEdits(root: root);
    expect(session!['previous'], '1');
    expect(cloud.keys, [uri]);
    expect(cloud[uri]!.$2, 'edited');
    // 再次修改基于刚上传的版本，不算冲突
    await f.writeAsString('edited twice');
    await uploadEdits(root: root);
    expect(cloud.keys, [uri]);
    expect(cloud[uri]!.$2, 'edited twice');
  });

  test('云端同时被修改：两份都保留', () async {
    final f = await fetch();
    await f.writeAsString('mine');
    cloud[uri] = ('2', 'theirs');
    await uploadEdits(root: root);
    expect(cloud[uri]!.$2, 'theirs');
    final copy = cloud.keys.singleWhere((k) => k != uri);
    expect(Uri.decodeComponent(copy), contains('a b (${l10n.syncConflictTag}'));
    expect(cloud[copy]!.$2, 'mine');
  });

  test('上传失败时保留修改并在下次重试；其他账号不会上传', () async {
    final f = await fetch();
    await f.writeAsString('mine');
    rejectUploads = true;
    await uploadEdits(root: root);
    // 即使云端已有新版本，重新打开也不会覆盖未上传的修改
    cloud[uri] = ('2', 'theirs');
    expect(await (await fetch()).readAsString(), 'mine');
    cloud[uri] = ('1', 'v1');
    rejectUploads = false;
    final sp = await SharedPreferences.getInstance();
    await sp.setString('currentUserName', 'other');
    await uploadEdits(root: root);
    expect(cloud[uri]!.$2, 'v1');
    await sp.setString('currentUserName', 'u');
    await uploadEdits(root: root);
    expect(cloud[uri]!.$2, 'mine');
  });

  testWidgets('无法预览的文件提供「用其他应用打开」', (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: PreviewPage(
            fileUri: '', fileName: 'a.zip', siblings: [item('a.zip')])));
    expect(find.text(l10n.openWithApp), findsOneWidget);
  });
}
