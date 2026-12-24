import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cloudpavilion/api/FileApi.dart';
import 'package:cloudpavilion/model/FileItemModel.dart';
import 'AppCache.dart';

const _channel = MethodChannel('cloudreve/downloads');

/// 下载到缓存并用系统默认应用打开（PDF / Office / 压缩包等应用内无法预览的文件）
Future<void> openExternally(FileItemModel item,
    {CancelToken? cancelToken, ProgressCallback? onProgress}) async {
  // Android 的 FileProvider 只共享 cache/open；两处目录均由 AppCache 负责清理
  final root = Platform.isAndroid
      ? await getTemporaryDirectory()
      : await AppCache.downloadTempDir();
  final file = await fetchForOpen(
    item,
    Directory('${root.path}/open'),
    () => FileApi.getDownloadUrl(item.path),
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

/// 取得 [item] 在 [root] 下的本地副本；同一内容版本已下载过则直接复用
Future<File> fetchForOpen(
    FileItemModel item, Directory root, Future<String> Function() url,
    {CancelToken? cancelToken, ProgressCallback? onProgress}) async {
  String safe(String s) => s.replaceAll(RegExp(r'[/\\:*?"<>|]'), '_');
  final dir =
      Directory('${root.path}/${safe('${item.id}_${item.primaryEntity}')}');
  final file = File('${dir.path}/${safe(item.name)}');
  if (item.primaryEntity.isNotEmpty && await file.exists()) return file;

  await dir.create(recursive: true);
  // 先写临时文件再改名，中断的下载不会被当成完整文件复用
  final part = '${dir.path}/.part';
  AppCache.markActive(part);
  try {
    await Dio().download(await url(), part,
        cancelToken: cancelToken, onReceiveProgress: onProgress);
    // 只读：外部应用的修改不会回传云端，避免用户误以为已保存
    if (Platform.isLinux || Platform.isMacOS) {
      await Process.run('chmod', ['a-w', part]);
    }
    return await File(part).rename(file.path);
  } finally {
    AppCache.unmarkActive(part);
  }
}
