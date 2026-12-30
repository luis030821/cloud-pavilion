import 'dart:convert';
import 'dart:io';

import 'package:cloudpavilion/api/FileApi.dart';
import 'package:cloudpavilion/config/AppWidgets.dart';
import 'package:cloudpavilion/model/FileItemModel.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 1×1 透明 PNG
final png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==');

void main() {
  testWidgets('缩略图命中磁盘缓存后不再请求，换成无缩略图的文件时不残留', (t) async {
    final tmp = Directory.systemTemp.createTempSync('thumb_test');
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => tmp.path);
    FlutterSecureStorage.setMockInitialValues({});
    HttpOverrides.global = null;
    var thumbRequests = 0, imageRequests = 0;
    late HttpServer server;
    await t.runAsync(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) async {
        if (req.uri.path == '/api/v4/file/thumb') {
          thumbRequests++;
          req.response.headers.contentType = ContentType.json;
          req.response.write(jsonEncode({
            'code': 0,
            'data': {'url': '/img.png'}
          }));
        } else {
          imageRequests++;
          req.response.headers.contentType = ContentType('image', 'png');
          req.response.add(png);
        }
        await req.response.close();
      });
    });
    SharedPreferences.setMockInitialValues(
        {'CurrentBaseUrl': 'http://127.0.0.1:${server.port}'});

    FileItemModel file(String name) => FileItemModel(
        type: 0,
        id: name,
        name: name,
        size: 1,
        path: 'cloudreve://my/$name',
        primaryEntity: 'e1');

    Future<void> show(FileItemModel? f) async {
      await t.pumpWidget(MaterialApp(
          home: f == null
              ? const SizedBox()
              : GridThumb(file: f, size: 50)));
      for (var i = 0; i < 40; i++) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump(const Duration(milliseconds: 20));
      }
    }

    await show(file('a.jpg'));
    expect(find.byType(Image), findsOneWidget);
    expect((thumbRequests, imageRequests), (1, 1));

    await show(null);
    FileApi.clearUrlCacheForTest(); // 模拟签名地址过期
    await show(file('a.jpg'));
    expect(find.byType(Image), findsOneWidget);
    expect((thumbRequests, imageRequests), (1, 1));

    await show(file('b.zip')); // 同一个 State 换成无缩略图的文件
    expect(find.byType(Image), findsNothing);

    await t.runAsync(() => server.close(force: true));
    await t.pump(const Duration(minutes: 1));
  });
}
