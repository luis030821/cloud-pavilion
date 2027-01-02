import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:intl/intl.dart';
import 'package:photo_manager/photo_manager.dart';

import 'package:cloudpavilion/config/AppTheme.dart';
import 'package:cloudpavilion/config/AppWidgets.dart';
import 'package:cloudpavilion/config/Responsive.dart';
import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/page/index/gallery_viewer.dart';
import 'package:cloudpavilion/page/tools/PhotoBackupPage.dart';
import 'package:cloudpavilion/util/PhotoBackup.dart';
import 'package:cloudpavilion/util/PhotoTimeline.dart';
import 'package:cloudpavilion/util/SpUtils.dart';

/// 相册是否固定在导航栏（默认只在「分类」里）
final galleryInNav = ValueNotifier(false);

/// 捏合 / 框选进行中：外层横向翻页需让路
final galleryBusy = ValueNotifier(false);

const _navKey = 'galleryInNav';

Future<void> loadGalleryNav() async =>
    galleryInNav.value = await SpUtils.getBool(_navKey);

/// 手机本地相册（Android / iOS）：备份状态 + 按日 / 月 / 年浏览的时间线
class GalleryPage extends StatefulWidget {
  const GalleryPage({super.key});

  @override
  State<GalleryPage> createState() => _GalleryPageState();
}

