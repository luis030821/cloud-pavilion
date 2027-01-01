import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show ValueNotifier, debugPrint, kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cloudpavilion/api/FileApi.dart';
import 'package:cloudpavilion/exception/BusinessException.dart';
import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/model/FileItemModel.dart';
import 'SyncManager.dart';
import 'UploadManager.dart';
import 'WifiOnly.dart';

const _channel = MethodChannel('cloudreve/downloads');

/// 本地副本目录。不放在缓存中：可能含尚未上传的修改，系统清理缓存会丢失。
/// Android 的 FileProvider 只共享此目录
Future<Directory> _openRoot() async =>
    Directory('${(await getApplicationSupportDirectory()).path}/open');

/// 下载并用系统默认应用打开（PDF / Office / 压缩包等应用内无法预览的文件）。
/// 在外部应用中保存的修改由 [uploadEdits] 传回云端
Future<void> openExternally(FileItemModel item,
    {CancelToken? cancelToken, ProgressCallback? onProgress}) async {
  item = item.followed;
  // 浏览器里没有本地副本：直接打开签名直链
  if (kIsWeb) {
    await launchUrl(Uri.parse(
        await FileApi.getDownloadUrl(item.path, useCache: false)));
    return;
  }
  // 列表可能已过期：以服务端当前版本为准
  final info = FileItemModel.fromJson(
      await FileApi.getFileInfo(item.path, useCache: false));
  final file = await fetchForOpen(
    FileItemModel(
        type: item.type,
        id: item.id,
        name: item.name,
        size: info.size,
        path: item.path,
        primaryEntity: info.primaryEntity),
    await _openRoot(),
    () => FileApi.getDownloadUrl(item.path, useCache: false),
    cancelToken: cancelToken,
    onProgress: onProgress,
  );
  if (cancelToken?.isCancelled ?? false) return;
  await openLocalFile(file);
}

/// Borra las copias locales de [account] ("sitio|usuario"). Las que tienen
/// cambios sin subir se conservan para no perderlos.
Future<void> removeLocalCopies(String account, {Directory? root}) async {
  if (kIsWeb) return;
  try {
    final dir = root ?? await _openRoot();
    if (!await dir.exists()) return;
    final metas = await dir
        .list()
        .where((e) => e is File && e.path.endsWith('.json'))
        .cast<File>()
        .toList();
    for (final meta in metas) {
      await _locked(meta, () async {
        final copy = await _Copy.read(meta);
        if (copy == null || copy.data['account'] != account) return;
        if (await copy.edited) return;
        if (await copy.pin.exists()) await copy.pin.delete();
        await copy.delete();
      });
    }
    offlineChanged.value++;
  } catch (e) {
    debugPrint('remove local copies: $e');
  }
}

/// Extensiones que Windows ejecuta al abrirlas
final _runnable = RegExp(
    r'\.(exe|msi|msix|appx|appinstaller|application|appref-ms|bat|cmd|com|scr|'
    r'pif|cpl|lnk|url|vbs|vbe|js|jse|wsf|wsh|hta|ps1|jar|py|pyw|reg|msc|scf|'
    r'inf|chm|gadget|settingcontent-ms|library-ms|search-ms)[. ]*$',
    caseSensitive: false);

/// Qué abrir para [path]: en Windows, de un ejecutable se abre su carpeta, para
/// que un archivo de la nube nunca se ejecute con un clic
Uri openTarget(String path, {required bool windows}) =>
    windows && _runnable.hasMatch(path)
        ? File(path).parent.uri
        : Uri.file(path);

/// [openTarget] en el escritorio; devuelve false si el sistema no pudo abrirlo
Future<bool> openOnDesktop(String path) {
  final target = openTarget(path, windows: Platform.isWindows);
  if (target != Uri.file(path)) SmartDialog.showToast(l10n.executableNotRun);
  return launchUrl(target);
}

/// 交给系统默认应用打开本地副本（iOS 无法打开本地路径）
Future<void> openLocalFile(File file) async {
  if (Platform.isAndroid) {
    await _channel.invokeMethod('openFile', {'path': file.path});
  } else if (!await openOnDesktop(file.path)) {
    throw Exception(file.path);
  }
}

String _safe(String s) => s.replaceAll(RegExp(r'[/\\:*?"<>|]'), '_');

/// 一份本地副本：目录 <key>/ 存放文件本身，<key>.json 记录其来源与下载时的状态
class _Copy {
  final File meta;
  final Map<String, dynamic> data;
  _Copy(this.meta, this.data);

