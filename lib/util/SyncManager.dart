import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:cloudpavilion/api/FileApi.dart';
import 'package:cloudpavilion/api/StorageUploader.dart';
import 'package:cloudpavilion/exception/BusinessException.dart';
import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/model/FileItemModel.dart';
import 'package:cloudpavilion/model/FileListPage.dart';
import 'AuthState.dart';
import 'ErrorText.dart';
import 'ExternalOpener.dart';
import 'SpUtils.dart';
import 'SyncEvents.dart';
import 'SyncPlan.dart';
import 'UploadManager.dart';

/// 一个与云端双向同步的本地文件夹
class SyncFolder {
  final String localPath;
  final String remoteUri;

  /// 排除的名称：匹配任一级路径段，两端都不处理
  List<String> exclude;

  bool syncing = false;
  int done = 0;
  int total = 0;
  String? error;
  DateTime? lastSync;

  /// 因批量删除而暂停时，待确认删除的文件（「操作 路径」）；仅存于内存
  Set<String>? pendingDeletes;

  /// 用户确认过的删除清单，只供下一轮使用
  Set<String>? approvedDeletes;

  /// 上一轮中传输失败的相对路径
  final Set<String> failed = {};

  /// 上一轮结束时刻（无论成败）
  DateTime? endedAt;

  SyncFolder(this.localPath, this.remoteUri, {this.exclude = const []});

  Map<String, dynamic> toJson() =>
      {'local': localPath, 'remote': remoteUri, 'exclude': exclude};

  factory SyncFolder.fromJson(Map<String, dynamic> json) => SyncFolder(
      json['local'] as String, json['remote'] as String,
      exclude: (json['exclude'] as List?)?.cast<String>() ?? const []);
}

/// 本次同步须整体中止（账号已切换 / 文件夹已移除）
class _SyncAborted implements Exception {}

class _SyncError implements Exception {
  final String message;
  _SyncError(this.message);
  @override
  String toString() => message;
}

/// 电脑端（Linux / Windows）文件夹双向同步（全局单例）
///
/// 本地文件夹对应云端 Computer/<主机名>/<文件夹名>。每个文件夹根下的
/// `.cloudpavilion` 存放上次同步快照与回收目录：云端删除的文件在本地只会
/// 移入 `.cloudpavilion/trash`，不会直接抹除。
///
/// 云端变更由 /file/events 推送提示；推送连通时每分钟只扫描本地，云端每
/// 15 分钟全量核对一次，推送不可用时退回每分钟全量扫描。本地用扫描而非
/// Directory.watch：Linux 上它不支持递归监听。
///
/// shortcut: 逐个传输，文件数量达到数千时应改为并行传输。
class SyncManager extends ChangeNotifier {
  SyncManager._() {
    // 登出（含 token 失效）时不会调用 switchAccount
    AuthState.isLoggedIn.addListener(() {
      if (!AuthState.isLoggedIn.value) {
        _watch('');
        folders.forEach(_clearStatus);
      }
    });
  }
  static final SyncManager instance = SyncManager._();

  static bool get supported =>
      !kIsWeb && (Platform.isLinux || Platform.isWindows);

  static const _metaDir = '.cloudpavilion';
  static const _interval = Duration(minutes: 1);
  static const _trashLife = Duration(days: 30);
  static const _remoteInterval = Duration(minutes: 15);
  static const _hintDelay = Duration(seconds: 2);

