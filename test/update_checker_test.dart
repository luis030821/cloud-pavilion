import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/util/UpdateChecker.dart';
import 'package:cloudpavilion/util/Updater.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Serves the release info and fails every package download.
class _Adapter implements HttpClientAdapter {
  int downloads = 0;

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    if (options.uri.host != 'api.github.com') {
      downloads++;
      return ResponseBody.fromString('', 500);
    }
    return ResponseBody.fromString(
        jsonEncode({
          'tag_name': 'v9.0.0',
          'assets': [
            for (final s in ['linux-x64.tar.gz', 'windows-x64.zip'])
              {
                'name': 'app-$s',
                'browser_download_url': 'https://example.com/app-$s',
                'digest': 'sha256:00',
              }
          ],
        }),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType]
        });
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  testWidgets('still prompts when the automatic download fails',
      (tester) async {
    SharedPreferences.setMockInitialValues({Updater.autoKey: true});
    PackageInfo.setMockInitialValues(
        appName: 'a',
        packageName: 'a',
        version: '1.0.0',
        buildNumber: '1',
        buildSignature: '');
    final adapter = _Adapter();
    UpdateChecker.dio.httpClientAdapter = adapter;
    late BuildContext context;
    await tester
        .pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (c) {
      context = c;
      return const SizedBox();
    }))));

    await tester.runAsync(() async {
      UpdateChecker.check(context: context);
      await Future<void>.delayed(const Duration(seconds: 1));
    });
    await tester.pumpAndSettle();

    expect(adapter.downloads, 1);
    expect(find.text(l10n.updateNow), findsOneWidget);
    // 标签自带的 v 不与文案里的 v 重复
    expect(find.text(l10n.newVersionFound('9.0.0')), findsOneWidget);
  }, skip: !(Platform.isLinux || Platform.isWindows));
}
