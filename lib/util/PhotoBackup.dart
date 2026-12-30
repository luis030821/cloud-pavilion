import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:workmanager/workmanager.dart';

import 'package:cloudpavilion/api/FileApi.dart';
import 'package:cloudpavilion/api/StorageUploader.dart';
import 'package:cloudpavilion/exception/BusinessException.dart';
import 'package:cloudpavilion/l10n/l10n.dart';
import 'DioUtil.dart';
import 'ErrorText.dart';
import 'SpUtils.dart';
import 'WifiOnly.dart';

/// 一个待备份的照片 / 视频
typedef BackupItem = ({String id, String name, Future<File?> Function() file});

typedef BackupConfig = ({Set<String> albums, String dest});

const _task = 'photoBackup';
const _mainPort = 'photoBackup.main';
const _workerPort = 'photoBackup.worker';

/// 后台任务入口（独立 isolate）
@pragma('vm:entry-point')
void photoBackupDispatcher() {
  Workmanager().executeTask((_, __) async {
    DartPluginRegistrant.ensureInitialized();
    // 应用进程还活着：交给主 isolate 上传，避免两处同时刷新 token
    final main = IsolateNameServer.lookupPortByName(_mainPort);
    if (main != null) {
      final reply = ReceivePort();
      main.send(reply.sendPort);
      final alive = await reply.first
          .timeout(const Duration(seconds: 5), onTimeout: () => false);
      reply.close();
      if (alive == true) return true;
    }
    final port = ReceivePort();
    IsolateNameServer.removePortNameMapping(_workerPort);
    IsolateNameServer.registerPortWithName(port.sendPort, _workerPort);
    try {
      await LocaleController.load();
      await DioUtil.bootModelScopeSites();
      await PhotoManager.setIgnorePermissionCheck(true);
      await PhotoBackup.run(background: true);
    } finally {
      IsolateNameServer.removePortNameMapping(_workerPort);
      port.close();
    }
    return true;
  });
}

/// 相册自动备份（Android）：只上传，从不删除手机或云端的任何内容。
///
/// shortcut: 定时检查（系统最短 15 分钟一次），新照片不是即时上传；
/// 需要即时可改用 WorkManager 的 content URI 触发器
class PhotoBackup {
  PhotoBackup._();

  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static const _configKey = 'photoBackup';

  // shortcut: WorkManager 约 10 分钟后强制结束后台任务，且不支持跨次续传；
  // 超过此大小的文件只在应用打开时上传
  static const backgroundSizeLimit = 200 * 1024 * 1024;
  static const _backgroundBudget = Duration(minutes: 8);

  /// 界面状态
  static final ValueNotifier<({bool running, int uploaded, String? error})>
      status = ValueNotifier((running: false, uploaded: 0, error: null));

  static Future<String> _owner() async =>
      '${await SpUtils.getString('CurrentBaseUrl')}|'
      '${await SpUtils.getString('currentUserName')}';

  /// 当前账号的备份设置；未开启返回 null
  static Future<BackupConfig?> config() async {
    final raw = await SpUtils.getString('$_configKey|${await _owner()}');
    if (raw.isEmpty) return null;
    final map = jsonDecode(raw) as Map<String, dynamic>;
    return (
      albums: {...(map['albums'] as List).cast<String>()},
      dest: map['dest'] as String
    );
  }

  /// 保存设置并注册后台任务；[value] 为 null 时关闭
  static Future<void> save(BackupConfig? value) async {
    final key = '$_configKey|${await _owner()}';
    if (value == null) {
      await SpUtils.remove(key);
      await Workmanager().cancelByUniqueName(_task);
      return;
    }
    await SpUtils.setString(key,
        jsonEncode({'albums': value.albums.toList(), 'dest': value.dest}));
    await _schedule();
    unawaited(run());
  }

  static Future<void> _schedule() => Workmanager().registerPeriodicTask(
        _task,
        _task,
        frequency: const Duration(minutes: 15),
        constraints: Constraints(networkType: NetworkType.connected),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      );

  /// 应用启动时调用：注册后台入口，启动与回到前台时各检查一次
  static Future<void> start() async {
    if (!supported) return;
    await Workmanager().initialize(photoBackupDispatcher);
    final port = ReceivePort();
    IsolateNameServer.removePortNameMapping(_mainPort);
    IsolateNameServer.registerPortWithName(port.sendPort, _mainPort);
    port.listen((reply) {
      (reply as SendPort).send(true);
      run();
    });
    AppLifecycleListener(onResume: run);
    unawaited(run());
  }

