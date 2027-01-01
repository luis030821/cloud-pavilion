import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:cloudpavilion/api/FileApi.dart';
import 'package:cloudpavilion/exception/BusinessException.dart';
import 'package:cloudpavilion/config/Responsive.dart';
import 'package:cloudpavilion/model/DownloadTaskModel.dart';
import 'package:cloudpavilion/model/FileItemModel.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'ErrorText.dart';
import 'ExternalOpener.dart';
import 'AppCache.dart';
import 'SaveThrottle.dart';
import 'SpUtils.dart';
import 'WifiOnly.dart';
import 'DownloadForegroundService.dart';
import 'package:cloudpavilion/l10n/l10n.dart';

/// 本地下载任务管理器（全局单例）
/// 任务增删 / 状态变化时通知监听者；进度高频回调时进行节流通知
class DownloadManager extends ChangeNotifier {
  DownloadManager._();
  static final DownloadManager instance = DownloadManager._();

  /// 任务记录本地持久化 key 前缀（按账号隔离，站点+用户名 维度）
  static const _kTasksKey = 'downloadTasks';

  /// 当前账号的任务持久化 key
  Future<String> _tasksKey() async {
    final siteUrl = await SpUtils.getString('CurrentBaseUrl');
    final userName = await SpUtils.getString('currentUserName');
    return siteUrl.isEmpty || userName.isEmpty
        ? _kTasksKey
        : '${_kTasksKey}_$siteUrl|$userName';
  }

  static bool get _isIOS => defaultTargetPlatform == TargetPlatform.iOS;

  /// 打包下载任务的 [DownloadTaskModel.sourceUri] 前缀（后接文件夹 URI）
  static const _archivePrefix = 'archive:';

  static bool isArchive(DownloadTaskModel task) =>
      task.sourceUri.startsWith(_archivePrefix);

  final List<DownloadTaskModel> tasks = [];
  final Dio _dio = Dio();
  final Map<DownloadTaskModel, CancelToken> _tokens = {};

  /// 同时下载的任务数上限；其余排队，状态同为「下载中」
  static const maxConcurrent = 5;
  int _running = 0;
  final List<Completer<void>> _waiting = [];

  /// 每个任务最近一次执行：同一任务的执行依次进行，避免两次同时写一个文件
  final Map<DownloadTaskModel, Future<void>> _runs = {};

  /// 原生保存到系统 Download 目录的通道
  static const MethodChannel _downloadsChannel =
      MethodChannel('cloudreve/downloads');

  /// 进度节流：上次通知时间
  DateTime _lastNotify = DateTime.fromMillisecondsSinceEpoch(0);

  /// 每个任务的下载速度计算状态
  final Map<DownloadTaskModel, _DownloadSpeedState> _speed = {};

  /// 下载前台服务是否已启动
  bool _fgActive = false;

  /// 前台通知更新节流：上次更新时间
  DateTime _lastFgUpdate = DateTime.fromMillisecondsSinceEpoch(0);

  /// 仅重绘监听界面（下拉刷新）
  void refresh() => notifyListeners();

  /// 状态变化：立即通知并持久化
  void _notifyImmediate() {
    _lastNotify = DateTime.now();
    notifyListeners();
    _persist();
    _syncForeground(force: true);
  }

  /// 进度高频回调：最多每 250ms 通知一次，不触发持久化
  void _notifyThrottled() {
    final now = DateTime.now();
    if (now.difference(_lastNotify).inMilliseconds >= 250) {
      _lastNotify = now;
      notifyListeners();
    }
    _syncForeground();
  }

