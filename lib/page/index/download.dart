import 'package:flutter/material.dart';
import 'package:cloudpavilion/config/Responsive.dart';
import 'package:cloudpavilion/config/AppTheme.dart';
import 'package:cloudpavilion/config/AppWidgets.dart';
import 'package:cloudpavilion/model/DownloadTaskModel.dart';
import 'package:cloudpavilion/model/UploadTaskModel.dart';
import 'package:cloudpavilion/page/tools/upload_plan.dart';
import 'package:cloudpavilion/page/tools/OfflineDownloadPage.dart';
import 'package:cloudpavilion/util/DownloadManager.dart';
import 'package:cloudpavilion/util/UploadManager.dart';
import 'package:cloudpavilion/l10n/l10n.dart';

/// 传输页（本地下载 + 后台上传任务）
class Download extends StatefulWidget {
  Download({super.key});

  @override
  State<Download> createState() => _DownloadState();
}

class _DownloadState extends State<Download>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  /// 下拉刷新：重新触发下载 / 上传列表重建
  /// （本地任务实时更新，无需网络请求，仅重绘 UI）
  Future<void> _refresh() async {
    DownloadManager.instance.refresh();
    UploadManager.instance.refresh();
  }

  /// 弹出「并行上传数量」设置弹窗（参考网页版的并发设置，1~20）
  void _showConcurrencySheet() {
    var value = UploadManager.instance.maxConcurrent;
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AppDialogCard(
          header: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.parallelUploads,
                style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink),
              ),
              const SizedBox(height: 5),
              Text(
                l10n.parallelUploadsDescription,
                style: TextStyle(fontSize: 12.5, color: AppColors.ink3),
              ),
            ],
          ),
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.parallelUploadsValue(value),
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Slider(
                value: value.toDouble(),
                min: 1,
                max: 20,
                divisions: 19,
                label: '$value',
                activeColor: AppColors.primary,
                inactiveColor: AppColors.line,
                onChanged: (v) => setState(() => value = v.toInt()),
              ),
            ],
          ),
          actions: [
            AppDialogButton(
              label: l10n.cancel,
              onPressed: () => Navigator.pop(ctx),
            ),
            AppDialogButton(
              label: l10n.save,
              primary: true,
              onPressed: () {
                UploadManager.instance.setMaxConcurrent(value);
                Navigator.pop(ctx);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 订阅主题：深浅色切换时重建页面与任务行图标配色
    Theme.of(context);
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: pagePad),
            child: PageHeader(
              title: l10n.tabTransfers,
              subtitle: l10n.transfersSubtitle,
              // 宽屏由侧边栏直接打开时没有上一页
              leading: !Navigator.canPop(context)
                  ? null
                  : IconTile(
                      icon: Icons.arrow_back_ios_new,
                      filled: false,
                      compact: true,
                      onTap: () => Navigator.pop(context),
                    ),
              actions: [
                // 并行上传数量设置（像网页版一样可自定义并发）
                IconTile(
                  icon: Icons.speed_outlined, tooltip: l10n.transferSettings,
                  onTap: _showConcurrencySheet,
                ),
                // 离线下载：服务器后台下载链接到云盘（任务列表页）
                IconTile(
                  icon: Icons.cloud_download_outlined, tooltip: l10n.remoteDownload,
                  onTap: () => openPage(context, const OfflineDownloadPage(), maxWidth: 900),
                ),
              ],
            ),
          ),
          // 计数徽标 + 选中高亮：监听任务状态与标签切换，轻量刷新不重建整页
          ListenableBuilder(
            listenable: Listenable.merge([
              DownloadManager.instance,
              UploadManager.instance,
              _tabController,
            ]),
            builder: (context, _) {
              final activeD = DownloadManager.instance.tasks
                  .where((t) => t.status == DownloadStatus.downloading)
                  .length;
              final activeU = UploadManager.instance.tasks
                  .where((t) => t.status == UploadStatus.uploading)
                  .length;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: pagePad),
                child: _Segmented(
                  labels: [l10n.tabDownloads, l10n.tabUploads],
                  counts: ['$activeD', '$activeU'],
                  index: _tabController.index,
                  onChanged: (i) => _tabController.index = i,
                ),
              );
            },
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _DownloadTab(onRefresh: _refresh),
                _UploadTab(onRefresh: _refresh),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 下载任务 Tab：仅监听下载任务变化，独立刷新
