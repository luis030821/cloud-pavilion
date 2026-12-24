import 'dart:io';

import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/model/FileItemModel.dart';
import 'package:cloudpavilion/page/preview/PreviewPage.dart';
import 'package:cloudpavilion/util/ExternalOpener.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late HttpServer server;
  late Directory root;
  var hits = 0;
  var status = 200;

  setUp(() async {
    HttpOverrides.global = null;
    hits = 0;
    status = 200;
    root = await Directory.systemTemp.createTemp('open_test');
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) {
      hits++;
      req.response
        ..statusCode = status
        ..write('v$hits')
        ..close();
    });
  });
  tearDown(() async {
    await server.close(force: true);
    await root.delete(recursive: true);
  });

  FileItemModel item(String entity, [String name = 'a b.pdf']) => FileItemModel(
      type: 0, id: 'x', name: name, size: 2, path: '', primaryEntity: entity);
  Future<File> fetch(FileItemModel i) =>
      fetchForOpen(i, root, () async => 'http://127.0.0.1:${server.port}/f');

  test('同版本复用本地副本，新版本重新下载，文件名不会越出目录', () async {
    final first = await fetch(item('1'));
    expect(first.path, endsWith('/a b.pdf'));
    expect(await first.readAsString(), 'v1');
    await fetch(item('1'));
    expect(hits, 1);
    expect(await (await fetch(item('2'))).readAsString(), 'v2');
    final evil = await fetch(item('3', '../../x.pdf'));
    expect(evil.parent.parent.path, root.path);
  });

  test('下载失败不会留下可复用的文件', () async {
    status = 500;
    await expectLater(fetch(item('1')), throwsA(isA<DioException>()));
    status = 200;
    expect(await (await fetch(item('1'))).readAsString(), 'v2');
  });

  testWidgets('无法预览的文件提供「用其他应用打开」', (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: PreviewPage(
            fileUri: '', fileName: 'a.zip', siblings: [item('1', 'a.zip')])));
    expect(find.text(l10n.openWithApp), findsOneWidget);
  });
}