  static Future<_Copy?> read(File meta) async {
    try {
      return _Copy(meta, jsonDecode(await meta.readAsString()));
    } catch (_) {
      return null;
    }
  }

  Directory get dir =>
      Directory(meta.path.substring(0, meta.path.length - '.json'.length));
  File get file => File('${dir.path}/${_safe(data['name'])}');

  /// 「离线可用」标记，独立于 [data]：重新下载或上传改写元数据时不会丢
  File get pin => File('${dir.path}.offline');

  Future<Map<String, dynamic>?> readPin() async {
    try {
      return jsonDecode(await pin.readAsString());
    } catch (_) {
      return null;
    }
  }

  Future<void> writePin(Map<String, dynamic> value) =>
      pin.writeAsString(jsonEncode(value), flush: true);

  Future<void> delete() async {
    if (await dir.exists()) await dir.delete(recursive: true);
    await meta.delete();
  }

  /// 外部应用保存过、尚未上传
  Future<bool> get edited async {
    final stat = await file.stat();
    return stat.type == FileSystemEntityType.file &&
        localSig(stat) != data['sig'];
  }

  Future<void> save() => meta.writeAsString(jsonEncode(data), flush: true);
}

File _metaOf(Directory root, String account, String id) =>
    File('${root.path}/${_safe('${account}_$id')}.json');

final _busy = <String, Future<void>>{};

/// 同一副本的下载 / 删除串行进行：后台刷新与手动打开不会写同一个临时文件
Future<T> _locked<T>(File meta, Future<T> Function() task) async {
  while (_busy[meta.path] != null) {
    await _busy[meta.path];
  }
  final done = Completer<void>();
  _busy[meta.path] = done.future;
  try {
    return await task();
  } finally {
    _busy.remove(meta.path);
    done.complete();
  }
}

/// 取得 [item] 在 [root] 下的本地副本；同一内容版本已下载过则直接复用
Future<File> fetchForOpen(
    FileItemModel item, Directory root, Future<String> Function() url,
    {CancelToken? cancelToken, ProgressCallback? onProgress}) async {
  final meta =
      _metaOf(root, await SyncManager.currentAccount(), item.id);
  return _locked(
      meta,
      () => _fetch(item, meta, url,
          cancelToken: cancelToken, onProgress: onProgress));
}

Future<File> _fetch(
    FileItemModel item, File meta, Future<String> Function() url,
    {CancelToken? cancelToken, ProgressCallback? onProgress}) async {
  final account = await SyncManager.currentAccount();
  final root = meta.parent;
  var old = await _Copy.read(meta);
  if (old != null && await old.edited) {
    await uploadEdits(root: root);
    old = await _Copy.read(meta);
    // 上传失败：打开含修改的副本，绝不覆盖
    if (old != null && await old.edited) return old.file;
  }
  if (old != null &&
      item.primaryEntity.isNotEmpty &&
      old.data['entity'] == item.primaryEntity &&
      old.data['name'] == item.name &&
      await old.file.exists()) {
    await meta.setLastModified(DateTime.now());
    return old.file;
  }

  final copy = _Copy(meta, {
    'account': account,
    'uri': item.path,
    'name': item.name,
    'entity': item.primaryEntity,
  });
  await root.create(recursive: true);
  // 先写临时文件再改名，中断的下载不会被当成完整文件复用
  final part = File('${copy.dir.path}.part');
  await Dio().download(await url(), part.path,
      cancelToken: cancelToken, onReceiveProgress: onProgress);
  // 下载期间外部应用又保存了旧副本：保留修改，下次再取新版本
  if (old != null && await old.edited) {
    await part.delete();
    return old.file;
  }
  if (await copy.dir.exists()) await copy.dir.delete(recursive: true);
  await copy.dir.create();
  copy.data['sig'] = localSig(await part.stat());
  await copy.save();
  return part.rename(copy.file.path);
}

Future<void>? _uploading;

/// 已提示过失败的文件，避免每次重试都弹出提示
final Set<String> _reported = {};

/// 把外部应用中保存的修改传回云端（回到应用时、启动时以及电脑端定时调用）
Future<void> uploadEdits({Directory? root}) async {
  if (kIsWeb) return;
  return _uploading ??=
      _uploadEdits(root).whenComplete(() => _uploading = null);
}