  /// 同步下载前台服务：有任务下载中时启动 / 更新常驻通知，全部结束后自动停止。
  void _syncForeground({bool force = false}) {
    // 进度更新最多每秒处理一次；状态变化用 [force]，保证服务能及时停止
    final now = DateTime.now();
    if (!force && now.difference(_lastFgUpdate).inMilliseconds < 1000) {
      return;
    }
    final active = tasks
        .where((t) => t.status == DownloadStatus.downloading)
        .toList();
    if (active.isEmpty) {
      if (_fgActive) {
        _fgActive = false;
        DownloadForegroundService.stop();
      }
      return;
    }
    _lastFgUpdate = now;
    final count = active.length;
    final file = active.first.name;
    // 总大小未知（流式打包）的任务不参与百分比；全都未知时传空文件名，
    // 通知只显示任务数而不显示 0%
    final known = active.where((t) => t.totalSize >= 0).toList();
    final avg = known.isEmpty
        ? 0.0
        : known.fold<double>(0, (a, t) => a + t.progress) / known.length;
    final percent = (avg * 100).round().clamp(0, 100);
    final label = known.isEmpty ? '' : file;
    if (_fgActive) {
      DownloadForegroundService.update(count, label, percent);
    } else {
      _fgActive = true;
      DownloadForegroundService.onAction(
        pause: () => _active.forEach(cancel),
        cancel: () => _active.forEach(remove),
      );
      DownloadForegroundService.start(count, label);
    }
  }

  /// 更新任务已下载字节数与实时速度（指数滑动平均，平滑抖动）
  void _updateProgress(DownloadTaskModel task, int received) {
    task.downloaded = received;
    final s = _speed[task] ??= _DownloadSpeedState();
    final now = DateTime.now();
    final dt = now.difference(s.lastTime).inMilliseconds;
    if (dt >= 400) {
      final delta = (received - s.lastBytes) / (dt / 1000);
      s.speed = s.speed > 0 ? s.speed * 0.7 + delta * 0.3 : delta;
      s.lastBytes = received.toDouble();
      s.lastTime = now;
      task.speed = s.speed;
    }
  }

  List<DownloadTaskModel> get _active =>
      tasks.where((t) => t.status == DownloadStatus.downloading).toList();

  /// 因「仅 WiFi」而暂停、等网络恢复后自动继续的任务
  final Set<DownloadTaskModel> _waitingWifi = {};
  bool isWaitingWifi(DownloadTaskModel task) => _waitingWifi.contains(task);

  void applyNetwork(bool blocked) {
    if (blocked) {
      _active.forEach(_waitForWifi);
    } else {
      for (final task in _waitingWifi.toList()) {
        _waitingWifi.remove(task);
        if (tasks.contains(task) && task.status == DownloadStatus.paused) retry(task);
      }
    }
  }

  void _waitForWifi(DownloadTaskModel task) {
    cancel(task);
    _waitingWifi.add(task);
    notifyListeners();
  }

