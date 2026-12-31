import 'dart:convert';
import 'dart:io';

import 'package:cloudpavilion/api/FileApi.dart';
import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/page/preview/PreviewPage.dart';
import 'package:cloudpavilion/util/VideoPositions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import 'responsive_test.dart' show settle;

class FakeVideo extends VideoPlayerPlatform {
  Duration position = Duration.zero;
  double speed = 1;
  final seeks = <Duration>[];

  @override
  Future<void> init() async {}
  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async => 1;
  @override
  Future<int?> create(DataSource dataSource) async => 1;
  @override
  Stream<VideoEvent> videoEventsFor(int playerId) => Stream.value(VideoEvent(
      eventType: VideoEventType.initialized,
      duration: const Duration(minutes: 10),
      size: const Size(16, 9)));
  @override
  Future<void> dispose(int playerId) async {}
  @override
  Future<void> setLooping(int playerId, bool looping) async {}
  @override
  Future<void> play(int playerId) async {}
  @override
  Future<void> pause(int playerId) async {}
  @override
  Future<void> setVolume(int playerId, double volume) async {}
  @override
  Future<void> seekTo(int playerId, Duration p) async {
    seeks.add(p);
    position = p;
  }

  @override
  Future<void> setPlaybackSpeed(int playerId, double s) async => speed = s;
  @override
  Future<Duration> getPosition(int playerId) async => position;
  @override
  Widget buildView(int playerId) => const SizedBox();
  @override
  Widget buildViewWithOptions(VideoViewOptions options) => const SizedBox();
  @override
  Future<void> setMixWithOthers(bool mix) async {}
  @override
  Future<void> setAllowBackgroundPlayback(bool allow) async {}
  @override
  Future<void> setPreventsDisplaySleepDuringVideoPlayback(
      int playerId, bool prevents) async {}
}

void main() {
  test('进度：开头与结尾不记，按账号隔离，超出上限淘汰最旧的', () async {
    SharedPreferences.setMockInitialValues({'currentUserName': 'ana'});
    const total = Duration(minutes: 10);
    Future<int> after(Duration at) async {
      await VideoPositions.save('v', at, total);
      return (await VideoPositions.read('v')).inSeconds;
    }

    expect(await after(const Duration(minutes: 3)), 180);
    expect(await after(const Duration(seconds: 5)), 0);
    expect(await after(const Duration(minutes: 3)), 180);
    expect(await after(const Duration(seconds: 590)), 0);

    await after(const Duration(minutes: 3));
    final sp = await SharedPreferences.getInstance();
    await sp.setString('currentUserName', 'bob');
    expect(await VideoPositions.read('v'), Duration.zero);
    await sp.setString('currentUserName', 'ana');
    for (var i = 0; i < VideoPositions.limit; i++) {
      await VideoPositions.save('n$i', const Duration(minutes: 1), total);
    }
    expect(await VideoPositions.read('v'), Duration.zero);
    expect(await VideoPositions.read('n0'), const Duration(minutes: 1));
  });

  testWidgets('视频从上次位置继续，退出时保存，可调速', (t) async {
    final video = VideoPlayerPlatform.instance = FakeVideo();
    FileApi.clearUrlCacheForTest();
    HttpOverrides.global = null;
    FlutterSecureStorage.setMockInitialValues({});
    late HttpServer server;
    await t.runAsync(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) async {
        req.response.headers.contentType = ContentType.json;
        req.response.write(jsonEncode({
          'code': 0,
          'data': {
            'urls': [
              {'url': 'http://127.0.0.1:1/v.mp4'}
            ]
          }
        }));
        await req.response.close();
      });
    });
    SharedPreferences.setMockInitialValues(
        {'CurrentBaseUrl': 'http://127.0.0.1:${server.port}'});
    const uri = 'cloudreve://my/v.mp4';
    await VideoPositions.save(
        uri, const Duration(minutes: 3), const Duration(minutes: 10));

    await t.pumpWidget(const MaterialApp(
        home: PreviewPage(fileUri: uri, fileName: 'v.mp4')));
    await settle(t);
    expect(video.seeks, [const Duration(minutes: 3)]);

    await t.tap(find.byTooltip(l10n.playbackSpeed));
    await settle(t);
    await t.tap(find.text('1.5×'));
    await settle(t);
    expect(video.speed, 1.5);

    video.position = const Duration(minutes: 4);
    await settle(t);
    await t.pumpWidget(const SizedBox());
    await settle(t, 3);
    expect(await VideoPositions.read(uri), const Duration(minutes: 4));
    await t.runAsync(() => server.close(force: true));
    await t.pump(const Duration(minutes: 1));
  });
}
