import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// 其他应用分享来的文件（ShareActivity 写入 files/shared/<id>/<文件名>）
Future<List<File>> pendingShares() async {
  final dir = Directory('${(await getApplicationSupportDirectory()).path}/shared');
  if (!await dir.exists()) return [];
  return dir.list(recursive: true).where((e) => e is File).cast<File>().toList();
}

/// 移入 shared_queued/，之后不再视为待处理
Future<File> claimShare(File file) async {
  final from = file.parent;
  final root = from.parent.parent.path;
  final id = from.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
  await Directory('$root/shared_queued').create(recursive: true);
  final to = await from.rename('$root/shared_queued/$id');
  return File('${to.path}/${file.uri.pathSegments.last}');
}
