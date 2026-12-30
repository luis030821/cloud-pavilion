import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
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
  if (Platform.isAndroid) {
    await _channel.invokeMethod('openFile', {'path': file.path});
  } else if (!await launchUrl(Uri.file(file.path))) {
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

  /// 外部应用保存过、尚未上传
  Future<bool> get edited async {
    final stat = await file.stat();
    return stat.type == FileSystemEntityType.file &&
        localSig(stat) != data['sig'];
  }

  Future<void> save() => meta.writeAsString(jsonEncode(data), flush: true);
}

/// 取得 [item] 在 [root] 下的本地副本；同一内容版本已下载过则直接复用
Future<File> fetchForOpen(
    FileItemModel item, Directory root, Future<String> Function() url,
    {CancelToken? cancelToken, ProgressCallback? onProgress}) async {
  final account = await SyncManager.currentAccount();
  final meta = File('${root.path}/${_safe('${account}_${item.id}')}.json');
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
      // 一周未打开且没有修改的副本可随时重新下载
      if (DateTime.now().difference(await e.lastModified()).inDays >= 7) {
        if (await copy.dir.exists()) await copy.dir.delete(recursive: true);
        await e.delete();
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
  try {
    final info = FileItemModel.fromJson(
        await FileApi.getFileInfo(uri, useCache: false));
    if (info.primaryEntity != previous) {
      // 云端也被修改过：另存为冲突副本，两份都保留
      uri = '${uri.substring(0, uri.lastIndexOf('/'))}/'
          '${Uri.encodeComponent(conflictName(copy.data['name']))}';
      previous = null;
    }
  } on BusinessException catch (e) {
    // 云端已删除：重新创建
    if (e.code != 40016 && e.code != 40044) rethrow;
    previous = null;
  }
  final (:sig, :item) = await uploadFile(copy.file, uri, previous: previous);
  copy.data.addAll({'uri': uri, 'entity': item.primaryEntity, 'sig': sig});
  await copy.save();
}