Future<void> _uploadEdits(Directory? root) async {
  final dir = root ?? await _openRoot();
  if (!await dir.exists()) return;
  final account = await SyncManager.currentAccount();
  if (account.isEmpty) return;
  await for (final e in dir.list()) {
    if (e is! File || !e.path.endsWith('.json')) continue;
    final copy = await _Copy.read(e);
    if (copy == null || copy.data['account'] != account) continue;
    if (!await copy.edited) {
      if (await copy.pin.exists()) continue;
      // 一周未打开且没有修改的副本可随时重新下载
      if (DateTime.now().difference(await e.lastModified()).inDays >= 7) {
        await copy.delete();
      }
      continue;
    }
    try {
      // 上传期间又保存过则再传一次
      while (await copy.edited) {
        await _uploadCopy(copy);
      }
      _reported.remove(e.path);
      FileApi.invalidateListCache();
      UploadManager.instance.listChanged.value++;
      SmartDialog.showToast(l10n.editsUploaded(copy.data['name']));
    } catch (_) {
      // 修改仍保留在本地，下次再试
      if (_reported.add(e.path)) {
        SmartDialog.showToast(l10n.editsUploadFailed(copy.data['name']));
      }
    }
  }
}

Future<void> _uploadCopy(_Copy copy) async {
  var uri = copy.data['uri'] as String;
  String? previous = copy.data['entity'];
  var conflict = false;
  try {
    final info = FileItemModel.fromJson(
        await FileApi.getFileInfo(uri, useCache: false));
    if (info.primaryEntity != previous) {
      // 云端也被修改过：另存为冲突副本，两份都保留
      uri = '${uri.substring(0, uri.lastIndexOf('/'))}/'
          '${Uri.encodeComponent(conflictName(copy.data['name']))}';
      previous = null;
      conflict = true;
    }
  } on BusinessException catch (e) {
    // 云端已删除：重新创建
    if (e.code != 40016 && e.code != 40044) rethrow;
    previous = null;
  }
  final (:sig, :item) = await uploadFile(copy.file, uri, previous: previous);
  final pin = await copy.readPin();
  if (pin != null && conflict) {
    // 离线文件继续跟踪原文件：修改已存为冲突副本，下次刷新取回原文件的新版本
    copy.data.addAll({'entity': '', 'sig': sig});
    await copy.save();
    return;
  }
  // 云端删除后重新创建的文件换了 ID
  if (pin != null && previous == null) {
    await copy.writePin(pin..remove('cloudId'));
  }
  copy.data.addAll({'uri': uri, 'entity': item.primaryEntity, 'sig': sig});
  await copy.save();
}

// ---------- 离线可用 ----------
// 与上面共用同一份本地副本，仅多一个标记：标记过的副本不会按期清理，并跟随云端更新

/// 一个离线文件；[file] 不存在表示尚未下载完成，[gone] 表示云端已没有原文件
typedef OfflineFile = ({
  String id,
  String name,
  int size,
  File file,
  bool gone
});

/// 当前账号的离线文件 ID（菜单同步判断用，由 [offlineFiles] 更新）
final Set<String> offlineIds = {};

/// 离线列表或其状态变化时递增
final ValueNotifier<int> offlineChanged = ValueNotifier(0);

Future<List<OfflineFile>> offlineFiles({Directory? root}) async {
  final account = await SyncManager.currentAccount();
  final dir = root ?? await _openRoot();
  final result = <OfflineFile>[];
  if (account.isNotEmpty && await dir.exists()) {
    await for (final e in dir.list()) {
      if (e is! File || !e.path.endsWith('.json')) continue;
      final copy = await _Copy.read(e);
      if (copy == null || copy.data['account'] != account) continue;
      final pin = await copy.readPin();
      if (pin == null) continue;
      result.add((
        id: pin['id'],
        name: copy.data['name'],
        size: await copy.file.exists()
            ? await copy.file.length()
            : pin['size'] ?? 0,
        file: copy.file,
        gone: pin['gone'] == true,
      ));
    }
  }
  result.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  offlineIds
    ..clear()
    ..addAll(result.map((e) => e.id));
  return result;
}

/// 标记为离线可用并下载，返回暂时没下载成功的个数（之后刷新时重试）。文件夹忽略
Future<int> keepOffline(Iterable<FileItemModel> items,
    {Directory? root}) async {
  final account = await SyncManager.currentAccount();
  if (account.isEmpty) return 0;
  final dir = root ?? await _openRoot();
  await dir.create(recursive: true);
  final metas = <File>[];
  // 先全部登记，中途退出应用也不会漏掉
  for (var item in items.where((e) => !e.isDir)) {
    item = item.followed;
    final meta = _metaOf(dir, account, item.id);
    await _locked(meta, () async {
      var copy = await _Copy.read(meta);
      if (copy == null ||
          (!await copy.edited &&
              (copy.data['uri'] != item.path ||
                  copy.data['name'] != item.name))) {
        copy = _Copy(meta, {
          'account': account,
          'uri': item.path,
          'name': item.name,
          'entity': '',
        });
        await copy.save();
      }
      await copy.writePin({'id': item.id, 'size': item.size});
    });
    offlineIds.add(item.id);
    metas.add(meta);
  }
  offlineChanged.value++;
  var failed = 0;
  for (final meta in metas) {
    try {
      if (!await _refreshCopy(meta, account)) failed++;
    } catch (_) {
      failed++;
    }
    offlineChanged.value++;
  }
  return failed;
}

