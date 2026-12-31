import 'dart:io';

import 'package:flutter/services.dart';

/// 安装 Nautilus 角标扩展与图标（需系统装有 nautilus-python，没有则文件无害地闲置）
Future<void> installNautilusExtension() async {
  if (!Platform.isLinux) return;
  final env = Platform.environment;
  final data = env['XDG_DATA_HOME'] ?? '${env['HOME']}/.local/share';
  final targets = {
    'cloudpavilion.py': '$data/nautilus-python/extensions',
    for (final s in ['synced', 'pending', 'error'])
      'emblem-cloudpavilion-$s.svg': '$data/icons/hicolor/scalable/emblems',
  };
  try {
    for (final MapEntry(key: name, value: dir) in targets.entries) {
      await Directory(dir).create(recursive: true);
      await File('$dir/$name')
          .writeAsString(await rootBundle.loadString('assets/nautilus/$name'));
    }
  } on FileSystemException catch (_) {
    // 角标只是附加功能，写不进去不影响同步
  }
}
