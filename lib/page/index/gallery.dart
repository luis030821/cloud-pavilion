import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:video_player/video_player.dart';

import 'package:cloudpavilion/config/AppTheme.dart';
import 'package:cloudpavilion/config/AppWidgets.dart';
import 'package:cloudpavilion/config/Responsive.dart';
import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/page/tools/PhotoBackupPage.dart';
import 'package:cloudpavilion/util/PhotoBackup.dart';

/// 手机本地相册（Android / iOS）：顶部备份状态，下面是照片和视频
class GalleryPage extends StatefulWidget {
  const GalleryPage({super.key});

  @override
  State<GalleryPage> createState() => _GalleryPageState();
}

class _GalleryPageState extends State<GalleryPage>
    with AutomaticKeepAliveClientMixin {
  static const _pageSize = 120;

  late final AppLifecycleListener _lifecycle;
  final List<AssetEntity> _assets = [];
  AssetPathEntity? _all;
  BackupConfig? _backup;
  bool _loading = true;
  bool _denied = false;
  bool _hasMore = false;
  bool _loadingMore = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    // 从系统设置授权或拍了新照片后回到应用
    _lifecycle = AppLifecycleListener(onResume: _load);
    _load();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    await _loadBackup();
    final permission = await PhotoManager.requestPermissionExtend();
    AssetPathEntity? all;
    var first = <AssetEntity>[];
    if (permission.hasAccess) {
      final paths = await PhotoManager.getAssetPathList(
        type: RequestType.common,
        onlyAll: true,
        filterOption: FilterOptionGroup(orders: [
          const OrderOption(type: OrderOptionType.createDate, asc: false),
        ]),
      );
      all = paths.firstOrNull;
      // 刷新时保留已滚动到的数量
      final size = _assets.length > _pageSize ? _assets.length : _pageSize;
      first = await all?.getAssetListRange(start: 0, end: size) ?? [];
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _denied = !permission.hasAccess;
      _all = all;
      _hasMore = first.length >= _pageSize;
      _assets
        ..clear()
        ..addAll(first);
    });
  }

  Future<void> _loadBackup() async {
    final config = await PhotoBackup.config();
    if (mounted) setState(() => _backup = config);
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore) return;
    _loadingMore = true;
    final next = await _all!.getAssetListRange(
        start: _assets.length, end: _assets.length + _pageSize);
    _loadingMore = false;
    if (!mounted) return;
    setState(() {
      _assets.addAll(next);
      _hasMore = next.length == _pageSize;
    });
  }

  Future<void> _openBackup() async {
    await openPage(context, const PhotoBackupPage(), maxWidth: 720);
    await _loadBackup();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    Theme.of(context);
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: pagePad),
            child: PageHeader(title: l10n.tabGallery),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(pagePad, 0, pagePad, 10),
            child: _buildBackupCard(),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _denied
                    ? EmptyState(
                        icon: Icons.no_photography_outlined,
                        title: l10n.permissionRequired,
                        subtitle: l10n.backupPermissionHint,
                        actionLabel: l10n.grantPermission,
                        onAction: PhotoManager.openSetting,
                      )
                    : RefreshIndicator(onRefresh: _load, child: _buildGrid()),
          ),
        ],
      ),
    );
  }

  Widget _buildBackupCard() {
    final config = _backup;
    return Card(
      margin: EdgeInsets.zero,
      color: AppColors.surface,
      child: ValueListenableBuilder(
        valueListenable: PhotoBackup.status,
        builder: (context, status, _) => ListTile(
          leading: status.running
              ? const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : Icon(
                  config == null
                      ? Icons.cloud_off_outlined
                      : Icons.cloud_done_outlined,
                  color: AppColors.primary),
          title: Text(l10n.photoBackup),
          subtitle: Text([
            config == null
                ? l10n.backupOff
                : l10n.backupOn(
                    config.albums.length,
                    Uri.decodeComponent(
                        config.dest.replaceFirst('cloudreve://my', ''))),
            if (status.running || status.uploaded > 0)
              l10n.backupUploaded(status.uploaded),
            if (status.error != null) status.error!,
          ].join('\n')),
          trailing: config == null
              ? const Icon(Icons.chevron_right)
              : IconButton(
                  tooltip: l10n.backupNow,
                  icon: const Icon(Icons.cloud_upload_outlined),
                  onPressed: status.running ? null : PhotoBackup.run,
                ),
          onTap: _openBackup,
        ),
      ),
    );
  }

  Widget _buildGrid() {
    if (_assets.isEmpty) {
      return ListView(children: [
        EmptyState(
            icon: Icons.photo_library_outlined, title: l10n.galleryEmpty),
      ]);
    }
    return GridView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(2),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 130, mainAxisSpacing: 2, crossAxisSpacing: 2),
      itemCount: _assets.length,
      itemBuilder: (context, i) {
        if (i >= _assets.length - 30) _loadMore();
        final asset = _assets[i];
        return Semantics(
          key: ValueKey(asset.id),
          button: true,
          label: DateFormat.yMMMd(Localizations.localeOf(context).toString())
              .format(asset.createDateTime),
          child: GestureDetector(
            onTap: () => Navigator.of(context, rootNavigator: true).push(
                MaterialPageRoute<void>(
                    builder: (_) => _Viewer(List.of(_assets), i))),
            child: Stack(fit: StackFit.expand, children: [
              _AssetImage(asset, size: 300, fit: BoxFit.cover),
              if (asset.type == AssetType.video)
                const Align(
                  alignment: Alignment.bottomRight,
                  child: Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(Icons.play_circle_fill,
                        color: Colors.white, size: 22),
                  ),
                ),
            ]),
          ),
        );
      },
    );
  }
}

