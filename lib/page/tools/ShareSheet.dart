import 'package:flutter/material.dart';
import 'package:cloudpavilion/config/AppTheme.dart';
import 'package:cloudpavilion/config/AppWidgets.dart';
import 'package:cloudpavilion/l10n/l10n.dart';

/// 分享参数（有效期 / 访问密码 / 下载后自动过期）
class ShareParams {
  final int? expireSeconds;
  final String password;
  final int? remainDownloads;
  const ShareParams(
      {this.expireSeconds, this.password = '', this.remainDownloads});
}

/// 创建分享参数弹窗（存储页批量分享、预览页快捷分享共用）
Future<ShareParams?> showShareDialog(BuildContext context, String fileName) {
  return showDialog<ShareParams>(
    context: context,
    builder: (ctx) {
      int? expireSeconds;
      bool autoExpire = false;
      final passwordController = TextEditingController();
      final remainController = TextEditingController();
      return StatefulBuilder(
        builder: (ctx, setState) => AppDialogCard(
          header: Text(
            l10n.createShare,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 分享对象（统一小字说明，突出文件名）
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: AppColors.bg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.insert_drive_file_outlined,
                          size: 16, color: AppColors.ink3),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          fileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 12.5, color: AppColors.ink2),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(l10n.expiry,
                    style: TextStyle(fontSize: 13, color: AppColors.ink2)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final (seconds, label) in [
                      (null, l10n.expiryNever),
                      (86400, l10n.expiryOneDay),
                      (604800, l10n.expirySevenDays),
                      (2592000, l10n.expiryThirtyDays),
                    ])
                      ChoiceChip(
                        label: Text(label),
                        selected: expireSeconds == seconds,
                        showCheckmark: false,
                        selectedColor: AppColors.primary,
                        backgroundColor: AppColors.surface,
                        side: BorderSide(color: AppColors.line),
                        shape: const StadiumBorder(),
                        labelStyle: TextStyle(
                          fontSize: 13,
                          color: expireSeconds == seconds
                              ? Colors.white
                              : AppColors.ink2,
                        ),
                        onSelected: (_) =>
                            setState(() => expireSeconds = seconds),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: passwordController,
                  decoration: appFieldDecoration(l10n.accessPassword).copyWith(
                    prefixIcon: Icon(Icons.lock_outline,
                        size: 18, color: AppColors.ink3),
                    helperText: l10n.accessPasswordHint,
                    helperStyle:
                        TextStyle(fontSize: 12, color: AppColors.ink3),
                  ),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.expireAfterDownloads,
                      style: TextStyle(fontSize: 14, color: AppColors.ink)),
                  value: autoExpire,
                  activeTrackColor: AppColors.primary,
                  onChanged: (v) => setState(() => autoExpire = v),
                ),
                if (autoExpire) ...[
                  const SizedBox(height: 8),
                  TextField(
                    controller: remainController,
                    keyboardType: TextInputType.number,
                    decoration: appFieldDecoration(l10n.downloadLimit, hint: l10n.downloadLimitHint),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            AppDialogButton(
              label: l10n.cancel,
              onPressed: () => Navigator.pop(ctx),
            ),
            AppDialogButton(
              label: l10n.create,
              primary: true,
              onPressed: () => Navigator.pop(
                ctx,
                ShareParams(
                  expireSeconds: expireSeconds,
                  password: passwordController.text.trim(),
                  remainDownloads: autoExpire
                      ? int.tryParse(remainController.text.trim())
                      : null,
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}