  static Future<void> run({bool background = false}) async {
    if (status.value.running) return;
    if (!background &&
        IsolateNameServer.lookupPortByName(_workerPort) != null) {
      return;
    }
    status.value = (running: true, uploaded: 0, error: null);
    String? error;
    try {
      final cfg = await config();
      if (cfg == null || !await SpUtils.getBool('isLogin')) return;
      if (await WifiOnly.blocked()) return;
      final albums =
          await PhotoManager.getAssetPathList(type: RequestType.common);
      final items = <BackupItem>[];
      for (final album in albums.where((a) => cfg.albums.contains(a.id))) {
        final count = await album.assetCountAsync;
        for (final asset
            in await album.getAssetListRange(start: 0, end: count)) {
          items.add((
            id: asset.id,
            name: await asset.titleAsync,
            file: () => asset.originFile,
          ));
        }
      }
      error = await backup(items, cfg.dest, background: background);
    } catch (e) {
      error = errorText(e, l10n.unknownError);
    } finally {
      status.value =
          (running: false, uploaded: status.value.uploaded, error: error);
    }
  }

  /// 上传尚未备份过的条目，返回最后一个错误
  static Future<String?> backup(List<BackupItem> items, String dest,
      {bool background = false}) async {
    final owner = await _owner();
    final doneKey = 'photoBackupDone|$owner|$dest';
    final done = {...await SpUtils.getStringList(doneKey)};
    final clock = Stopwatch()..start();
    String? error;
    var failures = 0;
    for (final item in items) {
      if (done.contains(item.id)) continue;
      if (background && clock.elapsed > _backgroundBudget) break;
      // 中途退出 / 切换账号 / 离开 WiFi 立即停止
      if (await _owner() != owner ||
          !await SpUtils.getBool('isLogin') ||
          await WifiOnly.blocked()) {
        break;
      }
      try {
        final file = await item.file();
        if (file == null) continue;
        final size = await file.length();
        if (background && size > backgroundSizeLimit) continue;
        await _uploadUnique(file, size, dest, item);
        done.add(item.id);
        await SpUtils.setStringList(doneKey, done.toList());
        failures = 0;
      } catch (e) {
        error = errorText(e, l10n.unknownError);
        // 连续失败多半是网络或服务端问题，下次再试
        if (++failures >= 3) break;
      }
    }
    return error;
  }

  /// 云端已有同名同大小文件视为已备份；同名但内容不同则另存，绝不覆盖
  static Future<void> _uploadUnique(
      File file, int size, String dest, BackupItem item) async {
    final dot = item.name.lastIndexOf('.');
    final cut = dot < 0 ? item.name.length : dot;
    final names = [
      item.name,
      '${item.name.substring(0, cut)}_${item.id}${item.name.substring(cut)}',
    ];
    for (final name in names) {
      final uri = '$dest/${Uri.encodeComponent(name)}';
      try {
        await _upload(file, size, uri);
        status.value = (
          running: true,
          uploaded: status.value.uploaded + 1,
          error: null
        );
        return;
      } on BusinessException catch (e) {
        if (e.code != 40004) rethrow; // 40004：同名对象已存在
        final info = await FileApi.getFileInfo(uri, useCache: false);
        if (info['size'] == size) return;
        if (name == names.last) rethrow;
      }
    }
  }

  static Future<void> _upload(File file, int size, String uri) async {
    final session = await FileApi.createUploadSession(uri, size);
    final uploader = StorageUploader(session, size);
    final chunk = (session['chunk_size'] as num?)?.toInt() ?? 0;
    try {
      final raf = await file.open();
      try {
        final total = chunk <= 0 || size == 0 ? 1 : (size + chunk - 1) ~/ chunk;
        for (var i = 0; i < total; i++) {
          final bytes = await raf.read(chunk <= 0 ? size : chunk);
          await uploader.sendChunk(i, bytes);
        }
      } finally {
        await raf.close();
      }
      await uploader.finish();
    } catch (_) {
      // 释放会话，否则目标名称一直被占用
      try {
        await FileApi.deleteUploadSession(
            session['session_id'] as String, uri);
      } catch (_) {}
      rethrow;
    }
    FileApi.invalidateListCache();
  }
}
