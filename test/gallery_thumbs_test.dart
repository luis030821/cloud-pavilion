import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photo_manager/photo_manager.dart';

import 'package:cloudpavilion/page/index/gallery_thumbs.dart';

void main() {
  testWidgets('缩略图请求：限量、后来者优先、滑过的不再请求、结果缓存', (t) async {
    const channel = MethodChannel('com.fluttercandies/photo_manager');
    final sent = <String>[];
    final replies = <String, Completer<Uint8List>>{};
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) {
      final id = (call.arguments as Map)['id'] as String;
      sent.add(id);
      return (replies[id] = Completer<Uint8List>()).future;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));
    AssetEntity asset(int i) =>
        AssetEntity(id: '$i', typeInt: 1, width: 10, height: 10);

    final results = [for (var i = 0; i < 20; i++) requestThumb(asset(i), 300)];
    await t.pump();
    expect(sent, ['0', '1', '2', '3', '4', '5']);
    // 6..15 已滑出屏幕
    for (var i = 6; i < 16; i++) {
      releaseThumb(thumbKey(asset(i), 300));
    }
    expect(await results[6], isNull);

    replies['0']!.complete(Uint8List.fromList([1]));
    await t.pump();
    expect(sent.last, '19'); // 最后请求的最先发出
    expect(cachedThumb(thumbKey(asset(0), 300)), [1]);

    for (var done = 0; done < replies.length; done++) {
      final reply = replies.values.elementAt(done);
      if (!reply.isCompleted) reply.complete(Uint8List(1));
      await t.pump();
    }
    expect(sent, hasLength(10)); // 丢弃的 10 个从未发出
  });
}