/// 按服务端当前版本更新一个离线副本；因网络限制等跳过时返回 false
Future<bool> _refreshCopy(File meta, String account) => _locked(meta, () async {
      Future<bool> switched() async =>
          await SyncManager.currentAccount() != account;
      final copy = await _Copy.read(meta);
      final pin = await copy?.readPin();
      if (copy == null || pin == null || await switched()) return false;
      if (await WifiOnly.blocked()) return false;
      final uri = copy.data['uri'] as String;
      try {
        final info = FileItemModel.fromJson(
            await FileApi.getFileInfo(uri, useCache: false));
        if (await switched()) return false;
        // 同一路径换成了另一个文件：原文件已不在，保留本地副本
        if (pin['cloudId'] != null &&
            info.id.isNotEmpty &&
            pin['cloudId'] != info.id) {
          pin['gone'] = true;
        } else {
          await _fetch(
              FileItemModel(
                  type: 0,
                  id: pin['id'],
                  name: copy.data['name'],
                  size: info.size,
                  path: uri,
                  primaryEntity: info.primaryEntity),
              meta, () async {
            final url = await FileApi.getDownloadUrl(uri, useCache: false);
            // 切换账号后同一路径指向别人的文件
            if (await switched()) throw StateError('account changed');
            return url;
          });
          pin
            ..remove('gone')
            ..['size'] = info.size;
          if (info.id.isNotEmpty) pin['cloudId'] = info.id;
        }
      } on BusinessException catch (e) {
        if ((e.code != 40016 && e.code != 40044) || await switched()) rethrow;
        pin['gone'] = true;
      }
      await copy.writePin(pin);
      return true;
    });

/// 取消离线并删除副本。含尚未上传的修改时只取消标记、保留文件并返回 false
///
/// shortcut: 正在下载的文件要等下载结束才删除；大文件需要立即中止时传 CancelToken
Future<bool> removeOffline(String id, {Directory? root}) async {
  final account = await SyncManager.currentAccount();
  final meta = _metaOf(root ?? await _openRoot(), account, id);
  final deleted = await _locked(meta, () async {
    final copy = await _Copy.read(meta);
    if (copy == null || copy.data['account'] != account) return true;
    if (await copy.pin.exists()) await copy.pin.delete();
    if (await copy.edited) return false;
    await copy.delete();
    return true;
  });
  offlineIds.remove(id);
  offlineChanged.value++;
  return deleted;
}

const offlineRefreshInterval = Duration(minutes: 15);
String _refreshedAccount = '';
DateTime _refreshedAt = DateTime(0);
Future<void>? _refreshing;

/// 启动与回到前台时调用：把离线文件更新到云端当前版本
Future<void> refreshOffline({Directory? root}) async {
  if (kIsWeb) return;
  return _refreshing ??=
      _refreshAll(root).whenComplete(() => _refreshing = null);
}

Future<void> _refreshAll(Directory? root) async {
  final account = await SyncManager.currentAccount();
  // 读取列表同时更新菜单用的 ID，不受刷新间隔限制
  final files = await offlineFiles(root: root);
  if (files.isEmpty ||
      (account == _refreshedAccount &&
          DateTime.now().difference(_refreshedAt) < offlineRefreshInterval)) {
    return;
  }
  // 先上传外部修改，避免与刷新同时读写同一副本
  await uploadEdits(root: root);
  var complete = true;
  for (final f in files) {
    // 副本位于 <root>/<key>/<name>
    final meta = File('${f.file.parent.path}.json');
    try {
      if (!await _refreshCopy(meta, account)) complete = false;
    } catch (_) {
      complete = false; // 离线或下载失败：保留旧副本
    }
  }
  // 没做完就不计入间隔，下次回到前台再试
  if (complete) {
    _refreshedAccount = account;
    _refreshedAt = DateTime.now();
  }
  offlineChanged.value++;
}
