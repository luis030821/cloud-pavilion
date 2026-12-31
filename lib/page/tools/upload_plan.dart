import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:cloudpavilion/api/FileApi.dart';
import 'package:cloudpavilion/config/AppTheme.dart';
import 'package:cloudpavilion/config/AppWidgets.dart';
import 'package:cloudpavilion/model/FileItemModel.dart';
import 'package:cloudpavilion/model/FileListPage.dart';
import 'package:cloudpavilion/model/UploadTaskModel.dart';
import 'package:cloudpavilion/util/ErrorText.dart';
import 'package:cloudpavilion/util/UploadManager.dart';
import 'package:cloudpavilion/l10n/l10n.dart';

/// 待上传的本地文件
typedef UploadFile = ({String name, String path, int size, Uint8List? bytes});

/// 处理过重名后可直接入队的上传；[previous] 非空表示覆盖（新增版本）
typedef PlannedUpload = ({
  UploadFile file,
  String name,
  String uri,
  String? previous
});

enum ConflictChoice { replace, keepBoth, skip }

typedef ConflictAnswer = ({ConflictChoice choice, bool all});

/// 询问如何处理重名；[remaining] 为含本次在内尚未处理的重名数。返回 null 表示放弃
typedef AskConflict = Future<ConflictAnswer?> Function(String name,
    {required bool canReplace, required int remaining});

/// 文件夹与快捷方式绝不能被文件覆盖
bool _replaceable(FileItemModel f) => !f.isDir && !f.isShortcut;

/// 目录下的全部条目（逐页读取：界面上的列表可能过期或不完整）
Future<Map<String, FileItemModel>> _listAll(String uri) async {
  final all = <String, FileItemModel>{};
  var token = '';
  var loaded = 0;
  for (var page = 0;; page++) {
    final result = FileListPage.fromData(
        await FileApi.listFiles(uri,
            page: page,
            pageSize: 1000,
            nextPageToken: token,
            useCache: false),
        loadedBefore: loaded);
    for (final f in result.items) {
      all[f.name] = f;
    }
    loaded = result.loaded;
    token = result.nextToken;
    if (!result.hasMore || result.items.isEmpty) return all;
  }
}

/// `name (1).ext` 形式的第一个空闲名称
String _freeName(String name, Set<String> taken) {
  final dot = name.lastIndexOf('.');
  final cut = dot > 0 ? dot : name.length;
  var i = 1;
  String next;
  do {
    next = '${name.substring(0, cut)} (${i++})${name.substring(cut)}';
  } while (taken.contains(next));
  return next;
}

/// 入队前检查目标目录中的重名并逐一询问。
/// 查询失败时照常上传：服务端拒绝后任务会记为重名，重试时再选择
Future<List<PlannedUpload>> planUploads(
    String dest, List<UploadFile> files, AskConflict ask) async {
  var remote = <String, FileItemModel>{};
  try {
    remote = await _listAll(dest);
  } catch (e) {
    debugPrint('upload conflicts: $e');
  }
  var remaining = files.where((f) => remote.containsKey(f.name)).length;
  final taken = {...remote.keys, for (final f in files) f.name};
  final claimed = <String>{};
  final planned = <PlannedUpload>[];
  ConflictChoice? forAll;
  for (final file in files) {
    var name = file.name;
    String? previous;
    final existing = remote[name];
    if (claimed.contains(name)) {
      // 同一批里的重名文件：都保留
      name = _freeName(name, taken);
      if (existing != null) remaining--;
    } else if (existing != null) {
      var choice = forAll;
      if (choice == null ||
          choice == ConflictChoice.replace && !_replaceable(existing)) {
        final answer = await ask(name,
            canReplace: _replaceable(existing), remaining: remaining);
        choice = answer?.choice ?? ConflictChoice.skip;
        if (answer != null && answer.all) forAll = choice;
      }
      remaining--;
      if (choice == ConflictChoice.keepBoth) {
        name = _freeName(name, taken);
      } else if (choice == ConflictChoice.replace && _replaceable(existing)) {
        previous = existing.primaryEntity;
      } else {
        continue;
      }
    }
    claimed.add(name);
    taken.add(name);
    planned.add((
      file: file,
      name: name,
      uri: '$dest/${Uri.encodeComponent(name)}',
      previous: previous,
    ));
  }
  return planned;
}

/// 重试上传；因重名失败的任务先让用户选择处理方式
Future<void> retryUpload(UploadTaskModel task, AskConflict ask) async {
  final manager = UploadManager.instance;
  if (!task.conflict) return manager.retry(task);
  final parent = task.uri.substring(0, task.uri.lastIndexOf('/'));
  final Map<String, FileItemModel> remote;
  try {
    remote = await _listAll(parent);
  } catch (e) {
    SmartDialog.showToast(errorText(e, l10n.networkError));
    return;
  }
  final existing = remote[task.name];
  String? previous;
  if (existing != null) {
    final answer = await ask(task.name,
        canReplace: _replaceable(existing), remaining: 1);
    // 弹窗期间任务可能已被删除或重新开始
    if (answer == null ||
        !manager.tasks.contains(task) ||
        task.status != UploadStatus.failed) {
      return;
    }
    switch (answer.choice) {
      case ConflictChoice.skip:
        return manager.remove(task);
      case ConflictChoice.keepBoth:
        task.name = _freeName(task.name, remote.keys.toSet());
        task.uri = '$parent/${Uri.encodeComponent(task.name)}';
      case ConflictChoice.replace:
        if (!_replaceable(existing)) return;
        previous = existing.primaryEntity;
    }
  }
  task.previous = previous;
  return manager.retry(task);
}

/// 重名处理弹窗；[applyToAll] 为勾选框的初始值
AskConflict conflictDialog(BuildContext context, {bool applyToAll = false}) =>
    (name, {required canReplace, required remaining}) async {
      if (!context.mounted) return null;
      var all = applyToAll && remaining > 1;
      return showDialog<ConflictAnswer>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => StatefulBuilder(builder: (ctx, setState) {
          Widget button(String label, ConflictChoice choice,
                  {bool primary = false}) =>
              AppDialogButton(
                label: label,
                primary: primary,
                onPressed: () =>
                    Navigator.pop(ctx, (choice: choice, all: all)),
              );
          return AppDialogCard(
            header: Text(
              l10n.fileAlreadyExists,
              style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  canReplace
                      ? l10n.nameConflictMessage(name)
                      : l10n.nameConflictFolderMessage(name),
                  style: TextStyle(
                      fontSize: 14, height: 1.5, color: AppColors.ink2),
                ),
                if (remaining > 1)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(l10n.applyToAll(remaining)),
                    value: all,
                    onChanged: (v) => setState(() => all = v!),
                  ),
              ],
            ),
            actions: [
              button(l10n.skipFile, ConflictChoice.skip),
              button(l10n.keepBoth, ConflictChoice.keepBoth,
                  primary: !canReplace),
              if (canReplace)
                button(l10n.replaceFile, ConflictChoice.replace,
                    primary: true),
            ],
          );
        }),
      );
    };
