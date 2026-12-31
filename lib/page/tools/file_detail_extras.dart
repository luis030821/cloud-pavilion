import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';

import '../../api/FileApi.dart';
import '../../config/AppTheme.dart';
import '../../config/AppWidgets.dart';
import '../../exception/BusinessException.dart';
import '../../model/FileItemModel.dart';
import '../../util/DownloadManager.dart';
import '../../util/ErrorText.dart';
import 'package:cloudpavilion/l10n/l10n.dart';

/// 服务端 NavigatorCapability 位序号
const _capDownload = 7;
const _capUpdateMetadata = 8;
const _capVersionControl = 20;

/// 桌面端默认紧凑密度会把触控区缩到 40
const _touchTarget = ButtonStyle(
    visualDensity: VisualDensity.standard,
    tapTargetSize: MaterialTapTargetSize.padded);

/// 文件详情的附加操作：标签、历史版本、直链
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
  Future<void> _run(Future<void> Function() action, [String? done]) async {
    setState(() => _busy = true);
    try {
      await action();
      if (done != null) SmartDialog.showToast(done);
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
      children: [..._tags(), ..._versions(), ..._directLink()],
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

  // ---------- 标签 ----------

  List<Widget> _tags() {
    final metadata = widget.info['metadata'] as Map? ?? const {};
    final tags = {
      for (final e in metadata.entries)
        if ('${e.key}'.startsWith('tag:'))
          '${e.key}'.substring(4): '${e.value}'
    };
    final canEdit = _owned && _can(_capUpdateMetadata);
    if (tags.isEmpty && !canEdit) return const [];
    return [
      _title(l10n.tags),
      Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final MapEntry(key: name, value: color) in tags.entries)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_parseColor(color) case final c?) ...[
                  Icon(Icons.circle, size: 10, color: c),
                  const SizedBox(width: 6),
                ],
                Flexible(
                    child: Text(name,
                        style:
                            TextStyle(fontSize: 13.5, color: AppColors.ink))),
                if (canEdit)
                  IconButton(
                    tooltip: l10n.removeTag(name),
                    style: _touchTarget,
                    icon: const Icon(Icons.close, size: 16),
                    onPressed: _busy
                        ? null
                        : () => _run(() => FileApi.patchTag(widget.uri, name,
                            remove: true)),
                  )
                else
                  const SizedBox(width: 8, height: 32),
              ],
            ),
          if (canEdit)
            IconButton(
              tooltip: l10n.addTag,
              style: _touchTarget,
              icon: const Icon(Icons.add, size: 20),
              onPressed: _busy ? null : () => _addTag(tags.keys),
            ),
        ],
      ),
    ];
  }

  /// 网页端颜色为 #RRGGBB；其它写法不显示色点
  Color? _parseColor(String raw) {
    if (!RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(raw)) return null;
    return Color(0xFF000000 | int.parse(raw.substring(1), radix: 16));
  }

  Future<void> _addTag(Iterable<String> existing) async {
    final name = await showAppInput(
      context: context,
      title: l10n.addTag,
      label: l10n.tagName,
      confirmText: l10n.ok,
    );
    // 已有的标签不再写入，否则会清掉它的颜色
    if (name == null || name.isEmpty || existing.contains(name) || !mounted) {
      return;
    }
    await _run(() => FileApi.patchTag(widget.uri, name));
  }

  // ---------- 直链 ----------

  List<Widget> _directLink() {
    // 服务端仅允许所有者（或管理员）创建；详情接口不告知是否管理员
    if (!_isFile || _isShortcut || !_owned || !_can(_capDownload)) {
      return const [];
    }
    return [
      const SizedBox(height: 18),
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            visualDensity: VisualDensity.standard),
        icon: const Icon(Icons.link, size: 18),
        label: Text(l10n.copyDirectLink),
        onPressed: _busy ? null : _copyDirectLink,
      ),
    ];
  }

  Future<void> _copyDirectLink() async {
    final ok = await showAppConfirm(
      context: context,
      title: l10n.copyDirectLink,
      content: l10n.directLinkConfirm,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      final link = await FileApi.createDirectLink(widget.uri);
      await Clipboard.setData(ClipboardData(text: link));
      SmartDialog.showToast(l10n.linkCopied(link));
    } catch (e) {
      // 用户组无权限时服务端只回 40007，不带 msg
      SmartDialog.showToast(e is BusinessException &&
              e.code == 40007 &&
              (e.message ?? '').isEmpty
          ? l10n.directLinkNotAllowed
          : errorText(e, l10n.requestFailed));
    }
    if (mounted) setState(() => _busy = false);
  }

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
            style: _touchTarget,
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
