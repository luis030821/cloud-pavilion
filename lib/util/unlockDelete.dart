import 'package:flutter/material.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:cloudpavilion/api/FileApi.dart';
import 'package:cloudpavilion/config/AppWidgets.dart';
import 'package:cloudpavilion/exception/LockConflictException.dart';
import 'ErrorText.dart';
import 'package:cloudpavilion/l10n/l10n.dart';

/// 删除并处理「文件被占用」锁冲突（前缀 Storage 页 `batchDelete` 的解锁逻辑）。
///
/// - 正常：删除成功返回 `true`。
/// - 命中 [LockConflictException]：弹「强制解锁」确认；确认后解锁并重试删除，
///   成功返回 `true`；用户选择取消返回 `false`。
/// - 其它异常（网络 / 非 0 业务码等）：统一提示失败原因并返回 `false`，
///   避免调用方误以为删除成功（静默失败）。
Future<bool> deleteWithUnlock(
  BuildContext context,
  List<String> uris, {
  bool skipSoftDelete = false,
}) async {
  try {
    await FileApi.deleteFiles(uris, skipSoftDelete: skipSoftDelete);
    return true;
  } on LockConflictException catch (e) {
    if (!context.mounted) return false;
    final unlock = await showAppConfirm(
      context: context,
      title: l10n.fileInUse,
      content: l10n.fileInUseMessage,
    );
    if (unlock != true || !context.mounted) return false;
    try {
      await FileApi.unlockFiles(e.tokens);
      await FileApi.deleteFiles(uris, skipSoftDelete: skipSoftDelete);
      return true;
    } catch (err) {
      _showDeleteError(err);
      return false;
    }
  } catch (e) {
    _showDeleteError(e);
    return false;
  }
}

/// 删除失败统一提示（网络错误 / 服务端业务失败；全局 toast 不依赖 context）
void _showDeleteError(Object e) {
  SmartDialog.showToast(l10n.deleteFailed(errorText(e, l10n.unknownError)));
}