class _GalleryPageState extends State<GalleryPage>
    with AutomaticKeepAliveClientMixin, TickerProviderStateMixin {
  static const _chunk = 1000;
  static const _gap = 2.0;

  late final AppLifecycleListener _lifecycle;
  final _scroll = ScrollController();
  List<AssetEntity> _assets = [];
  int _generation = 0;
  BackupConfig? _backup;
  Set<String> _backedUp = {};
  bool _loading = true;
  bool _denied = false;

  GalleryLevel _level = GalleryLevel.day;
  List<GalleryRow> _rows = [];
  // 各行顶部偏移，末尾是总高度
  List<double> _tops = [0];
  Object? _layoutKey;
  double _width = 0;
  double _height = 0;
  double _headerExtent = 48;

  final Map<int, Offset> _pointers = {};
  double _pinchDistance = 0;
  double _pinchBase = 1;

  // 网格当前缩放（只重绘变换层，不重建列表）
  final _scale = ValueNotifier(1.0);
  Offset _focal = Offset.zero;
  final _grid = GlobalKey();
  late final _settle = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 220));
  double _settleFrom = 1;
  // 换层级前的画面，淡出
  late final _fade = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 220));
  ui.Image? _old;
  // 旧画面缩放相对新网格缩放的比值
  double _oldRatio = 1;

  Set<String> _selected = {};
  Set<String> _selectionBase = {};
  int? _anchor;
  bool _adding = true;
  Offset _finger = Offset.zero;
  Timer? _autoScroll;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    // 从系统设置授权或拍了新照片后回到应用
    _lifecycle = AppLifecycleListener(onResume: _load);
    PhotoBackup.status.addListener(_loadBackup);
    _settle.addListener(() {
      _scale.value = _settleFrom +
          (1 - _settleFrom) * Curves.easeOutCubic.transform(_settle.value);
    });
    _fade.addStatusListener((status) {
      if (status == AnimationStatus.completed) setState(_dropOld);
    });
    _load();
  }

  @override
  void dispose() {
    PhotoBackup.status.removeListener(_loadBackup);
    _lifecycle.dispose();
    _autoScroll?.cancel();
    _scroll.dispose();
    _settle.dispose();
    _fade.dispose();
    _scale.dispose();
    _old?.dispose();
    // 不在 dispose 期间触发监听者重建
    scheduleMicrotask(() => galleryBusy.value = false);
    super.dispose();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    await _loadBackup();
    final permission = await PhotoManager.requestPermissionExtend();
    if (!mounted || generation != _generation) return;
    if (!permission.hasAccess) {
      setState(() {
        _loading = false;
        _denied = true;
        _assets = [];
      });
      return;
    }
    final paths = await PhotoManager.getAssetPathList(
      type: RequestType.common,
      onlyAll: true,
      filterOption: FilterOptionGroup(orders: [
        const OrderOption(type: OrderOptionType.createDate, asc: false),
      ]),
    );
    final all = paths.firstOrNull;
    final count = await all?.assetCountAsync ?? 0;
    final loaded = <AssetEntity>[];
    for (var start = 0; start < count; start += _chunk) {
      loaded.addAll(await all!.getAssetListRange(
          start: start, end: math.min(start + _chunk, count)));
      if (!mounted || generation != _generation) return;
      // 首次打开先显示第一批
      if (_assets.isEmpty && loaded.length < count) _show(List.of(loaded));
    }
    if (mounted && generation == _generation) _show(loaded);
  }

  void _show(List<AssetEntity> assets) {
    assets.sort((a, b) => b.createDateTime.compareTo(a.createDateTime));
    setState(() {
      _loading = false;
      _denied = false;
      _assets = assets;
    });
  }

  Future<void> _loadBackup() async {
    final config = await PhotoBackup.config();
    final done = await PhotoBackup.backedUp();
    if (!mounted) return;
    setState(() {
      _backup = config;
      _backedUp = done;
    });
  }

  Future<void> _openBackup() async {
    await openPage(context, const PhotoBackupPage(), maxWidth: 720);
    await _loadBackup();
  }

  // ---- 布局与缩放 ----

  void _layout() {
    final key = (_assets, _level, _width, _headerExtent);
    if (key == _layoutKey) return;
    _layoutKey = key;
    _rows = galleryRows([for (final a in _assets) a.createDateTime], _level);
    final columns = _level.columns;
    final tile = (_width - _gap * (columns - 1)) / columns + _gap;
    _tops = [0];
    for (final row in _rows) {
      _tops.add(_tops.last + (row.header ? _headerExtent : tile));
    }
  }

  /// 内容偏移 [y] 所在的行
  int _rowAt(double y) {
    var low = 0, high = _rows.length - 1;
    while (low < high) {
      final mid = (low + high + 1) >> 1;
      _tops[mid] <= y ? low = mid : high = mid - 1;
    }
    return low;
  }

  /// 网格内坐标对应的照片下标；标题和空白处返回 null
  int? _assetAt(Offset position) {
    if (_rows.isEmpty) return null;
    final y = position.dy + _scroll.offset;
    if (y < 0 || y >= _tops.last) return null;
    final row = _rows[_rowAt(y)];
    final column = (position.dx / ((_width + _gap) / _level.columns)).floor();
    if (row.header || column < 0 || column >= row.count) return null;
    return row.start + column;
  }

  /// 切换层级，保持 [focalY] 处的照片原地不动
  void _setLevel(GalleryLevel level, {double? focalY, int? asset}) {
    if (level == _level && asset == null) return;
    final y = focalY ?? _height / 3;
    final index = asset ??
        (_rows.isEmpty || !_scroll.hasClients
            ? 0
            : _rows[_rowAt(_scroll.offset + y)].start);
    setState(() => _level = level);
    _layout();
    if (_rows.isEmpty || !_scroll.hasClients) return;
    final row = _rows.indexWhere(
        (r) => !r.header && index >= r.start && index < r.start + r.count);
    if (row < 0) return;
    _scroll.jumpTo((_tops[row] - y)
        .clamp(0, math.max(0, _tops.last - _height))
        .toDouble());
  }

  double get _spread {
    final p = _pointers.values.toList();
    return (p[0] - p[1]).distance;
  }

  void _dropOld() {
    _old?.dispose();
    _old = null;
  }

  /// 切换层级并从旧画面过渡：新网格从 [scale] 起步，旧画面从当前缩放淡出
  void _transition(GalleryLevel level, Offset focal, double scale,
      {int? asset}) {
    final boundary = _grid.currentContext?.findRenderObject();
    _dropOld();
    if (boundary is RenderRepaintBoundary) {
      _old = boundary.toImageSync(
          pixelRatio: MediaQuery.devicePixelRatioOf(context));
    }
    _focal = focal;
    _oldRatio = _scale.value / scale;
    _scale.value = scale;
    _setLevel(level, focalY: focal.dy, asset: asset);
    _fade.forward(from: 0);
  }

  /// 缩略图边长之比：换层级前后画面大小保持连续
  double _sizeRatio(GalleryLevel from, GalleryLevel to) =>
      to.columns / from.columns;

  void _release() {
    _settleFrom = _scale.value;
    _settle.forward(from: 0);
  }

  /// 菜单 / 点按切换层级
  void _animateTo(GalleryLevel level, {int? asset}) {
    if (level == _level) return;
    _transition(level, Offset(_width / 2, _height / 3),
        _sizeRatio(_level, level).clamp(0.6, 1.6),
        asset: asset);
    _release();
  }

  void _pointerDown(PointerDownEvent e) {
    _pointers[e.pointer] = e.localPosition;
    if (_pointers.length == 2) {
      _settle.stop();
      _pinchDistance = _spread;
      _pinchBase = _scale.value;
      final p = _pointers.values.toList();
      _focal = (p[0] + p[1]) / 2;
      galleryBusy.value = true;
      setState(() {});
    }
  }

  void _pointerMove(PointerMoveEvent e) {
    if (!_pointers.containsKey(e.pointer)) return;
    _pointers[e.pointer] = e.localPosition;
    if (_pointers.length != 2 || _pinchDistance <= 0) return;
    final ratio = _spread / _pinchDistance;
    // 张开放大（天），捏合缩小（年）
    final step = ratio > 1.3 ? -1 : (ratio < 0.77 ? 1 : 0);
    final next = _level.index + step;
    if (step != 0 && next >= 0 && next < GalleryLevel.values.length) {
      final level = GalleryLevel.values[next];
      final p = _pointers.values.toList();
      _pinchBase = _pinchBase * ratio * _sizeRatio(_level, level);
      _pinchDistance = _spread;
      _transition(level, (p[0] + p[1]) / 2, _pinchBase);
      return;
    }
    // 到头时只给一点弹性
    final atEnd = (ratio > 1 && _level.index == 0) ||
        (ratio < 1 && _level.index == GalleryLevel.values.length - 1);
    _scale.value = _pinchBase * (atEnd ? 1 + (ratio - 1) * 0.15 : ratio);
  }

  void _pointerUp(PointerEvent e) {
    final pinching = _pointers.length == 2;
    _pointers.remove(e.pointer);
    if (pinching && _pointers.length < 2) {
      galleryBusy.value = _anchor != null;
      _release();
      setState(() {});
    }
  }

  // ---- 选择 ----

  bool get _selecting => _selected.isNotEmpty;

  List<AssetEntity> get _selectedAssets => [
        for (final a in _assets)
          if (_selected.contains(a.id)) a
      ];

  void _toggle(Iterable<AssetEntity> assets) {
    final ids = {for (final a in assets) a.id};
    setState(() => _selected = _selected.containsAll(ids)
        ? _selected.difference(ids)
        : _selected.union(ids));
  }

  void _longPressStart(LongPressStartDetails d) {
    if (_pointers.length > 1) return;
    final index = _assetAt(d.localPosition);
    if (index == null) return;
    _anchor = index;
    _finger = d.localPosition;
    _adding = !_selected.contains(_assets[index].id);
    _selectionBase = _selected;
    galleryBusy.value = true;
    Feedback.forLongPress(context);
    _extendSelection();
    _autoScroll = Timer.periodic(const Duration(milliseconds: 16), (_) {
      final speed =
          _finger.dy < 80 ? -10.0 : (_finger.dy > _height - 80 ? 10.0 : 0.0);
      if (speed == 0 || !_scroll.hasClients) return;
      _scroll.jumpTo((_scroll.offset + speed)
          .clamp(0, _scroll.position.maxScrollExtent)
          .toDouble());
      _extendSelection();
    });
  }

  void _extendSelection() {
    final anchor = _anchor;
    final index = _assetAt(_finger) ?? anchor;
    if (anchor == null || index == null) return;
    final range = {
      for (var i = math.min(anchor, index); i <= math.max(anchor, index); i++)
        _assets[i].id
    };
    setState(() => _selected = _adding
        ? _selectionBase.union(range)
        : _selectionBase.difference(range));
  }

  void _longPressEnd() {
    _autoScroll?.cancel();
    _anchor = null;
    galleryBusy.value = false;
  }

  void _removeAssets(Set<String> ids) {
    if (!mounted) return;
    setState(() {
      _assets = [
        for (final a in _assets)
          if (!ids.contains(a.id)) a
      ];
      _selected = _selected.difference(ids);
    });
  }

  void _open(int index) {
    if (_selecting) return _toggle([_assets[index]]);
    // 月 / 年视图点按先进入对应的日视图
    if (_level.index >= GalleryLevel.month.index) {
      return _animateTo(GalleryLevel.day, asset: index);
    }
    Navigator.of(context, rootNavigator: true).push(GalleryViewer.route(
        GalleryViewer(_assets, index, owner: this, onDeleted: _removeAssets)));
  }

  // ---- 界面 ----

  String get _locale => Localizations.localeOf(context).toString();

  String _periodLabel(DateTime period) {
    final format = switch (_level) {
      GalleryLevel.day ||
      GalleryLevel.compact =>
        period.year == DateTime.now().year
            ? DateFormat.MMMEd(_locale)
            : DateFormat.yMMMEd(_locale),
      GalleryLevel.month => DateFormat.yMMMM(_locale),
      GalleryLevel.year => DateFormat.y(_locale),
    };
    return format.format(period);
  }

  String _levelName(GalleryLevel level) => switch (level) {
        GalleryLevel.day => l10n.viewDay,
        GalleryLevel.compact => l10n.viewCompact,
        GalleryLevel.month => l10n.viewMonth,
        GalleryLevel.year => l10n.viewYear,
      };

  Widget _buildMenu() => PopupMenuButton<Object>(
        tooltip: l10n.galleryView,
        icon: Icon(Icons.more_vert, color: AppColors.ink),
        onSelected: (value) =>
            value is GalleryLevel ? _animateTo(value) : _showAdvanced(),
        itemBuilder: (_) => [
          for (final level in GalleryLevel.values)
            CheckedPopupMenuItem<Object>(
                value: level,
                checked: level == _level,
                child: Text(_levelName(level))),
          const PopupMenuDivider(),
          PopupMenuItem<Object>(
              value: 'advanced', child: Text(l10n.galleryAdvanced)),
        ],
      );

  void _showAdvanced() => showAppSheet<void>(
        context: context,
        builder: (_) => SafeArea(
          child: ValueListenableBuilder(
            valueListenable: galleryInNav,
            builder: (context, value, _) => SwitchListTile(
              title: Text(l10n.galleryInNav),
              value: value,
              onChanged: (v) {
                galleryInNav.value = v;
                SpUtils.setBool(_navKey, v);
              },
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    super.build(context);
    Theme.of(context);
    final pushed = ModalRoute.of(context)?.canPop ?? false;
    return PopScope(
      canPop: !_selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _selected = {});
      },
      child: Scaffold(
        backgroundColor: AppColors.bg,
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: pagePad),
              child: _selecting
                  ? _buildSelectionBar()
                  : PageHeader(
                      title: l10n.tabGallery,
                      leading: pushed
                          ? IconTile(
                              icon: Icons.arrow_back_ios_new,
                              compact: true,
                              onTap: () => Navigator.maybePop(context))
                          : null,
                      actions: [_buildMenu()],
                    ),
            ),
            if (!_selecting)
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
                      : _buildTimeline(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSelectionBar() => PageHeader(
        title: l10n.gallerySelected(_selected.length),
        secondary: true,
        leading: IconTile(
            icon: Icons.close, onTap: () => setState(() => _selected = {})),
        actions: [
          Builder(
              builder: (context) => IconTile(
                  tooltip: l10n.galleryShare,
                  icon: Icons.share_outlined,
                  onTap: () => shareAssets(context, _selectedAssets))),
          IconTile(
              tooltip: l10n.backupNow,
              icon: Icons.cloud_upload_outlined,
              onTap: () => backupAssets(context, _selectedAssets)),
          IconTile(
              tooltip: l10n.galleryDelete,
              icon: Icons.delete_outline,
              onTap: () async =>
                  _removeAssets(await deleteAssets(context, _selectedAssets))),
        ],
      );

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

  Widget _buildTimeline() {
    if (_assets.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(children: [
          EmptyState(
              icon: Icons.photo_library_outlined, title: l10n.galleryEmpty),
        ]),
      );
    }
    _headerExtent = MediaQuery.textScalerOf(context).scale(16) + 32;
    return LayoutBuilder(builder: (context, constraints) {
      _width = constraints.maxWidth;
      _height = constraints.maxHeight;
      _layout();
      return Stack(children: [
        Listener(
          onPointerDown: _pointerDown,
          onPointerMove: _pointerMove,
          onPointerUp: _pointerUp,
          onPointerCancel: _pointerUp,
          child: GestureDetector(
            onLongPressStart: _longPressStart,
            onLongPressMoveUpdate: (d) {
              _finger = d.localPosition;
              _extendSelection();
            },
            onLongPressEnd: (_) => _longPressEnd(),
            onLongPressCancel: _longPressEnd,
            child: ValueListenableBuilder(
              valueListenable: _scale,
              builder: (context, scale, child) => Transform.scale(
                scale: scale,
                alignment: Alignment.topLeft,
                origin: _focal,
                child: child,
              ),
              child: RepaintBoundary(
                key: _grid,
                child: RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    controller: _scroll,
                    padding: EdgeInsets.zero,
                    physics: _pointers.length > 1
                        ? const NeverScrollableScrollPhysics()
                        : const AlwaysScrollableScrollPhysics(),
                    itemCount: _rows.length,
                    itemExtentBuilder: (i, _) =>
                        i < _rows.length ? _tops[i + 1] - _tops[i] : null,
                    itemBuilder: (context, i) => _buildRow(_rows[i]),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (_old != null)
          Positioned.fill(
            child: IgnorePointer(
              child: FadeTransition(
                opacity: ReverseAnimation(
                    CurvedAnimation(parent: _fade, curve: Curves.easeIn)),
                child: ValueListenableBuilder(
                  valueListenable: _scale,
                  builder: (context, scale, child) => Transform.scale(
                    scale: scale * _oldRatio,
                    alignment: Alignment.topLeft,
                    origin: _focal,
                    child: child,
                  ),
                  child: RawImage(image: _old, fit: BoxFit.fill),
                ),
              ),
            ),
          ),
        if (_tops.last > _height * 2)
          _FastScroller(
            controller: _scroll,
            height: _height,
            label: () => _periodLabel(_rows[_rowAt(_scroll.offset)].period),
          ),
      ]);
    });
  }

  Widget _buildRow(GalleryRow row) {
    if (row.header) {
      final group = _assets.sublist(row.start, row.start + row.count);
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(_periodLabel(row.period),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink)),
            ),
          ),
          if (_selecting)
            Checkbox(
              shape: const CircleBorder(),
              value: group.every((a) => _selected.contains(a.id)),
              onChanged: (_) => _toggle(group),
            ),
        ]),
      );
    }
    final columns = _level.columns;
    final side = (_width - _gap * (columns - 1)) / columns;
    return Padding(
      padding: const EdgeInsets.only(bottom: _gap),
      child: Row(children: [
        for (var i = 0; i < row.count; i++) ...[
          if (i > 0) const SizedBox(width: _gap),
          SizedBox(width: side, child: _buildTile(row.start + i)),
        ],
      ]),
    );
  }

  Widget _buildTile(int index) {
    final asset = _assets[index];
    final selected = _selected.contains(asset.id);
    // 月 / 年视图缩略图很小，不放角标
    final detailed = _level.columns <= 5;
    final backed = _backedUp.contains(asset.id);
    return Semantics(
      key: ValueKey(asset.id),
      button: true,
      selected: selected,
      label: [
        DateFormat.yMMMd(_locale).format(asset.createDateTime),
        if (_backup != null) backed ? l10n.backedUp : l10n.notBackedUp,
      ].join(', '),
      onLongPress: () => _toggle([asset]),
      child: GestureDetector(
        onTap: () => _open(index),
        child: Stack(fit: StackFit.expand, children: [
          ColoredBox(color: AppColors.line),
          AnimatedPadding(
            duration: const Duration(milliseconds: 120),
            padding: EdgeInsets.all(selected ? 8 : 0),
            child: Hero(
              tag: (this, asset.id),
              child: AssetImageView(asset,
                  size: detailed ? 300 : 150, fit: BoxFit.cover),
            ),
          ),
          if (detailed && asset.type == AssetType.video)
            const Positioned(
              right: 4,
              top: 4,
              child:
                  Icon(Icons.play_circle_fill, color: Colors.white, size: 20),
            ),
          if (detailed && (backed || _backup != null))
            Positioned(
              right: 4,
              bottom: 4,
              child: Icon(
                  backed ? Icons.cloud_done_outlined : Icons.cloud_off_outlined,
                  color: Colors.white,
                  size: 16,
                  shadows: const [Shadow(blurRadius: 4)]),
            ),
          if (_selecting)
            Positioned(
              left: 4,
              top: 4,
              child: Icon(selected ? Icons.check_circle : Icons.circle_outlined,
                  color: selected ? AppColors.primary : Colors.white,
                  size: detailed ? 22 : 14),
            ),
        ]),
      ),
    );
  }
}