class _DownloadTab extends StatefulWidget {
  final Future<void> Function() onRefresh;

  const _DownloadTab({required this.onRefresh});

  @override
  State<_DownloadTab> createState() => _DownloadTabState();
}

class _DownloadTabState extends State<_DownloadTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    Theme.of(context);
    // 主题切换时强制重建：EmptyState 的配色由 AppColors 静态令牌计算，
    // 若不复建会在切换瞬间残留旧主题颜色（文字变淡等错乱）
    final brightness = Theme.of(context).brightness;
    return ListenableBuilder(
      key: ValueKey(brightness),
      listenable: DownloadManager.instance,
      builder: (context, _) {
        final tasks = DownloadManager.instance.tasks;
        return RefreshIndicator(
          onRefresh: widget.onRefresh,
          child: tasks.isEmpty
              // 空列表也可下拉刷新：用可滚动容器承载空状态
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    SizedBox(height: 150),
                    EmptyState(
                      icon: Icons.download_for_offline_outlined,
                      title: l10n.noDownloads,
                      subtitle: l10n.noDownloadsHint,
                    ),
                  ],
                )
              : ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(pagePad, 14, pagePad, 16),
                  children: [
                    for (final t in tasks.where((t) =>
                        t.status == DownloadStatus.downloading))
                      _DownloadRow(task: t),
                    if (tasks.any((t) =>
                            t.status == DownloadStatus.downloading) &&
                        tasks.any(
                            (t) => t.status != DownloadStatus.downloading))
                      const SizedBox(height: 14),
                    if (tasks
                        .any((t) => t.status != DownloadStatus.downloading)) ...[
                      SectionHeader(
                        title: l10n.statusCompleted,
                        count:
                            '${tasks.where((t) => t.status != DownloadStatus.downloading).length}',
                        trailing: _ClearButton(
                          onTap: () => DownloadManager.instance.clearFinished(),
                        ),
                      ),
                      const SizedBox(height: 2),
                      for (final t in tasks.where((t) =>
                          t.status != DownloadStatus.downloading))
                        _DownloadRow(task: t),
                    ],
                  ],
                ),
        );
      },
    );
  }
}

/// 上传任务 Tab：仅监听上传任务变化，独立刷新
class _UploadTab extends StatefulWidget {
  final Future<void> Function() onRefresh;

  const _UploadTab({required this.onRefresh});

  @override
  State<_UploadTab> createState() => _UploadTabState();
}

class _UploadTabState extends State<_UploadTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    Theme.of(context);
    // 主题切换时强制重建，避免 EmptyState 残留旧主题配色
    final brightness = Theme.of(context).brightness;
    return ListenableBuilder(
      key: ValueKey(brightness),
      listenable: UploadManager.instance,
      builder: (context, _) {
        final tasks = UploadManager.instance.tasks;
        return RefreshIndicator(
          onRefresh: widget.onRefresh,
          child: tasks.isEmpty
              // 空列表也可下拉刷新：用可滚动容器承载空状态
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    SizedBox(height: 150),
                    EmptyState(
                      icon: Icons.file_upload_outlined,
                      title: l10n.noUploads,
                      subtitle: l10n.noUploadsHint,
                    ),
                  ],
                )
              : ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(pagePad, 14, pagePad, 16),
                  children: [
                    for (final t in tasks.where(
                        (t) => t.status == UploadStatus.uploading))
                      _UploadRow(task: t),
                    if (tasks.any(
                            (t) => t.status == UploadStatus.uploading) &&
                        tasks.any(
                            (t) => t.status != UploadStatus.uploading))
                      const SizedBox(height: 14),
                    if (tasks.any(
                        (t) => t.status != UploadStatus.uploading)) ...[
                      SectionHeader(
                        title: l10n.statusCompleted,
                        count:
                            '${tasks.where((t) => t.status != UploadStatus.uploading).length}',
                        trailing: _ClearButton(
                          onTap: () => UploadManager.instance.clearFinished(),
                        ),
                      ),
                      const SizedBox(height: 2),
                      for (final t in tasks.where(
                          (t) => t.status != UploadStatus.uploading))
                        _UploadRow(task: t),
                    ],
                  ],
                ),
        );
      },
    );
  }
}

/// 下载任务行
class _DownloadRow extends StatelessWidget {
  final DownloadTaskModel task;

  const _DownloadRow({required this.task});

