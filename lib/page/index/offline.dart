import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:cloudpavilion/config/AppTheme.dart';
import 'package:cloudpavilion/config/AppWidgets.dart';
import 'package:cloudpavilion/config/Responsive.dart';
import 'package:cloudpavilion/model/FileItemModel.dart';
import 'package:cloudpavilion/util/DownloadManager.dart';
import 'package:cloudpavilion/util/ExternalOpener.dart';
import 'package:cloudpavilion/l10n/l10n.dart';

/// 文件菜单里的「离线可用 / 删除离线副本」；选中项都已离线时为删除
MenuAction offlineAction(List<FileItemModel> items, VoidCallback done) {
  final files = items.where((e) => !e.isDir).toList();
  final remove =
      files.isNotEmpty && files.every((e) => offlineIds.contains(e.id));
  return (
    icon: remove ? Icons.cloud_off_outlined : Icons.offline_pin_outlined,
    label: remove ? l10n.offlineRemove : l10n.offlineKeep,
    danger: false,
    onTap: () async {
      done();
      if (remove) {
        for (final f in files) {
          await _remove(f.id);
        }
        return;
      }
      if (files.length < items.length) {
        SmartDialog.showToast(l10n.offlineFoldersIgnored);
      }
      if (files.isEmpty) return;
      if (files.length == items.length) {
        SmartDialog.showToast(l10n.offlineDownloading);
      }
      try {
        final failed = await keepOffline(files);
        SmartDialog.showToast(
            failed == 0 ? l10n.offlineReady : l10n.offlinePending);
      } catch (_) {
        SmartDialog.showToast(l10n.offlinePending);
      }
    },
  );
}

Future<void> _remove(String id) async {
  if (!await removeOffline(id)) {
    SmartDialog.showToast(l10n.offlineKeptEdits);
  }
}

/// 当前账号的离线文件列表：只读本地，断网可用
class OfflinePage extends StatefulWidget {
  const OfflinePage({super.key});

  @override
  State<OfflinePage> createState() => _OfflinePageState();
}

class _OfflinePageState extends State<OfflinePage> {
  List<OfflineFile>? _files;

  @override
  void initState() {
    super.initState();
    offlineChanged.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    offlineChanged.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final files = await offlineFiles();
    if (mounted) setState(() => _files = files);
  }

  static const _imageExts = {'png', 'jpg', 'jpeg', 'gif', 'webp', 'bmp'};
  static const _textExts = {'txt', 'md', 'json', 'log', 'csv', 'xml', 'yaml', 'yml'};

  /// 图片 / PDF / 小文本在应用内打开，其余交给系统应用
  Future<void> _open(OfflineFile f) async {
    try {
      if (!await f.file.exists()) {
        SmartDialog.showToast(l10n.offlineNotDownloaded);
        return;
      }
      final ext = f.name.split('.').last.toLowerCase();
      Widget? view;
      if (_imageExts.contains(ext)) {
        view = InteractiveViewer(
            maxScale: 5, child: Center(child: Image.file(f.file)));
      } else if (ext == 'pdf') {
        view = PdfViewer.file(f.file.path);
      } else if (_textExts.contains(ext) && f.size < 1024 * 1024) {
        final text =
            utf8.decode(await f.file.readAsBytes(), allowMalformed: true);
        view = SingleChildScrollView(
            padding: const EdgeInsets.all(pagePad),
            child: SelectableText(text,
                style: TextStyle(fontSize: 15, color: AppColors.ink)));
      }
      if (!mounted) return;
      if (view != null) {
        openPage(
            context,
            Scaffold(
                backgroundColor: AppColors.bg,
                appBar: AppBar(title: Text(f.name)),
                body: view));
      } else if (DownloadManager.instance.canOpen) {
        await openLocalFile(f.file);
      } else {
        SmartDialog.showToast(l10n.offlineCannotOpen);
      }
    } catch (_) {
      SmartDialog.showToast(l10n.openFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final files = _files;
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(title: Text(l10n.offlineTitle)),
      body: files == null
          ? const Center(child: CircularProgressIndicator())
          : files.isEmpty
              ? EmptyState(
                  icon: Icons.offline_pin_outlined,
                  title: l10n.offlineEmpty,
                  subtitle: l10n.offlineEmptyHint)
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: pagePad),
                  itemCount: files.length,
                  itemBuilder: (context, i) {
                    final f = files[i];
                    return FileRow(
                      type: 0,
                      name: f.name,
                      meta: [
                        formatBytes(f.size),
                        if (f.gone) l10n.offlineGone,
                        if (!f.file.existsSync()) l10n.offlineNotDownloaded,
                      ].join(' · '),
                      leading: FileTile(type: 0, name: f.name),
                      onTap: () => _open(f),
                      trailing: IconButton(
                        tooltip: l10n.offlineRemove,
                        icon: Icon(Icons.delete_outline, color: AppColors.ink2),
                        onPressed: () => _remove(f.id),
                      ),
                    );
                  },
                ),
    );
  }
}
