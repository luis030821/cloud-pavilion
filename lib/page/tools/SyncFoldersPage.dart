import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cloudpavilion/config/AppTheme.dart';
import 'package:cloudpavilion/config/AppWidgets.dart';
import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/util/ErrorText.dart';
import 'package:cloudpavilion/util/SyncManager.dart';

/// 选择本地文件夹并加入同步
Future<void> pickSyncFolder(BuildContext context) async {
  try {
    final path = await FilePicker.platform.getDirectoryPath();
    if (path == null) return;
    await SyncManager.instance.addFolder(path);
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        appSnack(l10n.syncAddFailed(errorText(e, l10n.unknownError))));
  }
}

/// 同步文件夹管理页（仅电脑端）
class SyncFoldersPage extends StatefulWidget {
  const SyncFoldersPage({super.key});

  @override
  State<SyncFoldersPage> createState() => _SyncFoldersPageState();
}

class _SyncFoldersPageState extends State<SyncFoldersPage> {
  final _manager = SyncManager.instance;

  Future<void> _remove(SyncFolder folder) async {
    final ok = await showAppConfirm(
      context: context,
      title: l10n.syncStop,
      content: l10n.syncStopConfirm(folder.localPath),
      confirmText: l10n.syncStop,
      danger: true,
    );
    if (ok) await _manager.removeFolder(folder);
  }

  Future<void> _confirmDeletes(SyncFolder folder) async {
    // 先取当前清单：弹窗打开期间清单变化时，新增的删除不在授权之内
    final plan = folder.pendingDeletes;
    if (plan == null) return;
    final ok = await showAppConfirm(
      context: context,
      title: l10n.syncDeleteFiles,
      content: l10n.syncDeleteConfirm(plan.length, folder.localPath),
      confirmText: l10n.syncDeleteFiles,
      danger: true,
    );
    if (ok) await _manager.confirmDeletes(folder, plan);
  }

  Future<void> _editExclude(SyncFolder folder) async {
    final text = await showAppInput(
      context: context,
      title: l10n.syncExclude,
      label: l10n.syncExcludeHint,
      hint: 'node_modules, .git',
      initial: folder.exclude.join(', '),
    );
    if (text == null || !mounted) return;
    final names = {
      for (final n in text.split(RegExp('[,，]')))
        if (n.trim().isNotEmpty) n.trim()
    };
    if (names.any((n) => n.contains(RegExp(r'[/\\]')))) {
      ScaffoldMessenger.of(context)
          .showSnackBar(appSnack(l10n.syncExcludeInvalid));
      return;
    }
    await _manager.setExclude(folder, names.toList());
  }

  String _status(SyncFolder f) {
    if (f.syncing) {
      return f.total == 0
          ? l10n.syncChecking
          : l10n.syncProgress(f.done, f.total);
    }
    if (f.error != null) return f.error!;
    final at = f.lastSync;
    return at == null
        ? l10n.syncPending
        : l10n.syncUpToDate(DateFormat.Hm().format(at));
  }

  @override
  Widget build(BuildContext context) {
    // 订阅主题：深浅色切换时重建页面
    Theme.of(context);
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: pagePad),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageHeader(
              title: l10n.syncFolders,
              secondary: true,
              leading: IconTile(
                icon: Icons.arrow_back_ios_new,
                filled: false,
                compact: true,
                onTap: () => Navigator.pop(context),
              ),
              actions: [
                Tooltip(
                  message: l10n.syncNow,
                  child: IconTile(icon: Icons.sync, onTap: _manager.syncNow),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(l10n.syncAddFolder),
                  onPressed: () => pickSyncFolder(context),
                ),
              ],
            ),
            Text(l10n.syncFoldersHint,
                style: TextStyle(fontSize: 12.5, color: AppColors.ink3)),
            const SizedBox(height: 12),
            Expanded(
              child: ListenableBuilder(
                listenable: _manager,
                builder: (context, _) => _manager.folders.isEmpty
                    ? EmptyState(
                        icon: Icons.folder_outlined,
                        title: l10n.computerEmpty,
                        actionLabel: l10n.syncAddFolder,
                        onAction: () => pickSyncFolder(context),
                      )
                    : ListView(
                        children: [for (final f in _manager.folders) _row(f)],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(SyncFolder f) {
    final pending = f.pendingDeletes;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
          pending == null ? Icons.folder_outlined : Icons.warning_amber_rounded,
          color: pending == null ? AppColors.primary : AppColors.danger),
      title: Text(f.localPath, style: TextStyle(color: AppColors.ink)),
      subtitle: pending != null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.syncPaused(pending.length),
                    style: const TextStyle(color: AppColors.danger)),
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton(
                      onPressed: () => _confirmDeletes(f),
                      child: Text(l10n.syncDeleteFiles),
                    ),
                    TextButton(
                      onPressed: () => _remove(f),
                      child: Text(l10n.syncStop),
                    ),
                  ],
                ),
              ],
            )
          : Text(
              _status(f),
              style: TextStyle(
                  color: f.error != null && !f.syncing
                      ? AppColors.danger
                      : AppColors.ink3),
            ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: l10n.syncExclude,
            icon: Icon(Icons.filter_alt_outlined,
                size: 20,
                color: f.exclude.isEmpty ? AppColors.ink3 : AppColors.primary),
            onPressed: () => _editExclude(f),
          ),
          IconButton(
            tooltip: l10n.syncStop,
            icon: Icon(Icons.close, size: 20, color: AppColors.ink3),
            onPressed: () => _remove(f),
          ),
        ],
      ),
    );
  }
}
