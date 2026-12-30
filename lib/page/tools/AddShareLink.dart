import 'package:flutter/material.dart';

import 'package:cloudpavilion/api/ShareApi.dart';
import 'package:cloudpavilion/config/AppWidgets.dart';
import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/util/ErrorText.dart';

/// 粘贴他人的分享链接，在 [folderUri] 下创建快捷方式；成功返回 true
Future<bool> addShareLink(BuildContext context, String folderUri) async {
  final messenger = ScaffoldMessenger.of(context);
  void show(String text) => messenger.showSnackBar(appSnack(text));

  final input = await showAppInput(
      context: context,
      title: l10n.addShareLink,
      label: l10n.shareLinkHint);
  if (input == null || input.trim().isEmpty) return false;
  final link = ShareApi.parseLink(input);
  if (link == null) {
    show(l10n.invalidShareLink);
    return false;
  }
  var password = link.password;
  try {
    var info = await ShareApi.getShareInfo(link.id, password: password);
    if (info['unlocked'] == false) {
      if (!context.mounted) return false;
      final typed = await showAppInput(
          context: context,
          title: l10n.accessPassword,
          label: l10n.accessPassword,
          initial: password);
      if (typed == null || typed.isEmpty) return false;
      password = typed.trim();
      info = await ShareApi.getShareInfo(link.id, password: password);
      if (info['unlocked'] == false) {
        show(l10n.wrongSharePassword);
        return false;
      }
    }
    await ShareApi.createShortcut(folderUri, link.id, password, info);
    show(l10n.shortcutCreated(info['name'].toString()));
    return true;
  } catch (e) {
    show(l10n.createFailed(errorText(e, l10n.unknownError)));
    return false;
  }
}
