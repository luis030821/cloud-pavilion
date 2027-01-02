import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';

import 'package:cloudpavilion/config/AppTheme.dart';
import 'package:cloudpavilion/config/AppWidgets.dart';
import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/util/PhotoBackup.dart';

final _thumbs = <String, Future<Uint8List?>>{};
// 已取到的字节：重建时第一帧就能画出来，不闪白
final _bytes = <String, Uint8List>{};

String _key(AssetEntity asset, int size) =>
    '${asset.id}|${asset.modifiedDateSecond}|$size';

Future<Uint8List?> _thumb(AssetEntity asset, int size) {
  final key = _key(asset, size);
  final cached = _thumbs.remove(key);
  // 最近使用的排在末尾，超出上限丢弃最旧的
  if (_thumbs.length >= 400) {
    _bytes.remove(_thumbs.keys.first);
    _thumbs.remove(_thumbs.keys.first);
  }
  return _thumbs[key] = cached ??
      asset.thumbnailDataWithSize(ThumbnailSize.square(size)).then((data) {
        if (data != null && _thumbs.containsKey(key)) _bytes[key] = data;
        return data;
      });
}

/// 系统生成的缩略图：HEIC 等格式也能显示。
/// [placeholder] 尺寸垫在下面，清晰图解码后淡入覆盖
class AssetImageView extends StatefulWidget {
  final AssetEntity asset;
  final int size;
  final BoxFit fit;
  final int? placeholder;

  const AssetImageView(this.asset,
      {super.key, required this.size, required this.fit, this.placeholder});

  @override
  State<AssetImageView> createState() => _AssetImageViewState();
}

class _AssetImageViewState extends State<AssetImageView> {
  late Future<Uint8List?> _data = _thumb(widget.asset, widget.size);

  @override
  void didUpdateWidget(AssetImageView old) {
    super.didUpdateWidget(old);
    _data = _thumb(widget.asset, widget.size);
  }

  @override
  Widget build(BuildContext context) {
    final image = FutureBuilder(
      future: _data,
      // 换层级时用已有的 300 缩略图顶上
      initialData: _bytes[_key(widget.asset, widget.size)] ??
          _bytes[_key(widget.asset, 300)],
      builder: (context, snapshot) {
        final data = snapshot.data;
        if (data != null) {
          return Image.memory(
            data,
            fit: widget.fit,
            gaplessPlayback: true,
            frameBuilder: (_, child, frame, sync) => sync
                ? child
                : AnimatedOpacity(
                    opacity: frame == null ? 0 : 1,
                    duration: const Duration(milliseconds: 180),
                    child: child),
          );
        }
        return snapshot.connectionState == ConnectionState.done
            ? const Icon(Icons.broken_image_outlined)
            : const SizedBox.expand();
      },
    );
    if (widget.placeholder == null) return image;
    return Stack(fit: StackFit.expand, children: [
      AssetImageView(widget.asset, size: widget.placeholder!, fit: widget.fit),
      image,
    ]);
  }
}

/// Hero 的目标区域按照片比例确定；飞行中用裁剪缩略图，从方格平滑展开
Widget _hero(Object tag, AssetEntity asset, Widget child) {
  final width = asset.orientatedWidth, height = asset.orientatedHeight;
  return AspectRatio(
    aspectRatio: width > 0 && height > 0 ? width / height : 1,
    child: Hero(
      tag: tag,
      flightShuttleBuilder: (_, __, ___, ____, _____) =>
          AssetImageView(asset, size: 300, fit: BoxFit.cover),
      child: child,
    ),
  );
}