/// 右侧快速滚动滑块，拖动时显示日期
class _FastScroller extends StatefulWidget {
  final ScrollController controller;
  final double height;
  final String Function() label;

  const _FastScroller(
      {required this.controller, required this.height, required this.label});

  @override
  State<_FastScroller> createState() => _FastScrollerState();
}

class _FastScrollerState extends State<_FastScroller> {
  static const _handle = 48.0;
  bool _dragging = false;

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final track = widget.height - _handle;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        if (!controller.hasClients ||
            !controller.position.hasContentDimensions) {
          return const SizedBox.shrink();
        }
        final max = controller.position.maxScrollExtent;
        if (max <= 0) return const SizedBox.shrink();
        final top = (controller.offset / max).clamp(0.0, 1.0) * track;
        return Stack(children: [
          Positioned(
            right: 0,
            top: top,
            height: _handle,
            child: Row(children: [
              if (_dragging)
                Material(
                  elevation: 4,
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(999),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    child: Text(widget.label(),
                        style: TextStyle(color: AppColors.ink)),
                  ),
                ),
              GestureDetector(
                onVerticalDragStart: (_) => setState(() => _dragging = true),
                onVerticalDragEnd: (_) => setState(() => _dragging = false),
                onVerticalDragCancel: () => setState(() => _dragging = false),
                onVerticalDragUpdate: (d) => controller.jumpTo(
                    (controller.offset + d.delta.dy / track * max)
                        .clamp(0.0, max)),
                child: Container(
                  width: 28,
                  margin: const EdgeInsets.only(left: 6),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: const BorderRadius.horizontal(
                        left: Radius.circular(24)),
                    boxShadow: const [
                      BoxShadow(color: AppColors.shadow, blurRadius: 8)
                    ],
                  ),
                  child:
                      Icon(Icons.unfold_more, size: 20, color: AppColors.ink2),
                ),
              ),
            ]),
          ),
        ]);
      },
    );
  }
}
