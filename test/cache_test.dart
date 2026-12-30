import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cloudpavilion/util/AppCache.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('清理缓存保留任一账号未完成任务的文件', () async {
    final tmp = await Directory.systemTemp.createTemp('cache_test');
    addTearDown(() => tmp.delete(recursive: true));
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (_) async => tmp.path);
    final dir = await AppCache.downloadTempDir();
    await dir.create(recursive: true);
    File file(String name) => File('${dir.path}/$name')..writeAsStringSync('x');
    final paused = file('paused');
    final failed = file('failed');
    final partial = file('partial');
    final done = file('done');
    final orphan = file('orphan');
    SharedPreferences.setMockInitialValues({
      'uploadTasks_a': jsonEncode([
        {'sourcePath': paused.path, 'status': 'paused'},
        {'sourcePath': done.path, 'status': 'finished'},
      ]),
      'uploadTasks_b': jsonEncode([
        {'sourcePath': failed.path, 'status': 'failed'},
      ]),
      'downloadTasks_a': jsonEncode([
        {'savePath': partial.path, 'status': 'paused'},
      ]),
    });

    await AppCache.evictIfOverflow(limitBytes: 0);

    expect([paused, failed, partial].map((f) => f.existsSync()),
        everyElement(isTrue));
    expect([done, orphan].map((f) => f.existsSync()), everyElement(isFalse));
  }, skip: !Platform.isLinux);

  test('超限淘汰只删最旧文件，较新的缓存图片保留', () async {
    final tmp = await Directory.systemTemp.createTemp('evict_test');
    addTearDown(() => tmp.delete(recursive: true));
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (_) async => tmp.path);
    SharedPreferences.setMockInitialValues({});
    final bytes = Uint8List(10);
    final old = await DefaultCacheManager().putFile('http://s/old', bytes);
    final recent = await DefaultCacheManager().putFile('http://s/new', bytes);
    await old.setLastModified(DateTime(2000));

    await AppCache.evictIfOverflow(limitBytes: 10);

    expect(old.existsSync(), isFalse);
    expect(recent.existsSync(), isTrue);
  }, skip: !Platform.isLinux);
}