  final List<SyncFolder> folders = [];
  final Dio _dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 15),
    receiveTimeout: const Duration(seconds: 60),
  ));
  Timer? _timer;
  bool _running = false;
  bool _again = false;
  final Map<SyncFolder, SyncEvents> _events = {};
  final Map<SyncFolder, Timer> _hints = {};

  /// 当前账号标识（站点+用户名）；未登录时为空
  static Future<String> currentAccount() async {
    if (!await SpUtils.getBool('isLogin')) return '';
    final siteUrl = await SpUtils.getString('CurrentBaseUrl');
    final userName = await SpUtils.getString('currentUserName');
    return siteUrl.isEmpty || userName.isEmpty ? '' : '$siteUrl|$userName';
  }

  /// 应用启动时调用：恢复文件夹列表并开始定时同步
  Future<void> start() async {
    if (!supported) return;
    _timer ??= Timer.periodic(_interval, (_) {
      syncNow(periodic: true);
      uploadEdits();
    });
    await switchAccount();
  }

  /// 切换账号后重新加载该账号的文件夹（进行中的同步会自行中止）
  Future<void> switchAccount() async {
    if (!supported) return;
    folders.forEach(_clearStatus);
    folders.clear();
    _watch('');
    final account = await currentAccount();
    final raw = await SpUtils.getString('syncFolders_$account');
    if (account.isNotEmpty && raw.isNotEmpty) {
      folders.addAll((jsonDecode(raw) as List)
          .map((e) => SyncFolder.fromJson(e as Map<String, dynamic>)));
    }
    folders.forEach(_writeStatus);
    _watch(account);
    notifyListeners();
    unawaited(syncNow());
  }

  Future<void> _persist() async => SpUtils.setString(
      'syncFolders_${await currentAccount()}',
      jsonEncode(folders.map((f) => f.toJson()).toList()));

  /// 添加同步文件夹；无法添加时抛出带提示文案的异常
  Future<void> addFolder(String path) async {
    final dir = Directory(path).absolute;
    final local = await dir.resolveSymbolicLinks();
    if (dir.parent.path == dir.path) throw _SyncError(l10n.syncRootNotAllowed);
    final sep = Platform.pathSeparator;
    String key(String p) => Platform.isWindows ? '$p$sep'.toLowerCase() : '$p$sep';
    for (final f in folders) {
      if (key(local).startsWith(key(f.localPath)) ||
          key(f.localPath).startsWith(key(local))) {
        throw _SyncError(l10n.syncFolderOverlap(f.localPath));
      }
    }
    final account = await currentAccount();
    if (account.isEmpty) throw _SyncError(l10n.notLoggedIn);
    final host = '${FileApi.computerRootUri}/'
        '${Uri.encodeComponent(Platform.localHostname)}';
    final name = local.split(sep).last;
    var remote = '$host/${Uri.encodeComponent(name)}';
    for (var i = 2; folders.any((f) => f.remoteUri == remote); i++) {
      remote = '$host/${Uri.encodeComponent('$name ($i)')}';
    }
    await FileApi.createFile(remote, 'folder');
    final folder = SyncFolder(local, remote);
    // 必须从空快照开始：残留的旧快照会把「云端没有」误判为「云端已删除」
    await _saveBase(folder, account, {});
    folders.add(folder);
    _writeStatus(folder);
    await _persist();
    _watch(account);
    notifyListeners();
    unawaited(syncNow());
  }

  /// 停止同步；两端文件均保留
  Future<void> removeFolder(SyncFolder folder) async {
    folders.remove(folder);
    _clearStatus(folder);
    _events.remove(folder)?.close();
    _hints.remove(folder)?.cancel();
    await _persist();
    notifyListeners();
  }

  Future<void> setExclude(SyncFolder folder, List<String> names) async {
    folder.exclude = names;
    _writeStatus(folder);
    await _persist();
    notifyListeners();
    await syncNow();
  }

  /// 为 [account] 订阅各文件夹的事件；账号为空时全部断开
  void _watch(String account) {
    if (account.isEmpty) {
      for (final e in _events.values) {
        e.close();
      }
      for (final t in _hints.values) {
        t.cancel();
      }
      _events.clear();
      _hints.clear();
      return;
    }
    for (final f in folders) {
      _events[f] ??= SyncEvents(f.remoteUri,
          () async => await currentAccount() == account, () => _hint(f));
    }
  }

  /// 合并短时间内的事件后同步。自己的上传同样会产生事件：成功的一轮之后
  /// 只会多跑一轮空扫描；失败的一轮则限制为每分钟重试，避免「失败的上传
  /// 产生事件 → 立即重试」的死循环
  void _hint(SyncFolder f, [Duration wait = _hintDelay]) {
    _hints[f] ??= Timer(wait, () {
      _hints.remove(f);
      if (f.syncing) return _hint(f);
      final ended = f.endedAt;
      if (f.error != null && ended != null) {
        final left = _interval - DateTime.now().difference(ended);
        if (left > Duration.zero) return _hint(f, left);
      }
      syncNow();
    });
  }

  /// 立即同步全部文件夹；已在进行时，结束后再补跑一轮。
  /// [periodic] 为定时触发：事件推送连通且本地无变化的文件夹本次跳过
  Future<void> syncNow({bool periodic = false}) async {
    if (_running) {
      if (!periodic) _again = true;
      return;
    }
    _running = true;
    try {
      do {
        _again = false;
        final account = await currentAccount();
        if (account.isEmpty) return;
        for (final f in List.of(folders)) {
          if (periodic && await _canSkip(f, account)) continue;
          await _syncFolder(f, account);
        }
        periodic = false;
      } while (_again);
    } finally {
      _running = false;
    }
  }

  /// 允许 [plan]（即当时的 [SyncFolder.pendingDeletes]）中的删除执行一次；
  /// 届时若出现清单之外的删除，仍会再次暂停
  Future<void> confirmDeletes(SyncFolder folder, Set<String> plan) {
    folder.approvedDeletes = plan;
    return syncNow();
  }

  Future<bool> _canSkip(SyncFolder f, String account) async {
    final last = f.lastSync;
    if (_events[f]?.connected != true ||
        f.error != null ||
        f.pendingDeletes != null ||
        last == null ||
        DateTime.now().difference(last) >= _remoteInterval) {
      return false;
    }
    try {
      return !await _SyncPass(this, f, account).localChanged();
    } catch (_) {
      return false; // 由完整的一轮报告错误
    }
  }

  Future<void> _ensureActive(SyncFolder f, String account) async {
    if (!folders.contains(f) || await currentAccount() != account) {
      throw _SyncAborted();
    }
  }

  Future<void> _syncFolder(SyncFolder f, String account) async {
    f
      ..syncing = true
      ..done = 0
      ..total = 0;
    notifyListeners();
    try {
      await _ensureActive(f, account);
      f.error = await _SyncPass(this, f, account).run();
      f.lastSync = DateTime.now();
      if (f.error == null && f.pendingDeletes == null) await _purgeTrash(f);
    } on _SyncAborted {
      // 账号已切换或文件夹已移除：静默结束
    } catch (e) {
      f.error = errorText(e, l10n.unknownError);
    } finally {
      f.syncing = false;
      f.endedAt = DateTime.now();
      if (folders.contains(f)) _writeStatus(f);
      notifyListeners();
    }
  }

  void _progress() => notifyListeners();

  File _statusFile(SyncFolder f) =>
      File(_join(f.localPath, '$_metaDir/status.json'));

  /// 供文件管理器角标读取。同步写入，避免并发写互相覆盖；元数据目录不存在
  /// （磁盘未挂载等）时不创建，写失败不影响同步
  void _writeStatus(SyncFolder f) {
    try {
      final file = _statusFile(f);
      final tmp = File('${file.path}.tmp')
        ..writeAsStringSync(jsonEncode({
          'busy': f.syncing && f.total > 0,
          'failed': f.error != null || f.pendingDeletes != null,
          'errors': f.failed.toList(),
          'exclude': f.exclude,
        }));
      tmp.renameSync(file.path);
    } on FileSystemException catch (_) {}
  }

  /// 不再同步的文件夹去掉角标
  void _clearStatus(SyncFolder f) {
    try {
      _statusFile(f).deleteSync();
    } on FileSystemException catch (_) {}
  }

  /// 清理超过保留期的回收目录。只动名称是毫秒时间戳的子目录（其它一概不碰），
  /// 清理失败不算同步失败
  Future<void> _purgeTrash(SyncFolder f) async {
    final cutoff = DateTime.now().subtract(_trashLife).millisecondsSinceEpoch;
    try {
      final trash = Directory(_join(f.localPath, '$_metaDir/trash'));
      await for (final e in trash.list(followLinks: false)) {
        final name = e.path.split(Platform.pathSeparator).last;
        if (e is! Directory ||
            !RegExp(r'^\d{13}$').hasMatch(name) ||
            int.parse(name) >= cutoff) {
          continue;
        }
        try {
          await e.delete(recursive: true);
        } on FileSystemException catch (_) {}
      }
    } on FileSystemException catch (_) {
      // 从未删除过文件时回收目录不存在
    }
  }

  // ---------- 快照 ----------

  File _baseFile(SyncFolder f) => File(_join(f.localPath, '$_metaDir/state.json'));

  /// 快照缺失（磁盘未挂载、文件夹被替换）或属于其它账号时拒绝同步，
  /// 绝不把「读不到」当作「已删除」。
  Future<Map<String, SyncPair>> _loadBase(SyncFolder f, String account) async {
    final file = _baseFile(f);
    if (!await file.exists()) throw _SyncError(l10n.syncFolderUnavailable);
    final json = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    if (json['id'] != '$account|${f.remoteUri}') {
      throw _SyncError(l10n.syncFolderUnavailable);
    }
    return (json['entries'] as Map<String, dynamic>).map((k, v) =>
        MapEntry(k, (local: v[0] as String, remote: v[1] as String)));
  }

  Future<void> _saveBase(
      SyncFolder f, String account, Map<String, SyncPair> base) async {
    final file = _baseFile(f);
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(
        jsonEncode({
          'id': '$account|${f.remoteUri}',
          'entries': base.map((k, v) => MapEntry(k, [v.local, v.remote])),
        }),
        flush: true);
    await tmp.rename(file.path);
  }
}

