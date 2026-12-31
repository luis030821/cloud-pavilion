import 'dart:convert';
import 'dart:io';

import 'package:cloudpavilion/api/FileApi.dart';
import 'package:cloudpavilion/config/AppTheme.dart';
import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/page/index/trash.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('清空回收站：包含尚未加载的页，确认数量与实际一致', (tester) async {
    late HttpServer server;
    final remote = [for (var i = 0; i < 60; i++) 'cloudreve://trash/f$i'];
    final deleted = <String>[];
    await tester.runAsync(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) async {
        final body = await utf8.decodeStream(req);
        Object data = {};
        if (req.method == 'DELETE') {
          final json = jsonDecode(body);
          expect(json['skip_soft_delete'], isTrue);
          deleted.addAll((json['uris'] as List).cast());
          remote.removeWhere(deleted.contains);
        } else {
          final from =
              int.tryParse(req.uri.queryParameters['next_page_token'] ?? '') ??
                  0;
          final to = from + 50;
          data = {
            'files': [
              for (final p in remote.skip(from).take(50))
                {'type': 0, 'id': p, 'name': p.split('/').last, 'path': p}
            ],
            'pagination': {
              'is_cursor': true,
              'next_token': to < remote.length ? '$to' : ''
            },
          };
        }
        req.response.headers.contentType = ContentType.json;
        req.response.write(jsonEncode({'code': 0, 'data': data}));
        await req.response.close();
      });
    });
    SharedPreferences.setMockInitialValues(
        {'CurrentBaseUrl': 'http://127.0.0.1:${server.port}'});
    FlutterSecureStorage.setMockInitialValues({});
    HttpOverrides.global = null;
    FileApi.clearAllCache();

    Future<void> waitFor(bool Function() done) async {
      for (var i = 0; i < 100 && !done(); i++) {
        await tester
            .runAsync(() => Future.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(done(), isTrue);
    }

    await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: const TrashPage()));
    await waitFor(() => find.text('f0').evaluate().isNotEmpty);
    await tester.tap(find.text(l10n.emptyAction));
    await waitFor(
        () => find.text(l10n.emptyTrashConfirm(60)).evaluate().isNotEmpty);
    expect(deleted, isEmpty);
    await tester.tap(find.text(l10n.ok).last);
    await waitFor(() => remote.isEmpty);
    expect(deleted, hasLength(60));
    // 等待删除后的刷新完成，避免遗留请求计时器
    await waitFor(() => find.text('f0').evaluate().isEmpty);

    await tester.pump(const Duration(seconds: 5));
    await tester.runAsync(() => server.close(force: true));
  });
}
