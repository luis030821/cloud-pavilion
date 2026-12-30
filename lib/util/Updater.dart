import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// 桌面端自更新（Linux / Windows）：下载 release 压缩包、校验、应用退出后覆盖安装目录。
/// macOS 版在沙盒内，无法替换自身，仍走浏览器下载。
class Updater {
  Updater._();

  static const autoKey = 'auto_update';

  static Directory get installDir => File(Platform.resolvedExecutable).parent;

  /// 安装目录不可写（如 /opt、Program Files）时交给用户手动更新
  static bool get supported {
    if (kIsWeb || !(Platform.isLinux || Platform.isWindows)) return false;
    try {
      installDir.createTempSync('.update-probe').deleteSync();
      return true;
    } on FileSystemException {
      return false;
    }
  }

  /// 当前平台的更新包；没有 GitHub 提供的 sha256 时不自动安装
  static ({String url, String sha256})? asset(Map data, {required bool windows}) {
    final suffix = windows ? '-windows-x64.zip' : '-linux-x64.tar.gz';
    final assets = data['assets'];
    if (assets is! List) return null;
    for (final a in assets) {
      if (a is! Map || !'${a['name']}'.endsWith(suffix)) continue;
      final url = '${a['browser_download_url']}';
      final digest = '${a['digest']}';
      if (url.startsWith('https://') && digest.startsWith('sha256:')) {
        return (url: url, sha256: digest.substring(7));
      }
    }
    return null;
  }

  /// 下载、校验并解压到临时目录
  static Future<Directory> download(
      Dio dio, ({String url, String sha256}) asset,
      {ProgressCallback? onProgress}) async {
    final tmp = await Directory.systemTemp.createTemp('cloudpavilion-update');
    final archive = File('${tmp.path}/package');
    await dio.download(asset.url, archive.path, onReceiveProgress: onProgress);
    final hash = await sha256.bind(archive.openRead()).first;
    if (hash.toString() != asset.sha256) {
      throw const FileSystemException('Update checksum mismatch');
    }
    final stage = await Directory('${tmp.path}/app').create();
    // Windows 10+ 自带的 tar 可解 zip；不用 PATH 里可能存在的 GNU tar
    final tar = Platform.isWindows
        ? '${Platform.environment['SystemRoot']}\\System32\\tar.exe'
        : 'tar';
    final result =
        await Process.run(tar, ['-xf', archive.path, '-C', stage.path]);
    final exe = Platform.resolvedExecutable.split(Platform.pathSeparator).last;
    if (result.exitCode != 0 || !File('${stage.path}/$exe').existsSync()) {
      throw const FileSystemException('Update package is not valid');
    }
    return stage;
  }

  /// 启动独立脚本：等本进程退出后把 [stage] 覆盖到安装目录，[relaunch] 时再启动应用。
  /// 只覆盖、不删除目录，用户放在其中的其他文件保持原样。
  static Future<void> installAfterExit(Directory stage,
      {required bool relaunch,
      Directory? target,
      String? executable,
      int? processId}) async {
    final env = {
      'CP_PID': '${processId ?? pid}',
      'CP_SRC': stage.path,
      'CP_DST': (target ?? installDir).path,
      'CP_EXE': relaunch ? executable ?? Platform.resolvedExecutable : '',
    };
    await Process.start(
        Platform.isWindows ? 'powershell' : 'sh',
        Platform.isWindows
            ? [
                '-NoProfile',
                '-WindowStyle',
                'Hidden',
                '-Command',
                r'Wait-Process -Id $env:CP_PID -ErrorAction SilentlyContinue; '
                    r'Get-ChildItem -LiteralPath $env:CP_SRC | Copy-Item -Destination $env:CP_DST -Recurse -Force; '
                    r'if ($env:CP_EXE) { Start-Process $env:CP_EXE }',
              ]
            : [
                '-c',
                r'while kill -0 "$CP_PID" 2>/dev/null; do sleep 1; done; '
                    r'cp -a --remove-destination "$CP_SRC"/. "$CP_DST"/ && '
                    r'if [ -n "$CP_EXE" ]; then exec "$CP_EXE"; fi',
              ],
        environment: env,
        mode: ProcessStartMode.detached);
  }
}