String _join(String root, String rel) =>
    '$root${Platform.pathSeparator}${rel.replaceAll('/', Platform.pathSeparator)}';

String localSig(FileStat s) => '${s.size}|${s.modified.millisecondsSinceEpoch}';

String _remoteSig(FileItemModel f) =>
    f.isDir ? syncDir : '${f.primaryEntity}|${f.size}';

/// 冲突副本的名称；[path] 可为完整路径或仅文件名
String conflictName(String path) {
  final nameStart = path.lastIndexOf(Platform.pathSeparator) + 1;
  final dot = path.lastIndexOf('.');
  final cut = dot > nameStart ? dot : path.length;
  final stamp = DateTime.now()
      .toIso8601String()
      .substring(0, 19)
      .replaceAll(':', '')
      .replaceAll('T', ' ');
  return '${path.substring(0, cut)} '
      '(${l10n.syncConflictTag} $stamp)${path.substring(cut)}';
}

/// 上传整个文件；[previous] 为被覆盖的云端版本，[modified] 默认取文件的修改时间。
/// 返回上传前的本地签名（上传期间又被修改时可据此察觉）与新的云端信息
Future<({String sig, FileItemModel item})> uploadFile(File file, String uri,
    {String? previous, DateTime? modified}) async {
  final stat = await file.stat();
  final session = await FileApi.createUploadSession(uri, stat.size,
      lastModified: (modified ?? stat.modified).millisecondsSinceEpoch,
      previous: previous);
  final sessionId = session['session_id'] as String;
  final uploader = StorageUploader(session, stat.size);
  try {
    final chunkSize = (session['chunk_size'] as num?)?.toInt() ?? 0;
    if (chunkSize <= 0) {
      await uploader.sendChunk(0, file);
    } else {
      final raf = await file.open();
      try {
        // 空文件也需发送一个空分片，服务端才会完成上传
        for (var i = 0; i == 0 || i * chunkSize < stat.size; i++) {
          final left = stat.size - i * chunkSize;
          await uploader.sendChunk(
              i, await raf.read(left < chunkSize ? left : chunkSize));
        }
      } finally {
        await raf.close();
      }
    }
    await uploader.finish();
  } catch (_) {
    // 释放会话，否则占位文件会一直占用该名称
    try {
      await FileApi.deleteUploadSession(sessionId, uri);
    } catch (_) {}
    rethrow;
  }
  final info = FileItemModel.fromJson(
      await FileApi.getFileInfo(uri, useCache: false));
  return (sig: localSig(stat), item: info);
}