  @override
  Widget build(BuildContext context) {
    final downloading = task.status == DownloadStatus.downloading;
    final ok = task.status == DownloadStatus.finished;
    final archive = DownloadManager.isArchive(task);
    // 流式打包没有总大小：进度条改为不定态，不显示百分比与总量
    final unknown = task.totalSize < 0;
    final row = Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        children: [
          UriThumb(
            uri: archive ? '' : task.sourceUri,
            name: task.name,
            size: 44,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task.name,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w500),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 9),
                if (downloading) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: unknown ? null : task.progress.clamp(0.0, 1.0),
                      minHeight: 5,
                      color: AppColors.primary,
                      backgroundColor: AppColors.line,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Text(
                        _formatSpeed(task.speed),
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.ink3,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const Spacer(),
                      Text(
                        unknown
                            ? formatBytes(task.downloaded)
                            : '${formatBytes(task.downloaded)} / ${formatBytes(task.totalSize)}',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.ink3,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ] else
                  Text(
                    ok
                        ? task.savePath
                        : DownloadManager.instance.isWaitingWifi(task)
                            ? l10n.waitingWifi
                            : task.status == DownloadStatus.paused
                                ? archive
                                    ? l10n.pausedRestart
                                    : _pausedLabel(
                                        task.downloaded, task.totalSize)
                            : l10n.downloadFailed(task.error ?? l10n.unknownError),
                    style: TextStyle(
                      fontSize: 12,
                      // 暂停不是错误：用中性灰，只有真正失败才用红色
                      color: ok ||
                              task.status == DownloadStatus.paused
                          ? AppColors.ink3
                          : AppColors.danger,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (downloading)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!unknown)
                  Text(
                    '${(task.progress * 100).toStringAsFixed(0)}%',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.ink3,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                const SizedBox(width: 8),
                _TaskActionButton(
                  icon: Icons.pause,
                  label: l10n.pause,
                  onTap: () => DownloadManager.instance.cancel(task),
                ),
              ],
            )
          else if (ok)
            const Icon(Icons.check_circle, size: 22, color: AppColors.success)
          else
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _TaskActionButton(
                  icon: Icons.play_arrow,
                  label: l10n.resume,
                  primary: true,
                  onTap: () => DownloadManager.instance.retry(task),
                ),
                const SizedBox(width: 6),
                _TaskActionButton(
                  icon: Icons.delete_outline,
                  label: l10n.delete,
                  onTap: () => DownloadManager.instance.remove(task),
                ),
              ],
            ),
        ],
      ),
    );
    if (!ok || !DownloadManager.instance.canOpen) return row;
    return InkWell(
      onTap: () => DownloadManager.instance.open(task),
      child: row,
    );
  }
}

/// 上传字节速率格式化（B/s、KB/s、MB/s、GB/s）
String _formatSpeed(double bytesPerSec) {
  if (bytesPerSec <= 0) return '--/s';
  if (bytesPerSec < 1024) return '${bytesPerSec.toStringAsFixed(0)} B/s';
  if (bytesPerSec < 1024 * 1024) {
    return '${(bytesPerSec / 1024).toStringAsFixed(1)} KB/s';
  }
  if (bytesPerSec < 1024 * 1024 * 1024) {
    return '${(bytesPerSec / 1024 / 1024).toStringAsFixed(1)} MB/s';
  }
  return '${(bytesPerSec / 1024 / 1024 / 1024).toStringAsFixed(1)} GB/s';
}

/// 上传任务行
class _UploadRow extends StatelessWidget {
  final UploadTaskModel task;

  const _UploadRow({required this.task});