  /// 恢复历史任务记录（应用启动 / 切换账号时调用）
  Future<void> restore() async {
    final key = _key = await _tasksKey();
    final raw = await SpUtils.getString(key);
    if (raw.isEmpty) return;
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      for (final e in list) {
        final t = DownloadTaskModel.fromJson(e as Map<String, dynamic>);
        if (t.status == DownloadStatus.downloading) {
          // 重启后下载已中断：部分文件若仍在，保留断点供手动「继续」
          t.status = DownloadStatus.failed;
          final partial = File(t.savePath);
          final exists = t.savePath.isNotEmpty && partial.existsSync();
          if (exists && partial.lengthSync() > 0) {
            t.downloaded = partial.lengthSync();
            if (t.totalSize > 0) {
              t.progress = t.downloaded / t.totalSize;
            }
            final mb = (t.downloaded / 1024 / 1024).toStringAsFixed(1);
            t.error = isArchive(t)
                ? l10n.downloadInterrupted
                : l10n.downloadInterruptedProgress(mb);
          } else {
            t.error = l10n.downloadInterrupted;
          }
        }
        tasks.add(t);
      }
      notifyListeners();
    } catch (_) {
      // 本地数据损坏时忽略，保留空列表
    }
    // 清理无主临时文件：仅删除没有对应任务的残留，
    // 有任务在跟踪的文件必须保留，否则断点续传失效。
    await _clearTempLeftovers();
  }

  /// 清理下载中转目录中的**无主**残留文件。
  ///
  /// 有任务在跟踪的部分文件必须保留，否则断点续传失效：
  /// 只删除那些路径没有出现在任何任务 savePath 中的文件。
  Future<void> _clearTempLeftovers() async {
    try {
      final folder = await AppCache.downloadTempDir();
      if (!await folder.exists()) return;
      // 所有任务仍在使用的路径（含已完成，避免误删尚未转存的文件）
      final inUse = tasks.map((t) => _norm(t.savePath)).toSet();
      await for (final e in folder.list()) {
        if (e is! File) continue;
        if (inUse.contains(_norm(e.path))) continue;
        try {
          await e.delete();
        } catch (_) {}
      }
    } catch (_) {}
  }

  /// 路径归一（Windows 反斜杠与 Android 正斜杠统一比较）
  String _norm(String p) => p.replaceAll('\\', '/');

  /// 当前任务列表所属账号的 key：账号上下文先于 [switchAccount] 改变，
  /// 延后的写入不能按新账号取 key
  String? _key;
  bool _switching = false;

  late final SaveThrottle _saver = SaveThrottle(() async {
    if (_switching) return;
    final key = _key ?? await _tasksKey();
    await SpUtils.setString(
        key, jsonEncode(tasks.map((t) => t.toJson()).toList()));
  });

  /// 持久化全部任务记录（整表序列化，限频合并）
  Future<void> _persist() => _saver.save();

  /// 切换账号：停止旧账号进行中的任务并加载新账号的任务记录。
  /// 必须在当前账号上下文（CurrentBaseUrl / currentUserName）已更新后调用；
  /// 停止任务时不触发持久化，避免旧账号任务写入新账号的 key
  Future<void> switchAccount() async {
    await _saver.flush();
    _switching = true;
    for (final t in List.of(tasks)) {
      if (t.status == DownloadStatus.downloading) {
        t.status = DownloadStatus.paused;
        _tokens.remove(t)?.cancel();
      }
    }
    tasks.clear();
    _waitingWifi.clear();
    _speed.clear();
    notifyListeners();
    _syncForeground(force: true);
    await restore();
    _switching = false;
  }

  /// 清空已完成 / 已取消 / 失败的历史记录（保留进行中的任务）
  Future<void> clearFinished() async {
    tasks.removeWhere((t) =>
        t.status != DownloadStatus.downloading && !_waitingWifi.contains(t));
    _speed.removeWhere((t, _) => t.status != DownloadStatus.downloading);
    _notifyImmediate();
  }

  /// 应用专属下载目录：/storage/emulated/0/cloudreve（自动创建，Android 11+ 需授权）
  Future<String> _appDir() async {
    final res = await _downloadsChannel
        .invokeMethod<Map<dynamic, dynamic>>('ensureAppDownloadDir');
    if (res != null && res['ok'] == true) {
      return res['path'] as String;
    }
    if (res != null && res['needPermission'] == true) {
      throw _StoragePermissionException(
          l10n.allFilesPermissionNeeded);
    }
    throw Exception(l10n.cannotCreateAppFolder);
  }

  /// 临时文件与云端文件名无关：同名任务同时下载也不会写进同一个文件
  Future<String> _tempPath() async {
    final folder = await AppCache.downloadTempDir();
    if (!await folder.exists()) {
      await folder.create(recursive: true);
    }
    return '${folder.path}${Platform.pathSeparator}'
        '${DateTime.now().microsecondsSinceEpoch}-${_tempSeq++}.part';
  }

  int _tempSeq = 0;

  /// 开始下载（url 为签名临时直链，无需认证头）
  ///
  /// [sourceUri] 为该文件在云端的 URI（cloudreve://...），仅用于展示缩略图；
  /// 缺失时列表回退为类型图标。
  Future<void> startDownload(String name, String url,
      {String sourceUri = '', String entity = ''}) async {
    // 浏览器自带下载管理：直接打开签名直链，不记录任务
    if (kIsWeb) {
      await launchUrl(Uri.parse(url));
      return;
    }
    // 桌面端与 iOS 没有「应用专属目录」，始终走默认下载位置
    final systemDownloads = isDesktopOS ||
        _isIOS ||
        await SpUtils.getString('downloadDirMode', 'system') == 'system';
    final task = DownloadTaskModel(
      name: name,
      savePath: '',
      sourceUrl: url,
      sourceUri: sourceUri,
      entity: entity,
      systemDownloads: systemDownloads,
    );
    tasks.add(task);
    _notifyImmediate();
    await _enqueue(task, freshLink: true);
  }

  /// 流式打包下载文件夹。服务端因权限拒绝时返回 false（调用方改用打包任务），
  /// 其它错误抛出
  Future<bool> startArchiveDownload(String name, String folderUri) async {
    final String url;
    try {
      url = await FileApi.getArchiveUrl([folderUri]);
    } on BusinessException catch (e) {
      if (e.code == 40007 || e.code == 403) return false;
      rethrow;
    }
    unawaited(
        startDownload(name, url, sourceUri: '$_archivePrefix$folderUri'));
    return true;
  }

  /// 等待该任务上一次执行结束与空闲名额后开始下载
  Future<void> _enqueue(DownloadTaskModel task, {bool freshLink = false}) async {
    final previous = _runs[task];
    final done = Completer<void>();
    _runs[task] = done.future;
    if (previous != null) await previous;
    if (_running < maxConcurrent) {
      _running++;
    } else {
      // 排队期间直链可能过期
      freshLink = false;
      final slot = Completer<void>();
      _waiting.add(slot);
      await slot.future;
    }
    try {
      await _start(task, freshLink: freshLink);
    } finally {
      // 名额直接转交给下一个任务
      if (_waiting.isNotEmpty) {
        _waiting.removeAt(0).complete();
      } else {
        _running--;
      }
      if (_runs[task] == done.future) _runs.remove(task);
      done.complete();
    }
  }

  /// iOS 无法直接打开本地路径；Web 端没有任务记录
  bool get canOpen => !kIsWeb && !_isIOS;

  /// 用系统应用打开已完成的下载
  Future<void> open(DownloadTaskModel task) async {
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        await _downloadsChannel.invokeMethod('openFile', {
          'path': task.contentUri.isNotEmpty ? task.contentUri : task.savePath
        });
      } else if (!await openOnDesktop(task.savePath)) {
        throw Exception(task.savePath);
      }
    } catch (_) {
      SmartDialog.showToast(l10n.openFailed);
    }
  }

  /// 暂停下载
  ///
  /// 保留已下载的部分文件，之后点「继续」可断点续传。
  /// 若不再需要该任务，用 [remove] 彻底删除并清理临时文件。
  void cancel(DownloadTaskModel task) {
    // 等待 WiFi 的任务已是暂停状态：登出等场景下同样要取消自动继续
    _waitingWifi.remove(task);
    if (task.status != DownloadStatus.downloading) return;
    task.status = DownloadStatus.paused;
    _tokens.remove(task)?.cancel();
    _notifyImmediate();
  }

  /// 从列表彻底移除任务（用户放弃续传时调用）
  ///
  /// 未完成的临时文件一并清理，避免残留占用空间。
  Future<void> remove(DownloadTaskModel task) async {
    _tokens.remove(task)?.cancel();
    _speed.remove(task);
    tasks.remove(task);
    // 仅清理未完成的临时文件；已完成的下载属于用户资产，不删除
    if (task.status != DownloadStatus.finished && task.savePath.isNotEmpty) {
      try {
        final f = File(task.savePath);
        if (f.existsSync()) f.deleteSync();
      } catch (_) {}
    }
    _notifyImmediate();
  }

  /// 继续（失败 / 已暂停的任务）
  ///
  /// 已落盘的部分文件若仍存在，用 Range 从断点续传；否则从头下载。
  /// 打包下载总是换新链接从头下载。
  Future<void> retry(DownloadTaskModel task) async {
    if (task.sourceUrl.isEmpty || task.status == DownloadStatus.downloading) {
      return;
    }
    task.status = DownloadStatus.downloading;
    task.error = null;
    task.speed = 0;
    _notifyImmediate();
    await _enqueue(task);
  }

  Future<void> _start(DownloadTaskModel task, {required bool freshLink}) async {
    // 排队期间可能已被暂停或移除
    if (!tasks.contains(task) || task.status != DownloadStatus.downloading) {
      return;
    }
    // 仅本任务写过数据的文件才算断点（downloaded 为 0 时同名文件可能是别人的）
    final partial = File(task.savePath);
    var resumeFrom =
        task.downloaded > 0 && partial.existsSync() ? partial.lengthSync() : 0;
    final archive = isArchive(task);
    // 流式打包每次内容都重新生成，不能续传；删掉残片以免占用原文件名
    if (archive && resumeFrom > 0) {
      partial.deleteSync();
      resumeFrom = 0;
    }

    // 直链有时效：换新链接；云端版本已变（或无从确认）则丢弃断点从头下载
    if (!freshLink && task.sourceUri.isNotEmpty) {
      // 换链接期间可被暂停 / 移除，届时 token 已不在
      final token = _tokens[task] = CancelToken();
      try {
        if (archive) {
          final url = await FileApi.getArchiveUrl(
              [task.sourceUri.substring(_archivePrefix.length)]);
          if (_tokens[task] != token) return;
          task.sourceUrl = url;
        } else {
          final info = FileItemModel.fromJson(
              await FileApi.getFileInfo(task.sourceUri, useCache: false));
          final url =
              await FileApi.getDownloadUrl(task.sourceUri, useCache: false);
          if (_tokens[task] != token) return;
          if (resumeFrom > 0 &&
              (task.entity.isEmpty || info.primaryEntity != task.entity)) {
            partial.deleteSync();
            resumeFrom = 0;
          }
          task.sourceUrl = url;
          task.entity = info.primaryEntity;
        }
      } catch (e) {
        if (_tokens[task] != token) return;
        _tokens.remove(task);
        task.status = DownloadStatus.failed;
        task.error = errorText(e, l10n.networkError);
        _notifyImmediate();
        return;
      }
    }

    if (resumeFrom > 0) {
      task.downloaded = resumeFrom;
      if (task.totalSize > 0) {
        task.progress = resumeFrom / task.totalSize;
      }
    }
    if (resumeFrom == 0) {
      // 文件不存在或被清空：从头开始
      task.downloaded = 0;
      task.progress = 0;
      task.totalSize = 0;
    }
    _notifyImmediate();
    await _runDownload(task,
        systemDownloads: task.systemDownloads, resumeFrom: resumeFrom);
  }

  Future<void> _runDownload(DownloadTaskModel task,
      {bool systemDownloads = false, int resumeFrom = 0}) async {
    final blocked = await WifiOnly.blocked();
    // 检查网络期间可能已被暂停或移除
    if (!tasks.contains(task) || task.status != DownloadStatus.downloading) {
      return;
    }
    if (blocked) return _waitForWifi(task);
    final token = CancelToken();
    _tokens[task] = token;
    // 解析保存路径：系统下载目录 → 临时目录；应用专属目录 → /storage/emulated/0/cloudreve
    final String workingPath;
    try {
      if (resumeFrom > 0) {
        workingPath = task.savePath;
      } else if (systemDownloads) {
        workingPath = await _tempPath();
      } else {
        final dir = Directory(await _appDir());
        // 挑选与赋值之间没有 await：并发任务不会选中同一个名字
        workingPath = _freePath(dir, task.name,
            tasks.where((t) => t != task).map((t) => t.savePath).toSet());
      }
      task.savePath = workingPath;
    } catch (e) {
      // 目录创建失败（通常为「所有文件访问」权限未开启）：标记失败并引导授权
      task.status = DownloadStatus.failed;
      task.error = errorText(e, l10n.cannotCreateDownloadFolder);
      _tokens.remove(task);
      if (e is _StoragePermissionException) {
        _downloadsChannel.invokeMethod('openAllFilesAccess');
        SmartDialog.showToast(l10n.itemDownloadFailed(task.name, e.message));
      } else {
        SmartDialog.showToast(
            l10n.itemDownloadFailed(task.name, errorText(e, l10n.cannotCreateDownloadFolder)));
      }
      _notifyImmediate();
      return;
    }
    // 登记为「正在写入」：清理缓存时跳过该文件，避免下载中途被删
    AppCache.markActive(workingPath);
    try {
      // 断点续传：已有部分文件时用 Range 请求剩余字节，并以追加方式写入。
      // dio.download 只能整个文件覆盖写，无法追加，因此续传必须走手工流式写入。
      final canRange = resumeFrom > 0 && File(workingPath).existsSync();
      if (canRange) {
        await _downloadWithRange(task, workingPath, resumeFrom, token);
      } else {
        await _dio.download(
          task.sourceUrl,
          workingPath,
          cancelToken: token,
          // 必须显式关闭：dio 默认 true，会在失败/取消时删除已下载的部分文件，
          // 导致「继续」时无文件可续、只能从头下载。
          deleteOnError: false,
          onReceiveProgress: (received, total) {
            task.totalSize = total;
            task.progress = total > 0 ? received / total : 0;
            _updateProgress(task, received);
            _notifyThrottled();
          },
        );
      }
      // 流式响应出错时仍是 HTTP 200：以 ZIP 结尾记录确认内容完整
      if (isArchive(task) && !_isCompleteZip(workingPath)) {
        File(workingPath).deleteSync();
        task.downloaded = 0;
        throw Exception(l10n.archiveIncomplete);
      }
      if (task.totalSize <= 0) task.totalSize = File(workingPath).lengthSync();
      task.progress = 1;
      task.downloaded = task.totalSize;
      task.speed = 0;
      if (systemDownloads) {
        task.savePath = await _moveToSystemDownloads(task, workingPath);
      }
      task.status = DownloadStatus.finished;
      _notifyImmediate();
    } on DioException catch (e) {
      // 已被暂停 / 移除：状态由取消方设置，此时可能已点了「继续」，不可改动
      if (_tokens[task] != token) return;
      task.status = DownloadStatus.failed;
      task.error = errorText(e, l10n.networkError);
      SmartDialog.showToast(l10n.itemDownloadFailed(task.name, task.error ?? l10n.unknownError));
      _notifyImmediate();
    } catch (e) {
      if (_tokens[task] != token) return;
      task.status = DownloadStatus.failed;
      task.error = errorText(e, l10n.saveFileFailed);
      SmartDialog.showToast(l10n.itemDownloadFailed(task.name, task.error ?? l10n.unknownError));
      // 转入系统下载目录失败：清理临时文件
      if (systemDownloads) {
        final tmp = File(workingPath);
        if (tmp.existsSync()) tmp.deleteSync();
      }
      _notifyImmediate();
    } finally {
      AppCache.unmarkActive(workingPath);
      _tokens.remove(task);
      _speed.remove(task);
    }
  }

  /// 从指定字节偏移继续下载（Range 续传）。
  ///
  /// dio 的 `download` 只能整文件覆盖写，无法追加；这里手工发起请求并把
  /// 响应流追加到已存在的部分文件末尾。
  Future<void> _downloadWithRange(DownloadTaskModel task, String path,
      int resumeFrom, CancelToken token) async {
    final response = await _dio.get<ResponseBody>(
      task.sourceUrl,
      cancelToken: token,
      options: Options(
        headers: {'Range': 'bytes=$resumeFrom-'},
        responseType: ResponseType.stream,
        validateStatus: (s) => s == 200 || s == 206 || s == 416,
      ),
    );

    final status = response.statusCode ?? 0;
    if (status != 206) {
      // 正文不再需要：立即关闭连接
      unawaited(response.data!.stream.listen((_) {}).cancel());
    }
    // 416 且总大小与本地一致：上次已下完，只差转存（Content-Range: bytes */总大小）
    if (status == 416) {
      final range = response.headers.value('content-range') ?? '';
      final total =
          int.tryParse(range.split('/').last.trim()) ?? task.totalSize;
      if (total == resumeFrom) {
        task.totalSize = total;
        return;
      }
    }
    // 206 = 部分内容，符合续传预期
    if (status != 206) {
      // 服务端不支持 Range（或直链已变更）：退回整体重下
      await _dio.download(
        task.sourceUrl,
        path,
        cancelToken: token,
        deleteOnError: false,
        onReceiveProgress: (received, t) {
          task.totalSize = t;
          task.progress = t > 0 ? received / t : 0;
          _updateProgress(task, received);
          _notifyThrottled();
        },
      );
      if (task.totalSize <= 0) {
        task.totalSize = File(path).lengthSync();
      }
      return;
    }

    // 从 Content-Range 解析完整文件大小，用于进度换算
    final cr = response.headers.value('content-range') ?? '';
    var totalSize = task.totalSize;
    final m = RegExp(r'/\s*(\d+)').firstMatch(cr);
    if (m != null) {
      totalSize = int.tryParse(m.group(1) ?? '') ?? totalSize;
    }
    task.totalSize = totalSize;

    final raf = await File(path).open(mode: FileMode.append);
    var received = resumeFrom;
    try {
      await for (final chunk in response.data!.stream) {
        raf.writeFromSync(chunk);
        received += chunk.length;
        task.downloaded = received;
        task.progress = totalSize > 0 ? received / totalSize : 0;
        _updateProgress(task, received);
        _notifyThrottled();
      }
      await raf.flush();
    } finally {
      await raf.close();
    }
  }

  /// 调用原生将临时文件保存到系统公共 Download 目录
  Future<String> _moveToSystemDownloads(
      DownloadTaskModel task, String tempPath) async {
    final name = task.name;
    // iOS 没有公共下载目录：存入应用的文档目录，在「文件」App 中可见
    if (isDesktopOS || _isIOS) {
      final dir = _isIOS
          ? await getApplicationDocumentsDirectory()
          : await getDownloadsDirectory();
      if (dir == null) throw Exception(l10n.saveToSystemFolderFailed);
      return moveIntoDirectory(File(tempPath), dir, name);
    }
    final saved = await _downloadsChannel.invokeMapMethod<String, String>(
      'saveToDownloads',
      {'fileName': name, 'sourcePath': tempPath},
    );
    task.contentUri = saved?['uri'] ?? '';
    final path = saved?['path'];
    if (path == null || path.isEmpty) {
      throw Exception(l10n.saveToSystemFolderFailed);
    }
    return path;
  }
}

