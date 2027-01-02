import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';

import 'package:cloudpavilion/api/FileApi.dart';
import 'package:cloudpavilion/config/AppTheme.dart';
import 'package:cloudpavilion/config/AppWidgets.dart';
import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/page/tools/FolderPicker.dart';
import 'package:cloudpavilion/util/PhotoBackup.dart';

/// 照片备份设置（Android / iOS）
class PhotoBackupPage extends StatefulWidget {
  const PhotoBackupPage({super.key});

  @override
  State<PhotoBackupPage> createState() => _PhotoBackupPageState();
}

class _PhotoBackupPageState extends State<PhotoBackupPage> {
  bool _loading = true;
  bool _enabled = false;
  bool _denied = false;
  List<AssetPathEntity> _albums = [];
  Set<String> _selected = {};
  String _dest = '${FileApi.myRootUri}/Backup';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final config = await PhotoBackup.config();
    final permission = await PhotoManager.requestPermissionExtend();
    final albums = permission.hasAccess
        ? (await PhotoManager.getAssetPathList(type: RequestType.common))
            .where((a) => !a.isAll)
            .toList()
        : <AssetPathEntity>[];
    if (!mounted) return;
    setState(() {
      _loading = false;
      _denied = !permission.hasAccess;
      _albums = albums;
      _enabled = config != null;
      if (config != null) {
        _selected = config.albums;
        _dest = config.dest;
      }
    });
  }

  Future<void> _apply() => PhotoBackup.save(
      _enabled ? (albums: _selected, dest: _dest) : null);

  Future<void> _pickDest() async {
    final result = await FolderPicker.pick(context,
        startUri: FileApi.myRootUri,
        allowCopy: false,
        title: l10n.backupDestination,
        confirmLabel: l10n.chooseThisFolder);
    if (result == null || !mounted) return;
    setState(() => _dest = result.uri);
    await _apply();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
          title: Text(l10n.photoBackup), backgroundColor: AppColors.bg),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _denied
              ? EmptyState(
                  icon: Icons.no_photography_outlined,
                  title: l10n.permissionRequired,
                  subtitle: l10n.backupPermissionHint,
                  actionLabel: l10n.grantPermission,
                  onAction: () async {
                    await PhotoManager.openSetting();
                  },
                )
              : ListView(
                  children: [
                    SwitchListTile(
                      title: Text(l10n.photoBackup),
                      subtitle: Text(PhotoBackup.runsInBackground
                          ? l10n.backupHint
                          : '${l10n.backupHint} ${l10n.backupForegroundOnly}'),
                      value: _enabled,
                      onChanged: _selected.isEmpty
                          ? null
                          : (v) {
                              setState(() => _enabled = v);
                              _apply();
                            },
                    ),
                    ListTile(
                      leading: const Icon(Icons.folder_outlined),
                      title: Text(l10n.backupDestination),
                      subtitle: Text(Uri.decodeComponent(
                          _dest.replaceFirst('cloudreve://my', ''))),
                      onTap: _pickDest,
                    ),
                    ValueListenableBuilder(
                      valueListenable: PhotoBackup.status,
                      builder: (context, status, _) => ListTile(
                        leading: status.running
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2))
                            : const Icon(Icons.cloud_upload_outlined),
                        title: Text(l10n.backupUploaded(status.uploaded)),
                        subtitle:
                            status.error == null ? null : Text(status.error!),
                        trailing: TextButton(
                          onPressed: _enabled && !status.running
                              ? PhotoBackup.run
                              : null,
                          child: Text(l10n.backupNow),
                        ),
                      ),
                    ),
                    const Divider(),
                    for (final album in _albums)
                      CheckboxListTile(
                        title: Text(album.name),
                        value: _selected.contains(album.id),
                        onChanged: (v) {
                          setState(() {
                            _selected = {..._selected};
                            v == true
                                ? _selected.add(album.id)
                                : _selected.remove(album.id);
                            if (_selected.isEmpty) _enabled = false;
                          });
                          _apply();
                        },
                      ),
                  ],
                ),
    );
  }
}