/// 单个文件夹的一轮同步
class _SyncPass {
  final SyncManager manager;
  final SyncFolder folder;
  final String account;

  final Map<String, String> _local = {};
  final Map<String, FileItemModel> _remote = {};
  final Set<String> _skip = {};
  late final Map<String, SyncPair> _base;

  // 整轮固定用同一份排除清单：两端扫描若用了不同清单会被误判为删除
  late final Set<String> _exclude = folder.exclude.map(_fold).toSet();

  _SyncPass(this.manager, this.folder, this.account);

  static String _fold(String name) =>
      Platform.isWindows ? name.toLowerCase() : name;

  bool _excluded(String rel) => rel.split('/').map(_fold).any(_exclude.contains);

  String _path(String rel) => _join(folder.localPath, rel);

  String _uri(String rel) => rel.isEmpty
      ? folder.remoteUri
      : '${folder.remoteUri}/${rel.split('/').map(Uri.encodeComponent).join('/')}';

  /// 返回首个单项错误的提示（无错误为 null）；扫描失败 / 断网直接抛出
  Future<String?> run() async {
    _base = await manager._loadBase(folder, account);
    // 排除项不留快照：日后取消排除时两端按首次同步合并，不会传播删除。
    // 立即落盘，即使本轮随后暂停或失败也生效
    final size = _base.length;
    _base.removeWhere((p, _) => _excluded(p));
    if (_base.length != size) {
      await manager._saveBase(folder, account, _base);
    }
    final baseFiles = _base.values.where((e) => e.local != syncDir).length;
    await _scanLocal();
    await _scanRemote('');
    // 扫描期间账号若已切换，_remote 可能来自另一账号，不可据此操作
    await manager._ensureActive(folder, account);

    final remoteSigs = _remote.map((k, v) => MapEntry(k, _remoteSig(v)));
    _base.removeWhere((p, _) => _local[p] == null && _remote[p] == null);
    for (final p in _local.keys) {
      if (_local[p] == syncDir && remoteSigs[p] == syncDir) {
        _base[p] = (local: syncDir, remote: syncDir);
      }
    }
    final actions = planSync(
        base: _base, local: _local, remote: remoteSigs, skip: _skip);
    if (_pauseForDeletes(actions, baseFiles)) return null;
    final remoteDeletes = {
      for (final a in actions)
        if (a.op == SyncOp.deleteRemote) a.path
    };
    folder.total = actions.length;
    folder.failed.clear();
    if (actions.isNotEmpty) manager._writeStatus(folder);

    String? firstError;
    var lastSave = DateTime.now();
    try {
      for (final a in actions) {
        await manager._ensureActive(folder, account);
        // 上级文件夹会整体删除，无需逐个删除子项
        if (a.op != SyncOp.deleteRemote ||
            !remoteDeletes.contains(syncParent(a.path))) {
          try {
            await _apply(a);
          } catch (e) {
            // 断网：后续操作同样会失败，整轮中止
            if (e is DioException && e.response == null) rethrow;
            folder.failed.add(a.path);
            firstError ??= '${a.path}: ${errorText(e, l10n.unknownError)}';
          }
        }
        folder.done++;
        manager._progress();
        if (DateTime.now().difference(lastSave).inSeconds >= 10) {
          await manager._saveBase(folder, account, _base);
          lastSave = DateTime.now();
        }
      }
    } finally {
      await manager._saveBase(folder, account, _base);
      if (actions.isNotEmpty) {
        FileApi.invalidateListCache();
        UploadManager.instance.listChanged.value++;
      }
    }
    return firstError;
  }