/// 系统生成的缩略图：HEIC 等格式也能显示
class _AssetImage extends StatefulWidget {
  final AssetEntity asset;
  final int size;
  final BoxFit fit;

  const _AssetImage(this.asset, {required this.size, required this.fit});

  @override
  State<_AssetImage> createState() => _AssetImageState();
}

class _AssetImageState extends State<_AssetImage> {
  late final _data =
      widget.asset.thumbnailDataWithSize(ThumbnailSize.square(widget.size));

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _data,
        builder: (context, snapshot) {
          final data = snapshot.data;
          if (data != null) {
            return Image.memory(data, fit: widget.fit, gaplessPlayback: true);
          }
          return snapshot.connectionState == ConnectionState.done
              ? const Icon(Icons.broken_image_outlined)
              : ColoredBox(color: AppColors.line);
        },
      );
}

/// 全屏查看：左右滑动切换，照片可缩放，视频点按播放
class _Viewer extends StatefulWidget {
  final List<AssetEntity> assets;
  final int initial;

  const _Viewer(this.assets, this.initial);

  @override
  State<_Viewer> createState() => _ViewerState();
}

class _ViewerState extends State<_Viewer> {
  late final _controller = PageController(initialPage: widget.initial);
  late int _index = widget.initial;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toString();
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(
          DateFormat.yMMMd(locale)
              .add_Hm()
              .format(widget.assets[_index].createDateTime),
          style: const TextStyle(color: Colors.white, fontSize: 16),
        ),
      ),
      body: PageView.builder(
        controller: _controller,
        onPageChanged: (i) => setState(() => _index = i),
        itemCount: widget.assets.length,
        itemBuilder: (context, i) {
          final asset = widget.assets[i];
          return asset.type == AssetType.video
              ? _Video(asset, key: ValueKey(asset.id))
              // shortcut: 最长边按 3072px 解码，超大照片放大后不是原图清晰度
              : InteractiveViewer(
                  key: ValueKey(asset.id),
                  maxScale: 5,
                  child: Center(
                      child:
                          _AssetImage(asset, size: 3072, fit: BoxFit.contain)),
                );
        },
      ),
    );
  }
}

class _Video extends StatefulWidget {
  final AssetEntity asset;

  const _Video(this.asset, {super.key});

  @override
  State<_Video> createState() => _VideoState();
}

class _VideoState extends State<_Video> {
  VideoPlayerController? _controller;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    VideoPlayerController? c;
    try {
      c = VideoPlayerController.file((await widget.asset.file)!);
      await c.initialize();
      if (!mounted) return await c.dispose();
      setState(() => _controller = c);
      await c.play();
    } catch (_) {
      c?.dispose();
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    if (_failed) {
      return const Center(
          child:
              Icon(Icons.videocam_off_outlined, color: Colors.white, size: 48));
    }
    if (c == null) return const Center(child: CircularProgressIndicator());
    return GestureDetector(
      onTap: () => c.value.isPlaying ? c.pause() : c.play(),
      child: Stack(alignment: Alignment.center, children: [
        AspectRatio(aspectRatio: c.value.aspectRatio, child: VideoPlayer(c)),
        ValueListenableBuilder(
          valueListenable: c,
          builder: (context, value, _) => value.isPlaying
              ? const SizedBox.shrink()
              : const Icon(Icons.play_circle_fill,
                  color: Colors.white70, size: 72),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 24,
          child:
              SafeArea(child: VideoProgressIndicator(c, allowScrubbing: true)),
        ),
      ]),
    );
  }
}