  @override
  Widget build(BuildContext context) {
    final uploading = task.status == UploadStatus.uploading;
    final ok = task.status == UploadStatus.finished;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        children: [
          UriThumb(
            uri: task.uri,
            name: task.name,
            size: 44,
            // 只有上传完成后服务端才有真实内容，上传中取缩略图会拿到
            // 空占位并污染缓存，因此完成前只显示类型图标
            available: ok,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task.name,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w500),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 9),
                if (uploading) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: task.progress.clamp(0.0, 1.0),
                      minHeight: 5,
                      color: AppColors.primary,
                      backgroundColor: AppColors.line,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Text(
                        _formatSpeed(task.speed),
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.ink3,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${formatBytes(task.uploaded)} / ${formatBytes(task.size)}',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.ink3,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ] else
                  Text(
                    ok
                        ? l10n.uploadCompleted
                        : UploadManager.instance.isWaitingWifi(task)
                            ? l10n.waitingWifi
                            : task.status == UploadStatus.paused
                                ? _pausedLabel(
                                    task.transferredBytes, task.size)
                            : l10n.uploadFailed(task.error ?? l10n.unknownError),
                    style: TextStyle(
                      fontSize: 12,
                      // 暂停不是错误：用中性灰，只有真正失败才用红色
                      color:
                          ok || task.status == UploadStatus.paused
                              ? AppColors.ink3
                              : AppColors.danger,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (uploading)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${(task.progress * 100).toStringAsFixed(0)}%',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.ink3,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 8),
                _TaskActionButton(
                  icon: Icons.pause,
                  label: l10n.pause,
                  onTap: () => UploadManager.instance.cancel(task),
                ),
              ],
            )
          else if (ok)
            const Icon(Icons.check_circle, size: 22, color: AppColors.success)
          else
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _TaskActionButton(
                  icon: Icons.play_arrow,
                  label: l10n.resume,
                  primary: true,
                  onTap: () => retryUpload(task, conflictDialog(context)),
                ),
                const SizedBox(width: 6),
                _TaskActionButton(
                  icon: Icons.delete_outline,
                  label: l10n.delete,
                  onTap: () => UploadManager.instance.remove(task),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// 暂停状态文案：显示已完成进度，让用户判断继续是否值得。
/// 例：「已暂停 12.3 MB / 109.0 MB」
String _pausedLabel(int transferred, int total) {
  if (total > 0) {
    return l10n.pausedProgress(formatBytes(transferred), formatBytes(total));
  }
  return transferred > 0
      ? l10n.pausedAmount(formatBytes(transferred))
      : l10n.paused;
}

/// 任务操作按钮（暂停 / 继续 / 删除）
///
/// 纯图标 + Tooltip：文字标签在窄屏任务行里容易挤压文件名，
/// 可发现性由 tooltip 与图标本身的通用语义承载。
class _TaskActionButton extends StatelessWidget {
  final IconData icon;

  /// 无障碍与长按提示文案（不渲染在按钮上）
  final String label;
  final VoidCallback onTap;

  /// 主操作（「继续」）用品牌色突出
  final bool primary;

  const _TaskActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.primary = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = primary ? AppColors.primary : AppColors.ink2;
    return Tooltip(
      message: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: primary ? AppColors.primarySoft : Colors.transparent,
            border: Border.all(
              color: primary ? AppColors.primarySoft : AppColors.line,
            ),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 17, color: color),
        ),
      ),
    );
  }
}

/// 清空已完成记录按钮（仅在已有完成记录时展示）
class _ClearButton extends StatelessWidget {
  final VoidCallback onTap;

  const _ClearButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      // 弹确认框：批量清空不可撤销，先让用户确认，也避免误触
      onTap: () async {
        final ok = await showAppConfirm(
          context: context,
          title: l10n.clearHistory,
          content: l10n.clearHistoryConfirm,
          confirmText: l10n.emptyAction,
          danger: true,
        );
        if (ok) onTap();
      },
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.delete_sweep_outlined, size: 15, color: AppColors.ink3),
            const SizedBox(width: 4),
            Text(
              l10n.emptyAction,
              style: TextStyle(fontSize: 12, color: AppColors.ink3),
            ),
          ],
        ),
      ),
    );
  }
}

/// 胶囊分段控件
class _Segmented extends StatelessWidget {
  final List<String> labels;
  final List<String> counts;
  final int index;
  final ValueChanged<int> onChanged;

  const _Segmented({
    required this.labels,
    required this.counts,
    required this.index,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        children: List.generate(labels.length, (i) {
          final active = i == index;
          return Expanded(
            child: GestureDetector(
              onTap: () => onChanged(i),
              child: Container(
                height: 36,
                decoration: BoxDecoration(
                  color: active ? AppColors.primarySoft : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      labels[i],
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: active ? AppColors.primary : AppColors.ink2,
                      ),
                    ),
                    if (counts[i].isNotEmpty) ...[
                      const SizedBox(width: 5),
                      Text(
                        counts[i],
                        style: TextStyle(
                          fontSize: 10.5,
                          color: active
                              ? AppColors.primary.withValues(alpha: .75)
                              : AppColors.ink3,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}