  /// 批量删除（超过 20 个文件且超过快照中文件的一半）须经用户确认：
  /// 磁盘挂错、目录被清空、服务端异常都会表现为「对端删除了一切」
  bool _pauseForDeletes(List<SyncAction> actions, int baseFiles) {
    final files = {
      for (final a in actions)
        if ((a.op == SyncOp.deleteLocal || a.op == SyncOp.deleteRemote) &&
            _base[a.path]!.local != syncDir)
          '${a.op.name} ${a.path}'
    };
    final approved = folder.approvedDeletes;
    folder.approvedDeletes = null;
    final pause = files.length > 20 &&
        files.length * 2 > baseFiles &&
        !(approved?.containsAll(files) ?? false);
    folder.pendingDeletes = pause ? files : null;
    return pause;
  }

  /// 只扫描本地，与快照比对
  Future<bool> localChanged() async {
    _base = await manager._loadBase(folder, account);
    await _scanLocal();
    return _base.length != _local.length ||
        _local.entries.any((e) => _base[e.key]?.local != e.value);
  }

  Future<void> _scanLocal([String dir = '']) async {
    final root = folder.localPath;
    // 任一子目录不可读都会抛出并中止：残缺的列表会被误判为删除
    await for (final e in Directory(dir.isEmpty ? root : _path(dir))
        .list(followLinks: false)) {
      var rel = e.path.substring(root.length + 1);
      if (Platform.isWindows) rel = rel.replaceAll('\\', '/');
      if (rel == SyncManager._metaDir) continue;
      if (_excluded(rel)) {
        _skip.add(rel);
        continue;
      }
      if (e is Directory) {
        _local[rel] = syncDir;
        await _scanLocal(rel);
        continue;
      }
      final stat = await e.stat();
      if (e is Link || stat.type != FileSystemEntityType.file) {
        // 符号链接不跟随：避免写到同步文件夹之外
        if (stat.type != FileSystemEntityType.notFound || e is Link) {
          _skip.add(rel);
        }
        continue;
      }
      _local[rel] = localSig(stat);
    }
  }

