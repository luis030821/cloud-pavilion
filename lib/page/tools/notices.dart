import 'package:flutter/material.dart';
import 'package:cloudpavilion/util/UploadManager.dart';
import 'package:cloudpavilion/util/DownloadManager.dart';
import 'package:cloudpavilion/model/UploadTaskModel.dart';
import 'package:cloudpavilion/model/DownloadTaskModel.dart';
import 'package:cloudpavilion/config/AppWidgets.dart';
import 'package:cloudpavilion/config/Responsive.dart';
import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/page/index/download.dart';
import 'package:cloudpavilion/page/index/trash.dart';

/// 已移到回收站，可直接打开回收站
SnackBar trashedSnack(BuildContext context, int count) =>
    _viewSnack(context, l10n.movedToTrash(count), () => const TrashPage(), 1100);

/// 上传 / 下载已加入队列，可直接打开传输页
SnackBar transferSnack(BuildContext context, String message,
        {bool upload = false}) =>
    _viewSnack(context, message, () => Download(initialTab: upload ? 1 : 0), 900);

SnackBar _viewSnack(BuildContext context, String message, Widget Function() page,
    double maxWidth) {
  // 提前取 Navigator：点击时发起页面可能已关闭
  final navigator = Navigator.of(context, rootNavigator: isCompact(context));
  return appSnack(message,
      action: SnackBarAction(
        label: l10n.view,
        onPressed: () {
          if (!navigator.mounted) return;
          navigator.push(MaterialPageRoute(
              builder: (_) => PageWidth(maxWidth: maxWidth, child: page())));
        },
      ));
}

/// 在传输入口图标上显示进行中的任务数
class TransferBadge extends StatelessWidget {
  final Widget child;

  const TransferBadge({super.key, required this.child});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge(
            [DownloadManager.instance, UploadManager.instance]),
        builder: (context, child) {
          final active = DownloadManager.instance.tasks
                  .where((t) => t.status == DownloadStatus.downloading)
                  .length +
              UploadManager.instance.tasks
                  .where((t) => t.status == UploadStatus.uploading)
                  .length;
          return Badge.count(
              count: active, isLabelVisible: active > 0, child: child);
        },
        child: child,
      );
}
