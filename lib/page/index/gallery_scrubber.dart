import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:photo_manager/photo_manager.dart';

import 'package:cloudpavilion/config/AppTheme.dart';

// 每张照片的代表色
final _colors = <String, Color>{};

Future<void> _loadColor(AssetEntity asset) async {
  if (_colors.containsKey(asset.id)) return;
  try {
    final data =
        await asset.thumbnailDataWithSize(const ThumbnailSize.square(16));
    if (data == null) return;
    final codec =
        await ui.instantiateImageCodec(data, targetWidth: 1, targetHeight: 1);
    final image = (await codec.getNextFrame()).image;
    final rgba = await image.toByteData();
    image.dispose();
    codec.dispose();
    if (rgba == null) return;
    _colors[asset.id] = Color.fromARGB(
        255, rgba.getUint8(0), rgba.getUint8(1), rgba.getUint8(2));
  } catch (_) {
    // 取不到颜色时保持灰色
  }
}

/// 右侧快速滚动条。拖动时展开按时间排列的色条（手指处鼓起）、年份和月份
class GalleryScrubber extends StatefulWidget {
  static const handleKey = ValueKey('galleryScrubber');

  final ScrollController controller;
  final double height;

  /// 内容总高度。ListView 自己的 maxScrollExtent 只是估算值
  final double total;

  /// 滚动偏移处的第一张照片
  final AssetEntity Function(double offset) assetAt;

  /// 每个年份在内容中的起始偏移
  final List<({int year, double offset})> years;

  const GalleryScrubber(
      {super.key,
      required this.controller,
      required this.height,
      required this.total,
      required this.assetAt,
      required this.years});

  @override
  State<GalleryScrubber> createState() => _GalleryScrubberState();
}

class _GalleryScrubberState extends State<GalleryScrubber>
    with SingleTickerProviderStateMixin {
  static const _handle = 80.0;
  static const _spacing = 5.0;

  late final _open = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 180));
  double _finger = 0;
  int _request = 0;

  double get _track => math.max(1, widget.height - _handle);

  double get _max => math.max(1, widget.total - widget.height);

  double get _offset =>
      widget.controller.hasClients ? widget.controller.offset : 0;

  @override
  void dispose() {
    _open.dispose();
    super.dispose();
  }

  /// 色条数量随高度而定，逐批取色
  Future<void> _loadColors() async {
    final request = ++_request;
    final max = _max;
    final count = (_track / _spacing).floor() + 1;
    final assets = {
      for (var i = 0; i < count; i++)
        widget.assetAt(max * i / math.max(1, count - 1))
    }.toList();
    for (var i = 0; i < assets.length; i += 2) {
      // 一次只取两张，别挤占网格缩略图
      await Future.wait(assets.skip(i).take(2).map(_loadColor));
      if (!mounted || request != _request) return;
      setState(() {});
    }
  }

  void _start(double top) {
    setState(() {
      _finger = top + _handle / 2;
    });
    _open.forward();
    _loadColors();
  }

  void _update(DragUpdateDetails details) {
    final max = _max;
    setState(() => _finger =
        (_finger + details.delta.dy).clamp(_handle / 2, _handle / 2 + _track));
    widget.controller.jumpTo((_finger - _handle / 2) / _track * max);
  }

  void _end() {
    _open.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final locale = Localizations.localeOf(context).toString();
    return AnimatedBuilder(
      animation: Listenable.merge([controller, _open]),
      builder: (context, _) {
        final max = _max;
        final top = (_offset / max).clamp(0.0, 1.0) * _track;
        final open = Curves.easeOut.transform(_open.value);
        return Stack(children: [
          if (open > 0)
            Positioned.fill(
              child: IgnorePointer(
                child: Opacity(
                  opacity: open,
                  child: _buildRuler(locale, max, open),
                ),
              ),
            ),
          Positioned(
            key: GalleryScrubber.handleKey,
            right: 0,
            top: top,
            width: 36,
            height: _handle,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragStart: (_) => _start(top),
              onVerticalDragUpdate: _update,
              onVerticalDragEnd: (_) => _end(),
              onVerticalDragCancel: _end,
              // 拖动时由色条代替滑块，但手势区域保留
              child: Opacity(
                opacity: 1 - open,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Container(
                    width: 10,
                    height: _handle,
                    margin: const EdgeInsets.only(right: 6),
                    decoration: BoxDecoration(
                      color: AppColors.ink2,
                      borderRadius: BorderRadius.circular(5),
                      boxShadow: const [
                        BoxShadow(color: AppColors.shadow, blurRadius: 8)
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ]);
      },
    );
  }

  Widget _buildRuler(String locale, double max, double open) {
    final count = (_track / _spacing).floor() + 1;
    final ticks = [
      for (var i = 0; i < count; i++)
        _colors[widget.assetAt(max * i / math.max(1, count - 1)).id] ??
            AppColors.ink3
    ];
    // 年份标签太近时只保留靠上的
    final labels = <({int year, double y})>[];
    for (final (:year, :offset) in widget.years) {
      final y = _handle / 2 + (offset / max).clamp(0.0, 1.0) * _track;
      if (labels.isEmpty || y - labels.last.y >= 32) {
        labels.add((year: year, y: y));
      }
    }
    final date = widget.assetAt(_offset).createDateTime;
    return Stack(children: [
      Positioned(
        top: 0,
        bottom: 0,
        right: 0,
        width: 160,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [
              AppColors.bg.withValues(alpha: 0),
              AppColors.bg.withValues(alpha: 0.9),
            ]),
          ),
        ),
      ),
      Positioned.fill(
        child: CustomPaint(
          painter: _Ticks(ticks, _finger, open, _handle / 2, _track),
        ),
      ),
      for (final (:year, :y) in labels)
        // 手指附近让位给鼓起的色条
        if ((y - _finger).abs() > 70)
          Positioned(
            right: 36,
            top: y - 10,
            child: Text('$year',
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.ink)),
          ),
      Positioned(
        right: 104,
        top: (_finger - 28).clamp(0.0, math.max(0.0, widget.height - 56)),
        height: 56,
        child: Material(
          elevation: 6,
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(28),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Center(
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(
                      text: '${DateFormat.MMMM(locale).format(date)} ',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  TextSpan(
                      text: '${date.year}',
                      style: TextStyle(color: AppColors.ink3)),
                ]),
                style: TextStyle(fontSize: 20, color: AppColors.ink),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}

class _Ticks extends CustomPainter {
  final List<Color> colors;
  final double finger;
  final double open;
  final double start;
  final double track;

  _Ticks(this.colors, this.finger, this.open, this.start, this.track);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final right = size.width - 6;
    for (var i = 0; i < colors.length; i++) {
      final y = start + track * i / math.max(1, colors.length - 1);
      // 高斯鼓包：手指处最长
      final bulge = math.exp(-math.pow((y - finger) / 55, 2));
      final length = 16 + 68 * open * bulge;
      canvas.drawLine(Offset(right - length, y), Offset(right, y),
          paint..color = colors[i]);
    }
  }

  @override
  bool shouldRepaint(_Ticks old) => true;
}