  Future<void> _scanRemote(String dir) async {
    final subdirs = <String>[];
    var token = '';
    var loaded = 0;
    for (var page = 0;; page++) {
      final result = FileListPage.fromData(
          await FileApi.listFiles(_uri(dir),
              page: page,
              pageSize: 1000,
              orderBy: 'created_at',
              orderDirection: 'asc',
              nextPageToken: token,
              useCache: false),
          loadedBefore: loaded);
      for (final f in result.items) {
        final name = f.name;
        final rel = dir.isEmpty ? name : '$dir/$name';
        if (rel == SyncManager._metaDir) continue;
        final meta = f.metadata ?? const {};
        // 名称来自服务端：拒绝任何可能逃出同步文件夹的写法。
        // 上传中的占位文件与他人分享的快捷方式同样跳过
        if (name.isEmpty ||
            name == '.' ||
            name == '..' ||
            name.contains(RegExp(r'[/\\]')) ||
            meta.containsKey('sys:upload_session_id') ||
            meta.containsKey('sys:shared_redirect') ||
            _excluded(rel)) {
          _skip.add(rel);
          continue;
        }
        _remote[rel] = f;
        if (f.isDir) subdirs.add(rel);
      }
      loaded = result.loaded;
      token = result.nextToken;
      if (!result.hasMore) break;
      if (result.items.isEmpty) throw _SyncError(l10n.invalidServerResponse);
    }
    for (final d in subdirs) {
      await _scanRemote(d);
    }
  }

