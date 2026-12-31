import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';

import '../../api/FileApi.dart';
import '../../config/AppTheme.dart';
import '../../config/AppWidgets.dart';
import '../../model/FileItemModel.dart';
import '../../util/DownloadManager.dart';
import '../../util/ErrorText.dart';
import 'package:cloudpavilion/l10n/l10n.dart';

/// 服务端 NavigatorCapability 位序号
const _capDownload = 7;
const _capVersionControl = 20;

/// 文件详情的附加操作：历史版本
class FileDetailExtras extends StatefulWidget {
  final String uri;
  final String name;

  /// /file/info?extended=true 的 data
  final Map<String, dynamic> info;

  /// 服务端数据改变后刷新详情
  final Future<void> Function() onChanged;

  const FileDetailExtras(
      {super.key,
      required this.uri,
      required this.name,
      required this.info,
      required this.onChanged});

  @override
  State<FileDetailExtras> createState() => _FileDetailExtrasState();
}

class _FileDetailExtrasState extends State<FileDetailExtras> {
  bool _busy = false;

  bool get _isFile => widget.info['type'] == 0;

  /// 快捷方式的版本属于快捷方式本身而非目标内容
  bool get _isShortcut =>
      (widget.info['metadata'] as Map?)?[FileItemModel.redirectKey] != null;

  bool get _owned => widget.info['owned'] == true;

  /// capability 为 base64 位图；服务端未返回时不隐藏，由服务端报错
  bool _can(int bit) {
    final raw = widget.info['capability'];
    if (raw is! String) return true;
    final bytes = base64Decode(raw);
    return bit ~/ 8 < bytes.length && bytes[bit ~/ 8] & (1 << bit % 8) != 0;
  }

  /// 执行一次服务端操作，完成后（无论成败）刷新详情
  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      SmartDialog.showToast(done);
    } catch (e) {
      SmartDialog.showToast(errorText(e, l10n.requestFailed));
    }
    await widget.onChanged();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [..._versions()],
    );
  }

  Widget _title(String text) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 4),
        child: Text(text,
            style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.ink)),
      );

  // ---------- 历史版本 ----------

  List<Widget> _versions() {
    final entities = (widget.info['extended_info'] as Map?)?['entities'];
    if (!_isFile || _isShortcut || entities is! List) return const [];
    // type 0 = 版本（其余为缩略图、实况照片）
    final versions = entities.whereType<Map>().where((e) => e['type'] == 0).toList()
      ..sort((a, b) => '${b['created_at']}'.compareTo('${a['created_at']}'));
    // 只有当前版本时无可操作
    if (versions.length < 2) return const [];
    return [
      _title(l10n.versionHistory),
      for (final v in versions) _versionRow(v),
    ];
  }

  Widget _versionRow(Map v) {
    final id = v['id'] as String;
    final current = id == widget.info['primary_entity'];
    final time = formatTime(v['created_at']);
    final by = (v['created_by'] as Map?)?['nickname'];
    final canManage = !current && _owned && _can(_capVersionControl);
    final canDownload = _can(_capDownload);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(time,
                  style: TextStyle(fontSize: 13.5, color: AppColors.ink)),
              Text(
                  [
                    formatBytes((v['size'] ?? 0) as int),
                    if (by != null) '$by',
                  ].join(' · '),
                  style: TextStyle(fontSize: 12, color: AppColors.ink3)),
              if (current)
                Text(l10n.versionCurrent,
                    style: TextStyle(fontSize: 12, color: AppColors.primary)),
            ],
          ),
        ),
        if (canDownload || canManage)
          PopupMenuButton<Future<void> Function()>(
            tooltip: l10n.versionActions,
            enabled: !_busy,
            // 桌面端默认紧凑密度会把触控区缩到 40
            style: const ButtonStyle(
                visualDensity: VisualDensity.standard,
                tapTargetSize: MaterialTapTargetSize.padded),
            onSelected: (action) => action(),
            itemBuilder: (_) => [
              if (canDownload)
                PopupMenuItem(
                    value: () => _download(id), child: Text(l10n.download)),
              if (canManage) ...[
                PopupMenuItem(
                    value: () => _restore(id, time),
                    child: Text(l10n.restoreVersion)),
                PopupMenuItem(
                    value: () => _delete(id, time),
                    child: Text(l10n.deleteVersion)),
              ],
            ],
          )
        else
          const SizedBox(height: 48),
      ],
    );
  }

  Future<void> _download(String version) async {
    try {
      final url = await FileApi.getEntityDownloadUrl(widget.uri, version);
      // 不传 sourceUri：续传时它会换取当前版本的直链，静默下错版本
      DownloadManager.instance.startDownload(widget.name, url);
      SmartDialog.showToast(l10n.downloadStarted(widget.name));
    } catch (e) {
      SmartDialog.showToast(errorText(e, l10n.requestFailed));
    }
  }

  Future<void> _restore(String version, String time) async {
    final ok = await showAppConfirm(
      context: context,
      title: l10n.restoreVersion,
      content: l10n.restoreVersionConfirm(time),
    );
    if (!ok || !mounted) return;
    await _run(() => FileApi.setCurrentVersion(widget.uri, version),
        l10n.versionRestored);
  }

  Future<void> _delete(String version, String time) async {
    final ok = await showAppConfirm(
      context: context,
      title: l10n.deleteVersion,
      content: l10n.deleteVersionConfirm(time),
      confirmText: l10n.delete,
      danger: true,
    );
    if (!ok || !mounted) return;
    await _run(() => FileApi.deleteVersion(widget.uri, version),
        l10n.versionDeleted);
  }
}
