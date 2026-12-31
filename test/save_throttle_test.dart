import 'dart:convert';

import 'package:cloudpavilion/config/AppWidgets.dart';
import 'package:cloudpavilion/util/SaveThrottle.dart';
import 'package:cloudpavilion/util/UploadManager.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // 须排在 testWidgets 之前：flushAll 不能跨模拟时钟等待别的用例留下的写入链
  test('切换账号后，延后的写入不会把旧任务记到新账号', () async {
    Map<String, Object> task(String name) =>
        {'name': name, 'uri': 'u', 'sourcePath': '', 'size': 1};
    SharedPreferences.setMockInitialValues({
      'CurrentBaseUrl': 'https://s',
      'currentUserName': 'a',
      'uploadTasks_https://s|a': jsonEncode([task('old')]),
      'uploadTasks_https://s|b': jsonEncode([task('new')]),
    });
    final manager = UploadManager.instance;
    await manager.restore();
    final sp = await SharedPreferences.getInstance();
    await sp.setString('currentUserName', 'b');
    await manager.clearFinished(); // 账号已变、任务未换时触发写入
    await manager.switchAccount();
    await SaveThrottle.flushAll();
    expect(sp.getString('uploadTasks_https://s|a'), '[]');
    expect(manager.tasks.single.name, 'new');
    expect(sp.getString('uploadTasks_https://s|b'), contains('new'));
  });

  testWidgets('首次立即写入，期间的变更合并为一次', (tester) async {
    var writes = 0;
    final saver = SaveThrottle(() async => writes++);
    saver.save();
    await tester.pump();
    expect(writes, 1);
    for (var i = 0; i < 100; i++) {
      saver.save();
    }
    await tester.pump(const Duration(milliseconds: 500));
    expect(writes, 1);
    await tester.pump(const Duration(milliseconds: 600));
    expect(writes, 2);
    await tester.pump(const Duration(seconds: 2));
    expect(writes, 2);
  });

  testWidgets('flush 立即写出未落盘的变更', (tester) async {
    var writes = 0;
    final saver = SaveThrottle(() async => writes++);
    saver.save();
    saver.save();
    await saver.flush();
    expect(writes, 2);
    await tester.pump(const Duration(seconds: 2));
    expect(writes, 2);
  });

  testWidgets('滚离顶部后新构建的项不再淡入', (tester) async {
    final controller = ScrollController();
    await tester.pumpWidget(MaterialApp(
      home: ListView.builder(
        controller: controller,
        itemCount: 100,
        itemExtent: 100,
        itemBuilder: (_, i) => ItemEnter(child: Text('$i')),
      ),
    ));
    double opacity(String text) => tester
        .widget<Opacity>(
            find.ancestor(of: find.text(text), matching: find.byType(Opacity)))
        .opacity;
    expect(opacity('0'), 0);
    await tester.pumpAndSettle();
    controller.jumpTo(5000);
    await tester.pump();
    expect(opacity('50'), 1);
  });
}
