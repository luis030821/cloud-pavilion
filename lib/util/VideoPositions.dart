import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// 视频播放进度：按站点 + 账号隔离，仅保留最近看过的 [limit] 个
class VideoPositions {
  VideoPositions._();

  static const _key = 'videoPositions';
  static const limit = 200;

  /// 刚开始看的不记；看到 95% 视为看完，下次从头播放
  static const _min = Duration(seconds: 10);

  static String _id(SharedPreferences sp, String path) =>
      '${sp.getString('CurrentBaseUrl')}|'
      '${sp.getString('currentUserName')}|$path';

  static Map<String, dynamic> _all(SharedPreferences sp) {
    try {
      return jsonDecode(sp.getString(_key) ?? '{}') as Map<String, dynamic>;
    } catch (_) {
      return {}; // 已损坏：从头记录
    }
  }

  /// 上次的播放位置；没有记录时为零
  static Future<Duration> read(String path) async {
    final sp = await SharedPreferences.getInstance();
    final ms = _all(sp)[_id(sp, path)];
    return Duration(milliseconds: ms is int ? ms : 0);
  }

  static Future<void> save(
      String path, Duration position, Duration duration) async {
    final sp = await SharedPreferences.getInstance();
    // 读取与写入之间不能有 await，避免并发保存互相覆盖
    final id = _id(sp, path);
    final all = _all(sp)..remove(id);
    if (position >= _min && position < duration * 0.95) {
      all[id] = position.inMilliseconds;
    }
    while (all.length > limit) {
      all.remove(all.keys.first);
    }
    await sp.setString(_key, jsonEncode(all));
  }
}