/// 末尾 22 字节是 ZIP 的中央目录结束记录（服务端不写注释）
bool _isCompleteZip(String path) {
  final file = File(path).openSync();
  try {
    final length = file.lengthSync();
    if (length < 22) return false;
    file.setPositionSync(length - 22);
    return listEquals(file.readSync(4), const [0x50, 0x4B, 0x05, 0x06]);
  } finally {
    file.closeSync();
  }
}

/// [dir] 中尚未被占用的 [name] 路径，同名时自动编号
String _freePath(Directory dir, String name, [Set<String> taken = const {}]) {
  // 文件名来自服务端：去除路径分隔符，避免写到目录之外
  final safe = name.replaceAll(RegExp(r'[/\\]'), '_');
  final dot = safe.lastIndexOf('.');
  final cut = dot > 0 ? dot : safe.length;
  var dest = '${dir.path}${Platform.pathSeparator}$safe';
  for (var i = 1;
      taken.contains(dest) ||
          FileSystemEntity.typeSync(dest) != FileSystemEntityType.notFound;
      i++) {
    dest = '${dir.path}${Platform.pathSeparator}'
        '${safe.substring(0, cut)} ($i)${safe.substring(cut)}';
  }
  return dest;
}

/// 将 [source] 移入 [dir] 并命名为 [name]，同名时自动编号，不覆盖已有文件
Future<String> moveIntoDirectory(
    File source, Directory dir, String name) async {
  await dir.create(recursive: true);
  // 同步占位：同时完成的同名任务不会互相覆盖
  final dest = _freePath(dir, name);
  File(dest).createSync(exclusive: true);
  try {
    try {
      await source.rename(dest);
    } on FileSystemException {
      // 跨磁盘无法直接移动：复制后删除
      await source.copy(dest);
      await source.delete();
    }
  } catch (_) {
    File(dest).deleteSync();
    rethrow;
  }
  return dest;
}

/// 应用专属目录权限不足异常
class _StoragePermissionException implements Exception {
  final String message;
  _StoragePermissionException(this.message);
  @override
  String toString() => message;
}

/// 单个任务的实时下载速度计算状态
class _DownloadSpeedState {
  double lastBytes = 0;
  DateTime lastTime = DateTime.now();
  double speed = 0;
}