void _toast(BuildContext context, String message) {
  if (context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}

Future<void> shareAssets(BuildContext context, List<AssetEntity> assets) async {
  // iPad 的分享弹窗需要锚点
  final box = context.findRenderObject() as RenderBox?;
  final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  try {
    final files = <XFile>[];
    for (final asset in assets) {
      final file = await asset.file;
      if (file != null) files.add(XFile(file.path));
    }
    if (files.isEmpty) throw StateError('no files');
    await SharePlus.instance
        .share(ShareParams(files: files, sharePositionOrigin: origin));
  } catch (_) {
    if (context.mounted) _toast(context, l10n.galleryActionFailed);
  }
}

Future<void> backupAssets(
    BuildContext context, List<AssetEntity> assets) async {
  final error = await PhotoBackup.backupNow(
      [for (final a in assets) PhotoBackup.itemOf(a)]);
  if (context.mounted) {
    _toast(context,
        error ?? l10n.backupUploaded(PhotoBackup.status.value.uploaded));
  }
}

/// 删除手机上的原件；返回实际删除的 id
Future<Set<String>> deleteAssets(
    BuildContext context, List<AssetEntity> assets) async {
  final done = await PhotoBackup.backedUp();
  final missing = assets.where((a) => !done.contains(a.id)).length;
  if (!context.mounted) return {};
  final ok = await showAppConfirm(
    context: context,
    title: l10n.galleryDelete,
    content: [
      l10n.galleryDeleteBody(assets.length),
      if (missing > 0) l10n.galleryNotBackedUp(missing),
    ].join('\n\n'),
    confirmText: l10n.galleryDelete,
    danger: true,
  );
  if (!ok) return {};
  try {
    return {
      ...await PhotoManager.editor.deleteWithIds([for (final a in assets) a.id])
    };
  } catch (_) {
    if (context.mounted) _toast(context, l10n.galleryActionFailed);
    return {};
  }
}

/// 全屏查看：左右切换，下滑关闭，上滑看详情，单击显隐控件
class GalleryViewer extends StatefulWidget {
  final List<AssetEntity> assets;
  final int initial;
  final ValueChanged<Set<String>> onDeleted;

  /// 区分同时存在的多个相册页，Hero 只在自己的网格与查看器间飞行
  final Object owner;

  const GalleryViewer(this.assets, this.initial,
      {super.key, required this.owner, required this.onDeleted});

  /// 透明路由：下滑时能看到下面的网格
  static Route<void> route(GalleryViewer viewer) => PageRouteBuilder<void>(
        opaque: false,
        transitionDuration: const Duration(milliseconds: 260),
        reverseTransitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (_, __, ___) => viewer,
        transitionsBuilder: (_, animation, __, child) => FadeTransition(
            opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
            child: child),
      );

  @override
  State<GalleryViewer> createState() => _GalleryViewerState();
}

class _GalleryViewerState extends State<GalleryViewer>
    with TickerProviderStateMixin {
  // 详情面板展开程度 0..1，跟随手指
  late final _panel = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 250));
  // 下滑关闭被取消后弹回原位
  late final _back = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 200));
  double _backFrom = 0;
  double _panelHeight = 300;

  late final List<AssetEntity> _assets = List.of(widget.assets);
  late final _controller = PageController(initialPage: widget.initial);
  late int _index = widget.initial;
  bool _chrome = true;
  bool _zoomed = false;
  int _pointers = 0;
  double _drag = 0;

  AssetEntity get _current => _assets[_index];

  @override
  void initState() {
    super.initState();
    _back.addListener(() => setState(
        () => _drag = _backFrom * (1 - Curves.easeOut.transform(_back.value))));
  }

  @override
  void dispose() {
    _panel.dispose();
    _back.dispose();
    _controller.dispose();
    super.dispose();
  }

  /// 上滑展开详情；下滑先收起详情，收起后再下滑才关闭查看器
  void _dragUpdate(DragUpdateDetails details) {
    final dy = details.delta.dy;
    if (_drag == 0 && (_panel.value > 0 || dy < 0)) {
      _panel.value -= dy / _panelHeight;
    } else {
      _back.stop();
      setState(() => _drag = (_drag + dy).clamp(0, double.infinity));
    }
  }

  void _settlePanel(bool open) =>
      _panel.animateTo(open ? 1 : 0, curve: Curves.easeOutCubic);

  void _dragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (_drag == 0) {
      _settlePanel(velocity < -300 || (velocity < 300 && _panel.value > 0.4));
    } else if (_drag > 120 || velocity > 700) {
      Navigator.pop(context);
    } else {
      _backFrom = _drag;
      _back.forward(from: 0);
    }
  }

  Future<void> _delete() async {
    final deleted = await deleteAssets(context, [_current]);
    if (deleted.isEmpty || !mounted) return;
    widget.onDeleted(deleted);
    setState(() {
      _assets.removeWhere((a) => deleted.contains(a.id));
      if (_index >= _assets.length) _index = _assets.length - 1;
      _zoomed = false;
    });
    if (_assets.isEmpty) Navigator.pop(context);
  }

  Widget _action(IconData icon, String tooltip, VoidCallback onPressed) =>
      IconButton(
          tooltip: tooltip,
          color: Colors.white,
          icon: Icon(icon),
          onPressed: onPressed);

  @override
  Widget build(BuildContext context) {
    if (_assets.isEmpty) return const ColoredBox(color: Colors.black);
    final locale = Localizations.localeOf(context).toString();
    final canDrag = !_zoomed && _pointers < 2;
    final fade = (1 - _drag.clamp(0, 300) / 300).toDouble();
    _panelHeight = MediaQuery.sizeOf(context).height * 0.4;
    final viewer = Scaffold(
      backgroundColor: Colors.black.withValues(alpha: fade),
      body: Stack(children: [
        AnimatedBuilder(
          animation: _panel,
          // 面板展开时照片上移让位
          builder: (context, child) => Positioned.fill(
              bottom: _panel.value * _panelHeight, child: child!),
          child: Listener(
            onPointerDown: (_) => setState(() => _pointers++),
            onPointerUp: (_) => setState(() => _pointers--),
            onPointerCancel: (_) => setState(() => _pointers--),
            child: GestureDetector(
              onTap: () => setState(() => _chrome = !_chrome),
              onVerticalDragUpdate: canDrag ? _dragUpdate : null,
              onVerticalDragEnd: canDrag ? _dragEnd : null,
              child: Transform.translate(
                offset: Offset(0, _drag),
                child: Transform.scale(
                  // 下滑时照片随之缩小
                  scale: 1 - _drag.clamp(0, 400) / 1600,
                  child: PageView.builder(
                    controller: _controller,
                    physics:
                        _zoomed ? const NeverScrollableScrollPhysics() : null,
                    onPageChanged: (i) => setState(() {
                      _index = i;
                      _zoomed = false;
                    }),
                    itemCount: _assets.length,
                    itemBuilder: (context, i) {
                      final asset = _assets[i];
                      return asset.type == AssetType.video
                          ? _Video(asset,
                              tag: (widget.owner, asset.id),
                              controls: _chrome,
                              key: ValueKey(asset.id))
                          : _Photo(asset,
                              tag: (widget.owner, asset.id),
                              key: ValueKey(asset.id), onZoom: (z) {
                              if (z != _zoomed) setState(() => _zoomed = z);
                            });
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: _panelHeight,
          child: SlideTransition(
            position: _panel
                .drive(Tween(begin: const Offset(0, 1), end: Offset.zero)),
            child: GestureDetector(
              onVerticalDragUpdate: _dragUpdate,
              onVerticalDragEnd: _dragEnd,
              // 收起时不读取文件信息
              child: AnimatedBuilder(
                animation: _panel,
                builder: (context, _) => _panel.value == 0
                    ? const SizedBox.shrink()
                    : _Details(_current, key: ValueKey(_current.id)),
              ),
            ),
          ),
        ),
        if (_chrome && _drag == 0) ...[
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: AppBar(
              backgroundColor: Colors.black54,
              foregroundColor: Colors.white,
              title: Text(
                DateFormat.yMMMd(locale)
                    .add_Hm()
                    .format(_current.createDateTime),
                style: const TextStyle(color: Colors.white, fontSize: 16),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: AnimatedBuilder(
              animation: _panel,
              builder: (context, child) =>
                  _panel.value > 0 ? const SizedBox.shrink() : child!,
              child: ColoredBox(
                color: Colors.black54,
                child: SafeArea(
                  top: false,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      Builder(
                          builder: (context) => _action(
                              Icons.share_outlined,
                              l10n.galleryShare,
                              () => shareAssets(context, [_current]))),
                      _action(Icons.cloud_upload_outlined, l10n.backupNow,
                          () => backupAssets(context, [_current])),
                      _action(Icons.info_outline, l10n.galleryDetails,
                          () => _settlePanel(true)),
                      _action(
                          Icons.delete_outline, l10n.galleryDelete, _delete),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ]),
    );
    // 返回键先收起详情
    return AnimatedBuilder(
      animation: _panel,
      builder: (context, child) => PopScope(
        canPop: _panel.value == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _settlePanel(false);
        },
        child: child!,
      ),
      child: viewer,
    );
  }
}

class _Details extends StatefulWidget {
  final AssetEntity asset;

  const _Details(this.asset, {super.key});

  @override
  State<_Details> createState() => _DetailsState();
}

class _DetailsState extends State<_Details> {
  String? _name;
  int? _size;
  bool? _backed;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final name = await widget.asset.titleAsync;
      final size = await (await widget.asset.file)?.length();
      final backed = (await PhotoBackup.backedUp()).contains(widget.asset.id);
      if (!mounted) return;
      setState(() {
        _name = name;
        _size = size;
        _backed = backed;
      });
    } catch (_) {
      // 读不到文件信息时仍显示日期与尺寸
    }
  }

  @override
  Widget build(BuildContext context) {
    final asset = widget.asset;
    final locale = Localizations.localeOf(context).toString();
    return Material(
      color: AppColors.surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      // 大字号时裁掉而不是溢出；手势交给外层
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: 12),
        child: Column(children: [
          ListTile(
            leading: const Icon(Icons.event_outlined),
            title: Text(DateFormat.yMMMMEEEEd(locale)
                .add_Hm()
                .format(asset.createDateTime)),
          ),
          ListTile(
            leading: const Icon(Icons.insert_drive_file_outlined),
            title: Text(_name ?? ''),
            subtitle: Text([
              '${asset.width} × ${asset.height}',
              if (_size != null)
                '${NumberFormat('0.0', locale).format(_size! / 1048576)} MB',
              if (asset.type == AssetType.video)
                asset.videoDuration.toString().split('.').first,
            ].join(' · ')),
          ),
          if (_backed != null)
            ListTile(
              leading: Icon(_backed!
                  ? Icons.cloud_done_outlined
                  : Icons.cloud_off_outlined),
              title: Text(_backed! ? l10n.backedUp : l10n.notBackedUp),
            ),
        ]),
      ),
    );
  }
}

class _Photo extends StatefulWidget {
  final AssetEntity asset;
  final ValueChanged<bool> onZoom;

  final Object tag;

  const _Photo(this.asset,
      {super.key, required this.tag, required this.onZoom});

  @override
  State<_Photo> createState() => _PhotoState();
}

class _PhotoState extends State<_Photo> {
  final _transform = TransformationController();
  bool _zoomed = false;

  @override
  void initState() {
    super.initState();
    _transform.addListener(() {
      final zoomed = _transform.value.getMaxScaleOnAxis() > 1.01;
      if (zoomed == _zoomed) return;
      setState(() => _zoomed = zoomed);
      widget.onZoom(zoomed);
    });
  }

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => InteractiveViewer(
        transformationController: _transform,
        panEnabled: _zoomed,
        maxScale: 5,
        child: Center(
          // shortcut: 最长边按 3072px 解码，超大照片放大后不是原图清晰度
          child: _hero(
              widget.tag,
              widget.asset,
              AssetImageView(widget.asset,
                  size: 3072, fit: BoxFit.contain, placeholder: 300)),
        ),
      );
}

class _Video extends StatefulWidget {
  final AssetEntity asset;
  final bool controls;

  final Object tag;

  const _Video(this.asset,
      {super.key, required this.tag, required this.controls});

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
      unawaited(c?.dispose());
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
    if (c == null) {
      return Center(
        child: _hero(widget.tag, widget.asset,
            AssetImageView(widget.asset, size: 300, fit: BoxFit.contain)),
      );
    }
    return Stack(alignment: Alignment.center, children: [
      Center(
        child: AspectRatio(
            aspectRatio: c.value.aspectRatio, child: VideoPlayer(c)),
      ),
      ValueListenableBuilder(
        valueListenable: c,
        builder: (context, value, _) => widget.controls || !value.isPlaying
            ? IconButton(
                iconSize: 72,
                color: Colors.white70,
                tooltip: value.isPlaying ? l10n.pause : l10n.resume,
                icon: Icon(value.isPlaying
                    ? Icons.pause_circle_filled
                    : Icons.play_circle_fill),
                onPressed: () => value.isPlaying ? c.pause() : c.play(),
              )
            : const SizedBox.shrink(),
      ),
      if (widget.controls)
        Positioned(
          left: 16,
          right: 16,
          bottom: 80,
          child:
              SafeArea(child: VideoProgressIndicator(c, allowScrubbing: true)),
        ),
    ]);
  }
}
