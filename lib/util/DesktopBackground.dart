import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:flutter/services.dart';
import 'SpUtils.dart';

/// 桌面后台运行选项（仅 Linux）
class DesktopBackground {
  DesktopBackground._();

  static const _channel = MethodChannel('cloudreve/window');
  static const _hiddenArg = '--background';
  static const _kKeepRunning = 'keepRunningOnClose';

  static bool get supported => !kIsWeb && Platform.isLinux;

  /// 自启动文件：其存在与内容即为设置本身，在桌面环境中删除它同样有效
  @visibleForTesting
  static File autostartFile = () {
    final config = Platform.environment['XDG_CONFIG_HOME'] ?? '';
    final dir = config.isEmpty
        ? '${Platform.environment['HOME']}/.config'
        : config;
    return File('$dir/autostart/com.cloudpavilion.app.desktop');
  }();

  /// 登录系统后自动启动
  static bool get autostart => autostartFile.existsSync();

  /// 自动启动时不显示窗口
  static bool get startHidden =>
      autostart && autostartFile.readAsStringSync().contains(_hiddenArg);

  static void setAutostart(bool value, {bool hidden = false}) {
    if (!value) {
      if (autostart) autostartFile.deleteSync();
      return;
    }
    autostartFile.parent.createSync(recursive: true);
    autostartFile.writeAsStringSync('[Desktop Entry]\n'
        'Type=Application\n'
        'Name=CloudPavilion\n'
        'Icon=com.cloudpavilion.app\n'
        'Exec="${Platform.resolvedExecutable}"${hidden ? ' $_hiddenArg' : ''}\n');
  }

  /// 关闭窗口时只隐藏，应用继续运行
  static Future<bool> keepRunning() async =>
      supported && await SpUtils.getBool(_kKeepRunning);

  static Future<void> setKeepRunning(bool value) =>
      SpUtils.setBool(_kKeepRunning, value);

  static Future<void> showWindow() => _channel.invokeMethod('show');

  static Future<void> hideWindow() => _channel.invokeMethod('hide');
}