  Future<void> _apply(SyncAction a) async {
    final p = a.path;
    switch (a.op) {
      case SyncOp.upload:
        await _upload(p);
      case SyncOp.download:
        await _download(p);
      case SyncOp.merge:
        await _download(p, merge: true);
      case SyncOp.mkdirLocal:
        await Directory(_path(p)).create();
        _base[p] = (local: syncDir, remote: syncDir);
      case SyncOp.mkdirRemote:
        await FileApi.createFile(_uri(p), 'folder');
        _base[p] = (local: syncDir, remote: syncDir);
      case SyncOp.deleteLocal:
        await _deleteLocal(p);
      case SyncOp.deleteRemote:
        if (await FileSystemEntity.type(_path(p), followLinks: false) !=
            FileSystemEntityType.notFound) {
          throw _SyncError(l10n.syncChangedMeanwhile);
        }
        // 云端删除默认进入回收站，可恢复
        await FileApi.deleteFiles([_uri(p)]);
        _base.removeWhere((k, _) => k == p || k.startsWith('$p/'));
      case SyncOp.clash:
        throw _SyncError(l10n.syncTypeClash);
    }
  }

  /// 确认本地文件仍是扫描时的状态，避免覆盖用户刚保存的修改
  Future<void> _ensureUnchanged(String p) async {
    final type = await FileSystemEntity.type(_path(p), followLinks: false);
    final current = switch (type) {
      FileSystemEntityType.notFound => null,
      FileSystemEntityType.file => localSig(await FileStat.stat(_path(p))),
      _ => syncDir,
    };
    if (current != _local[p]) throw _SyncError(l10n.syncChangedMeanwhile);
  }

  Future<void> _deleteLocal(String p) async {
    try {
      await FileApi.getFileInfo(_uri(p), useCache: false);
      throw _SyncError(l10n.syncChangedMeanwhile);
    } on BusinessException catch (e) {
      // 仅当服务端明确回答「不存在」才删除本地
      if (e.code != 40016 && e.code != 40044) rethrow;
    }
    await _ensureUnchanged(p);
    if (_local[p] == syncDir) {
      // 非递归删除：文件夹内若有新内容会失败，下一轮重新上传
      try {
        await Directory(_path(p)).delete();
      } on FileSystemException catch (_) {}
    } else {
      final trash = File(_path('${SyncManager._metaDir}/trash/'
          '${DateTime.now().millisecondsSinceEpoch}/$p'));
      await trash.parent.create(recursive: true);
      await File(_path(p)).rename(trash.path);
    }
    _base.remove(p);
  }

  Future<void> _upload(String p) async {
    final (:sig, :item) = await uploadFile(File(_path(p)), _uri(p),
        previous: _remote[p]?.primaryEntity);
    // 记录上传前的签名：上传期间文件若又被修改，下一轮会再次上传
    _base[p] = (local: sig, remote: _remoteSig(item));
  }

  Future<void> _download(String p, {bool merge = false}) async {
    final item = _remote[p]!;
    final tmp = File(_path('${SyncManager._metaDir}/download.tmp'));
    if (item.size == 0) {
      await tmp.writeAsBytes(const []);
    } else {
      final url = await FileApi.getDownloadUrl(_uri(p), useCache: false);
      await manager._dio.download(url, tmp.path);
    }
    if (await tmp.length() != item.size) {
      throw _SyncError(l10n.syncChangedMeanwhile);
    }
    await _ensureUnchanged(p);
    final dest = File(_path(p));
    if (merge) {
      if (await _sameContent(tmp, dest)) {
        await tmp.delete();
        _base[p] = (local: _local[p]!, remote: _remoteSig(item));
        return;
      }
      // 内容冲突：本地版本改名保留，下一轮作为新文件上传
      await dest.rename(conflictName(dest.path));
      manager._again = true;
    }
    await tmp.rename(dest.path);
    _base[p] =
        (local: localSig(await dest.stat()), remote: _remoteSig(item));
  }

  Future<bool> _sameContent(File a, File b) async {
    if (await a.length() != await b.length()) return false;
    final ra = await a.open();
    final rb = await b.open();
    try {
      while (true) {
        final x = await ra.read(1 << 20);
        if (x.isEmpty) return true;
        if (!listEquals(x, await rb.read(x.length))) return false;
      }
    } finally {
      await ra.close();
      await rb.close();
    }
  }
}
