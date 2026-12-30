import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 缩略图单独缓存：默认实例只保留 200 个对象，大图库会把自己挤出缓存
final CacheManager thumbCache = CacheManager(
    Config(AppCache.thumbCacheKey, maxNrOfCacheObjects: 2000));

/// 本地缓存清理（图片 / 音频 / 临时下载文件等可再生缓存）
///
/// 只操作 cache 目录与下载临时目录，不触碰用户资产
/// （系统 Download / cloudreve 目录下的已下载文件、任务记录等）。
class AppCache {
  AppCache._();

  /// 自动淘汰阈值：缓存超过 300MB 时清理最旧文件。
  /// 音频已改为纯流式（不整曲落盘），剩余大头是缩略图/封面等图片缓存，
  /// 300MB 足够日常使用且不会让本地占用失控。
  static const int evictLimitBytes = 300 * 1024 * 1024;

  static const String thumbCacheKey = 'thumbnails';

  /// 正在被写入的文件路径（进行中的下载）。
  ///
  /// `.tmp` 目录同时存放「下载中转文件」，与图片缓存共用清理入口。
  /// 若清理时把这些文件一并删除，正在写入的下载会失败（文件句柄背后
  /// 的路径已消失）。下载开始时登记、结束时注销，清理时跳过。
  static final Set<String> _activeFiles = {};

  /// 登记 / 注销进行中的文件（由 DownloadManager 调用）
  static void markActive(String path) => _activeFiles.add(path);
  static void unmarkActive(String path) => _activeFiles.remove(path);

  /// 该文件是否正在被写入（不区分路径分隔符，避免 Windows/Android 差异）
  static bool _isActive(File f) =>
      _activeFiles.any((p) => _samePath(p, f.path));

  /// 测试入口：判断给定路径是否处于活跃状态
  @visibleForTesting
  static bool isActiveForTest(String path) =>
      _activeFiles.any((p) => _samePath(p, path));

  static bool _samePath(String a, String b) =>
      a.replaceAll('\\', '/') == b.replaceAll('\\', '/');

  static bool get _isDesktop =>
      Platform.isLinux || Platform.isWindows || Platform.isMacOS;

  /// 下载中转目录（未完成的下载存放于此，可断点续传）
  static Future<Directory> downloadTempDir() async {
    final sep = Platform.pathSeparator;
    // 桌面端与 iOS 不在用户可见的「文档」里留下中转文件夹
    if (_isDesktop || Platform.isIOS) {
      final support = await getApplicationSupportDirectory();
      return Directory('${support.path}${sep}downloads');
    }
    final docs = await getApplicationDocumentsDirectory();
    return Directory('${docs.path}${sep}CloudReve$sep.tmp');
  }

  /// 需要清理的目录：应用缓存目录 + 下载中转目录
  @visibleForTesting
  static Future<List<Directory>> cacheDirs() async {
    if (kIsWeb) return []; // 浏览器没有可管理的缓存目录
    final tmp = await getTemporaryDirectory();
    return [
      // 桌面端的临时目录由整个系统共用（/tmp、%TEMP%），
      // 只能清理其中属于本应用的图片缓存，绝不能清理整个目录
      if (_isDesktop)
        for (final key in [DefaultCacheManager.key, thumbCacheKey])
          Directory('${tmp.path}${Platform.pathSeparator}$key')
      else
        tmp,
      await downloadTempDir(),
    ];
  }

  /// 未完成任务仍要用的文件（待上传的源文件、下载断点）。
  /// 直接读持久化记录：覆盖所有账号，且启动时的清理早于任务恢复
  static Future<Set<String>> _pendingPaths() async {
    final paths = <String>{};
    final prefs = await SharedPreferences.getInstance();
    for (final key in prefs.getKeys()) {
      final field = key.startsWith('uploadTasks')
          ? 'sourcePath'
          : key.startsWith('downloadTasks')
              ? 'savePath'
              : null;
      if (field == null) continue;
      try {
        for (final task in jsonDecode(prefs.getString(key)!) as List) {
          if (task['status'] != 'finished') {
            paths.add((task[field] as String).replaceAll('\\', '/'));
          }
        }
      } catch (_) {} // 记录损坏时任务本身也无法恢复
    }
    return paths;
  }

  /// 递归列出目录下可清理的文件（跳过 .preload、正在写入和未完成任务的文件）
  static Stream<File> _walkFiles(Directory dir) async* {
    if (!await dir.exists()) return;
    final pending = await _pendingPaths();
    await for (final e in dir.list(recursive: true, followLinks: false)) {
      if (e is File &&
          !e.path.endsWith('.preload') &&
          !_isActive(e) &&
          !pending.contains(e.path.replaceAll('\\', '/'))) {
        yield e;
      }
    }
  }

  /// 统计所有缓存文件的总字节数
  static Future<int> totalCacheSize() async {
    var total = 0;
    for (final dir in await cacheDirs()) {
      await for (final f in _walkFiles(dir)) {
        try {
          total += f.lengthSync();
        } catch (_) {}
      }
    }
    return total;
  }

  /// 一键清空所有缓存，返回清理的字节数
  static Future<int> clearAllCache() async {
    var freed = 0;
    for (final dir in await cacheDirs()) {
      await for (final f in _walkFiles(dir)) {
        try {
          freed += f.lengthSync();
          await f.delete();
        } catch (_) {}
      }
    }
    // 清掉 flutter_cache_manager 的索引（图片/封面缓存元数据）
    try {
      await DefaultCacheManager().emptyCache();
      await thumbCache.emptyCache();
    } catch (_) {}
    return freed;
  }

  /// 缓存超阈值时按最后修改时间淘汰最旧文件，直到低于阈值（应用启动时调用）
  static Future<void> evictIfOverflow(
      {int limitBytes = evictLimitBytes}) async {
    final files = <File>[];
    for (final dir in await cacheDirs()) {
      await for (final f in _walkFiles(dir)) {
        files.add(f);
      }
    }
    var total = 0;
    for (final f in files) {
      try {
        total += f.lengthSync();
      } catch (_) {}
    }
    if (total <= limitBytes) return;
    // 最旧优先删除
    files.sort((a, b) => a.statSync().modified.compareTo(b.statSync().modified));
    var freed = 0;
    for (final f in files) {
      try {
        freed += f.lengthSync();
        await f.delete();
      } catch (_) {}
      if (total - freed <= limitBytes) break;
    }
  }
}
