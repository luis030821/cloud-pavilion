import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'DownloadManager.dart';
import 'SpUtils.dart';
import 'UploadManager.dart';

/// 「仅 WiFi 传输」（Android）：移动网络下任务暂停等待，连上 WiFi 后自动继续。
///
/// shortcut: 只在应用进程存活时自动继续；需要后台被杀后仍继续时改用 WorkManager
class WifiOnly {
  WifiOnly._();
  static const key = 'wifiOnly';

  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<bool> blocked() async {
    if (!supported || !await SpUtils.getBool(key)) return false;
    try {
      final types = await Connectivity().checkConnectivity();
      return !types.contains(ConnectivityResult.wifi) &&
          !types.contains(ConnectivityResult.ethernet);
    } catch (_) {
      return false; // 无法判断网络类型时不拦截
    }
  }

  /// 网络或开关变化后：暂停或继续任务
  static Future<void> apply() async {
    final block = await blocked();
    DownloadManager.instance.applyNetwork(block);
    UploadManager.instance.applyNetwork(block);
  }

  static void watch() {
    if (supported) Connectivity().onConnectivityChanged.listen((_) => apply());
  }
}
