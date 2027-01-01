import 'dart:io';
import 'package:intl/intl.dart';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

import '../api/FileApi.dart';
import '../enums/FileType.dart';
import '../model/FileItemModel.dart';
import '../page/login/native_input.dart';
import '../page/tools/file_detail_extras.dart';
import '../util/AppCache.dart';
import '../util/ErrorText.dart';
import 'AppTheme.dart';
import 'package:cloudpavilion/config/Responsive.dart';
import 'package:cloudpavilion/l10n/l10n.dart';

/// 页面水平留白
const double pagePad = 18;

/// 全局统一 SnackBar：浅蓝底（主题）+ 短时长，约 2.5s 自动消失
SnackBar appSnack(String message, {SnackBarAction? action}) => SnackBar(
      content: Text(message),
      action: action,
      // 带按钮的 SnackBar 默认常驻；这里仍按时长自动消失
      persist: false,
      duration: const Duration(milliseconds: 2500),
      // 宽屏上不拉满整行
      width: _windowWidth >= 600 ? 420 : null,
    );

double get _windowWidth {
  final view = WidgetsBinding.instance.platformDispatcher.views.first;
  return view.physicalSize.width / view.devicePixelRatio;
}

/// 统一的圆角输入框装饰（表单 / 弹窗共用）
/// 字号与配色与全局设计令牌一致，保证各弹窗输入控件样式统一
InputDecoration appFieldDecoration(String label, {String? hint}) =>
    InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: TextStyle(fontSize: 13, color: AppColors.ink2),
      hintStyle: TextStyle(fontSize: 12.5, color: AppColors.ink3),
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppColors.primary, width: 1.5),
      ),
    );

/// 字节数格式化
String formatBytes(int fileSize) {
  if (fileSize <= 0) return '0 B';
  const kb = 1024;
  const mb = kb * 1024;
  const gb = mb * 1024;
  const tb = gb * 1024;
  if (fileSize < kb) return '$fileSize B';
  if (fileSize < mb) return '${(fileSize / kb).toStringAsFixed(1)} KB';
  if (fileSize < gb) return '${(fileSize / mb).toStringAsFixed(1)} MB';
  if (fileSize < tb) return '${(fileSize / gb).toStringAsFixed(1)} GB';
  return '${(fileSize / tb).toStringAsFixed(1)} TB';
}

/// 页面大标题 + 副标题 + 右侧操作
class PageHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? leading;
  final List<Widget>? actions;

  /// 二级页面标题样式：字号更小、字重更轻、取消加粗
  final bool secondary;

  const PageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.actions,
    this.secondary = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 8,
        bottom: 8,
      ),
      child: Row(
        children: [
          if (leading != null) leading!,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: secondary ? 17 : 22,
                    fontWeight:
                        secondary ? FontWeight.w600 : FontWeight.w700,
                    letterSpacing: secondary ? -0.2 : -0.3,
                    color: AppColors.ink,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      subtitle!,
                      style: TextStyle(
                          fontSize: 12.5, color: AppColors.ink3),
                    ),
                  ),
              ],
            ),
          ),
          ...?actions,
        ],
      ),
    );
  }
}

/// 无边框图标按钮（AppBar 风格），支持自定义 child
class IconTile extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final bool filled;
  final Widget? child;

  /// 紧凑模式（返回箭头用）：更窄、图标左靠，减少向内缩进
  final bool compact;

  /// 读屏与悬停提示；返回 / 关闭 / 搜索按图标自动取默认值
  final String? tooltip;

  const IconTile({
    super.key,
    required this.icon,
    this.onTap,
    this.filled = true,
    this.child,
    this.compact = false,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final material = MaterialLocalizations.of(context);
    final label = tooltip ??
        switch (icon) {
          Icons.arrow_back_ios_new => material.backButtonTooltip,
          Icons.close => material.closeButtonTooltip,
          Icons.search => l10n.searchFiles,
          _ => null,
        };
    final button = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: MouseRegion(
        cursor: onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
        // 触控区至少 48×48，外观仍为 40
        child: Container(
        width: 48,
        height: 48,
        alignment: compact ? Alignment.centerLeft : Alignment.center,
        child: Container(
        width: compact ? 32 : 40,
        height: 40,
        alignment: compact ? Alignment.centerLeft : null,
        decoration: filled
            ? BoxDecoration(
                color: AppColors.surface,
                border: Border.all(color: AppColors.line),
                borderRadius: BorderRadius.circular(13),
                boxShadow: const [
                  BoxShadow(
                    color: AppColors.shadow,
                    blurRadius: 12,
                    offset: Offset(0, 4),
                  ),
                ],
              )
            : null,
        child: child ??
            Icon(icon, size: compact ? 20 : 22, color: AppColors.ink),
      ),
      ),
      ),
    );
    return Semantics(
      button: onTap != null,
      child: label == null ? button : Tooltip(message: label, child: button),
    );
  }
}

/// 底部弹窗顶部拖拽指示条
class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key});

  @override
  Widget build(BuildContext context) {
    // 桌面端以对话框展示，无需拖拽条
    if (isExpanded(context)) return const SizedBox.shrink();
    return Center(
      child: Container(
        width: 36,
        height: 4,
        decoration: BoxDecoration(
          color: AppColors.ink3.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

/// 按云端 URI 展示缩略图的文件瓦片（任务列表用）
///
/// 与 [GridThumb] 的区别：后者依赖 [FileItemModel]，而上传 / 下载任务只有
/// 文件名与云端 URI。取不到缩略图（非图片类 / 无缩略图 / 网络失败）时
/// 回退为类型图标 [FileTile]，保证列表始终有占位。
///
/// [available] 为 false 时**不发起任何请求**，直接显示类型图标。
/// 上传未完成时服务端只有占位文件（内容为空），此时取缩略图可能拿到
/// 空图并写入 1 小时有效的直链缓存，导致上传完成后缩略图仍是错的
/// （缓存污染）。因此由调用方在上传完成后才置为 true。
class UriThumb extends StatefulWidget {
  final String uri;
  final String name;
  final double size;
  final double? borderRadius;

  /// 文件是否已就绪（上传完成）。false 时只显示图标，不发请求。
  final bool available;

  const UriThumb({
    super.key,
    required this.uri,
    required this.name,
    this.size = 44,
    this.borderRadius,
    this.available = true,
  });

  @override
  State<UriThumb> createState() => _UriThumbState();
}

class _UriThumbState extends State<UriThumb> {
  String? _url;

  @override
  void initState() {
    super.initState();
    _maybeLoad();
  }

  @override
  void didUpdateWidget(covariant UriThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    // URI 变化，或文件刚从未就绪变为就绪（如上传完成）时才（重新）加载
    if (oldWidget.uri != widget.uri ||
        (!oldWidget.available && widget.available)) {
      _url = null;
      _maybeLoad();
    }
  }

  void _maybeLoad() {
    // 文件尚未就绪（上传中）：服务端只有空占位，取到的缩略图不可信，
    // 且会污染直链缓存，因此完全不发请求
    if (!widget.available) return;
    // 只有可能带缩略图的类型才发请求（文档类通常没有封面，避免无谓请求）
    final name = widget.name;
    if (widget.uri.isEmpty) return;
    if (!(FileType.isImage(0, name) ||
        FileType.isVideo(0, name) ||
        FileType.isAudio(0, name))) {
      return;
    }
    _load();
  }

  Future<void> _load() async {
    final uri = widget.uri;
    try {
      final url = await FileApi.getThumbnailUrl(uri);
      if (mounted && uri == widget.uri && url != null) {
        setState(() => _url = url);
      }
    } catch (_) {} // 无缩略图 / 网络错误：保留类型图标
  }

  @override
  Widget build(BuildContext context) {
    final radius = widget.borderRadius ?? widget.size * 0.27;
    final fallback = FileTile(
      type: 0,
      name: widget.name,
      size: widget.size,
      borderRadius: widget.borderRadius,
    );
    final url = _url;
    if (url == null || url.isEmpty) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: CachedImage(
        url: url,
        width: widget.size,
        height: widget.size,
        fit: BoxFit.cover,
        placeholder: fallback,
        errorBuilder: (_, __) => fallback,
      ),
    );
  }
}

/// 圆角文件图标瓦片
class FileTile extends StatelessWidget {
  final int type; // 0=文件 1=文件夹
  final String name;
  final double size;

  /// 图标圆角；默认随尺寸缩放，画廊模式传 0 保持直角原始形状
  final double? borderRadius;

  const FileTile({
    super.key,
    required this.type,
    required this.name,
    this.size = 44,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: FileType.getBgColorByValue(type, name),
        borderRadius:
            BorderRadius.circular(borderRadius ?? size * 0.27),
      ),
      child: Icon(
        FileType.getIconByTypeAndName(type, name),
        size: size * 0.5,
        color: FileType.getColorByValue(type, name),
      ),
    );
  }
}

/// 磁盘缓存网络图片（flutter_cache_manager，与通知栏封面共用同一缓存实例）。
/// 换 URL 时保留旧图直到新图就绪，避免空白/占位闪烁。
class CachedImage extends StatefulWidget {
  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;
  /// 加载中 / 加载失败（无 errorBuilder 时）显示的占位
  final Widget placeholder;
  final Widget Function(BuildContext, Object)? errorBuilder;

  const CachedImage({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.placeholder = const SizedBox.shrink(),
    this.errorBuilder,
  });

  @override
  State<CachedImage> createState() => _CachedImageState();
}

class _CachedImageState extends State<CachedImage> {
  static final BaseCacheManager _cache = DefaultCacheManager();
  File? _file;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant CachedImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) _load();
  }

  Future<void> _load() async {
    if (kIsWeb) return;
    final url = widget.url;
    try {
      // 内存缓存优先，未命中再走磁盘/网络下载（同一缓存实例，取到即本地文件）
      final memory = await _cache.getFileFromMemory(url);
      final file = memory?.file ?? await _cache.getSingleFile(url);
      if (!mounted || url != widget.url) return;
      setState(() {
        _file = file;
        _error = null;
      });
    } catch (e) {
      if (!mounted || url != widget.url) return;
      // 失败时保留旧图（若有），否则显示占位
      setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    // 浏览器自带 HTTP 缓存，无本地文件可用
    if (kIsWeb) {
      return Image.network(
        widget.url,
        width: widget.width,
        height: widget.height,
        fit: widget.fit,
        gaplessPlayback: true,
        errorBuilder: (_, e, __) =>
            widget.errorBuilder?.call(context, e) ?? widget.placeholder,
      );
    }
    final file = _file;
    if (file != null && file.existsSync()) {
      return Image.file(
        file,
        width: widget.width,
        height: widget.height,
        fit: widget.fit,
        // 懒解码：按显示尺寸 × 像素比 降采样解码，
        // 避免缩略图/封面按原图全尺寸解码导致的内存峰值
        cacheWidth: widget.width != null
            ? (widget.width! * MediaQuery.devicePixelRatioOf(context)).round()
            : null,
        errorBuilder: (_, __, ___) => widget.errorBuilder?.call(context, '')
            ?? widget.placeholder,
      );
    }
    if (_error != null) {
      return widget.errorBuilder?.call(context, _error!) ?? widget.placeholder;
    }
    return widget.placeholder;
  }
}

/// 网格缩略图：图片文件加载网络缩略图，其余回退为类型图标
class GridThumb extends StatefulWidget {
  final FileItemModel file;
  final double size;

  /// 缩略图圆角（画廊模式传 0 实现直角铺满）
  final double borderRadius;

  const GridThumb({
    super.key,
    required this.file,
    required this.size,
    this.borderRadius = 12,
  });

  @override
  State<GridThumb> createState() => _GridThumbState();
}

class _GridThumbState extends State<GridThumb> {
  /// 原生端显示磁盘缓存文件；Web 端用地址（由浏览器缓存）
  File? _file;
  String? _url;

  @override
  void initState() {
    super.initState();
    _maybeLoad();
  }

  @override
  void didUpdateWidget(covariant GridThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 换文件或文件内容已更新时重新加载，避免残留上一张图
    if (oldWidget.file.contentPath != widget.file.contentPath ||
        oldWidget.file.primaryEntity != widget.file.primaryEntity) {
      _file = null;
      _url = null;
      _maybeLoad();
    }
  }

  void _maybeLoad() {
    // 图片 / 视频 / 音频 / 文档（封面缩略图）均尝试加载缩略图
    if (FileType.isImage(widget.file.type, widget.file.name) ||
        FileType.isVideo(widget.file.type, widget.file.name) ||
        FileType.isAudio(widget.file.type, widget.file.name) ||
        FileType.isDoc(widget.file.type, widget.file.name)) {
      _load();
    }
  }

  Future<void> _load() async {
    final item = widget.file;
    final uri = item.contentPath;
    // 快捷方式的版本号属于自身而非目标文件，不能用作缓存依据
    final entity = uri == item.path ? item.primaryEntity : '';
    bool stale() =>
        !mounted ||
        uri != widget.file.contentPath ||
        item.primaryEntity != widget.file.primaryEntity;
    try {
      // 键稳定（不随签名地址变化）：命中磁盘缓存时连地址都不用请求
      final key = kIsWeb || entity.isEmpty
          ? null
          : await FileApi.thumbnailKey(uri, entity);
      var file =
          key == null ? null : (await thumbCache.getFileFromCache(key))?.file;
      if (file == null) {
        final url = await FileApi.getThumbnailUrl(uri, entity: entity);
        if (url == null || stale()) return;
        if (kIsWeb) {
          setState(() => _url = url);
          return;
        }
        file = await thumbCache.getSingleFile(url, key: key);
      }
      if (!stale()) setState(() => _file = file);
    } catch (_) {} // 无缩略图 / 网络错误：保留类型图标
  }

  @override
  Widget build(BuildContext context) {
    final fallback = FileTile(
        type: widget.file.type,
        name: widget.file.name,
        size: widget.size,
        borderRadius: widget.borderRadius);
    final file = _file;
    final url = _url;
    if (file == null && url == null) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: file != null
          ? Image.file(
              file,
              width: widget.size,
              height: widget.size,
              fit: BoxFit.cover,
              cacheWidth:
                  (widget.size * MediaQuery.devicePixelRatioOf(context))
                      .round(),
              errorBuilder: (_, __, ___) => fallback,
            )
          : CachedImage(
              url: url!,
              width: widget.size,
              height: widget.size,
              fit: BoxFit.cover,
              placeholder: fallback,
              errorBuilder: (_, __) => fallback,
            ),
    );
  }
}

/// 容量卡（白色底 + 浅蓝环形进度 + 入场绘制动效，百分比置于环内）
class CapacityCard extends StatefulWidget {
  final int usedBytes;
  final int totalBytes;
  final String? updatedAt;

  const CapacityCard({
    super.key,
    required this.usedBytes,
    required this.totalBytes,
    this.updatedAt,
  });

  @override
  State<CapacityCard> createState() => _CapacityCardState();
}

class _CapacityCardState extends State<CapacityCard>
    with SingleTickerProviderStateMixin {
  /// 入场绘制动画：进度弧从 0 平滑转到实际占用百分比，仅执行一次
  late final AnimationController _draw;
  late final Animation<double> _drawProgress;

  @override
  void initState() {
    super.initState();
    _draw = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..forward();
    _drawProgress =
        CurvedAnimation(parent: _draw, curve: Curves.easeOutCubic);
  }

  @override
  void dispose() {
    _draw.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.totalBytes <= 0 ? 1 : widget.totalBytes;
    final percent = (widget.usedBytes / total).clamp(0.0, 1.0);
    final remaining = (widget.totalBytes - widget.usedBytes)
        .clamp(0, widget.totalBytes > 0 ? widget.totalBytes : 0);
    final updatedAt = widget.updatedAt ?? '';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadow,
            blurRadius: 24,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          // 左侧：浅蓝环形进度（入场绘制动效），百分比文字置于环内
          SizedBox(
            width: 84,
            height: 84,
            child: AnimatedBuilder(
              animation: _drawProgress,
              builder: (context, child) => CustomPaint(
                painter: _RingPainter(
                  percent: percent * _drawProgress.value,
                  trackColor: AppColors.primarySoft,
                  arcColor: AppColors.primary,
                ),
                child: child,
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${(percent * 100).floor()}%',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.5,
                        height: 1,
                        color: AppColors.ink,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.used,
                      style: TextStyle(fontSize: 10, color: AppColors.ink3),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          // 右侧：容量信息
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  l10n.storageSpace,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                _StatRow(label: l10n.usedSpace, value: formatBytes(widget.usedBytes)),
                _StatRow(label: l10n.totalCapacity, value: formatBytes(widget.totalBytes)),
                _StatRow(label: l10n.freeSpace, value: formatBytes(remaining)),
                if (updatedAt.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    l10n.updatedAt(updatedAt),
                    style: TextStyle(fontSize: 10.5, color: AppColors.ink3),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 环形进度画笔
class _RingPainter extends CustomPainter {
  final double percent;
  final Color trackColor;
  final Color arcColor;

  _RingPainter({
    required this.percent,
    required this.trackColor,
    required this.arcColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.09;
    final rect = Rect.fromLTWH(
        stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    // 轨道（浅蓝柔底）
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = trackColor;
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2, false, track);
    // 进度弧（品牌蓝，自 12 点方向顺时针）
    if (percent > 0) {
      final arc = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = arcColor;
      canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * percent, false, arc);
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.percent != percent ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.arcColor != arcColor;
}

/// 容量信息行（左标签右数值）
class _StatRow extends StatelessWidget {
  final String label;
  final String value;

  const _StatRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 12, color: AppColors.ink3),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// 胶囊主按钮（全宽）
class PillButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;

  const PillButton({
    super.key,
    required this.label,
    this.onPressed,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: loading ? null : onPressed,
        child: loading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: Colors.white,
                ),
              )
            : Text(label),
      ),
    );
  }
}

/// 幽灵按钮（描边胶囊）
class GhostButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  const GhostButton({
    super.key,
    required this.label,
    required this.icon,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 16, color: AppColors.ink2),
        label: Text(
          label,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.ink2,
          backgroundColor: AppColors.surface,
          side: BorderSide(color: AppColors.line),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontSize: 13),
        ),
      ),
    );
  }
}

/// 居中弹窗统一外壳：圆角 24 + surface 底 + 顶部手柄
///
/// 与 App 更新提示弹窗风格统一，供确认 / 输入及各类页面弹窗复用。
/// [header] 标题区（可选，如标题 / 图标 + 标题行）；[content] 弹窗主体；
/// [actions] 底部按钮（横向等宽排列，按钮间间隔 12）。
class AppDialogCard extends StatelessWidget {
  final Widget? header;
  final Widget? content;
  final List<Widget> actions;

  const AppDialogCard({
    super.key,
    this.header,
    this.content,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      constraints: const BoxConstraints(minWidth: 280, maxWidth: 440),
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(pagePad, 14, pagePad, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Center(child: SheetHandle()),
            if (header != null) ...[
              const SizedBox(height: 16),
              header!,
            ],
            if (content != null) ...[
              const SizedBox(height: 14),
              content!,
            ],
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 18),
              Row(
                children: [
                  for (var i = 0; i < actions.length; i++) ...[
                    if (i > 0) const SizedBox(width: 12),
                    Expanded(child: actions[i]),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 统一弹窗按钮：描边（次级）或实心（主色 / 危险红）
class AppDialogButton extends StatelessWidget {
  final String label;

  /// 实心主色按钮（默认 false = 描边次级按钮）
  final bool primary;

  /// 危险操作：实心红按钮（仅 [primary] 生效）
  final bool danger;

  final VoidCallback? onPressed;

  const AppDialogButton({
    super.key,
    required this.label,
    this.primary = false,
    this.danger = false,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    if (primary) {
      return FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: danger ? AppColors.danger : AppColors.primary,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 12),
        ),
        onPressed: onPressed,
        child: Text(label),
      );
    }
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.ink2,
        side: BorderSide(color: AppColors.line),
        padding: const EdgeInsets.symmetric(vertical: 12),
      ),
      onPressed: onPressed,
      child: Text(label),
    );
  }
}

/// 统一确认弹窗（居中，风格与更新提示一致）
/// [danger] 确认按钮用危险红；返回 true 表示确认。
Future<bool> showAppConfirm({
  required BuildContext context,
  required String title,
  required String content,
  String? cancelText,
  String? confirmText,
  bool danger = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AppDialogCard(
      header: Text(
        title,
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: AppColors.ink,
        ),
      ),
      content: Text(
        content,
        style: TextStyle(
          fontSize: 14,
          height: 1.5,
          color: AppColors.ink2,
        ),
      ),
      actions: [
        AppDialogButton(
          label: cancelText ?? l10n.cancel,
          onPressed: () => Navigator.pop(ctx, false),
        ),
        AppDialogButton(
          label: confirmText ?? l10n.ok,
          primary: true,
          danger: danger,
          onPressed: () => Navigator.pop(ctx, true),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// 统一单行输入弹窗（居中，风格与更新提示一致）
/// 返回输入内容（取消返回 null）
///
/// controller 由 [_AppInputDialog] 自持并在其 dispose 中释放，
/// 避免在弹窗退场动画期间提前 dispose 导致框架断言崩溃。
Future<String?> showAppInput({
  required BuildContext context,
  required String title,
  String label = '',
  String? hint,
  String? initial,
  bool autofocus = true,
  String? confirmText,
  TextInputType? keyboardType,
  String? autocomplete, // en web usa un <input> real (gestores de contraseñas)
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _AppInputDialog(
      title: title,
      label: label,
      hint: hint,
      initial: initial,
      autofocus: autofocus,
      confirmText: confirmText ?? l10n.ok,
      keyboardType: keyboardType,
      autocomplete: autocomplete,
    ),
  );
}

/// 输入弹窗主体（StatefulWidget 持有 controller，随弹窗销毁时释放）
class _AppInputDialog extends StatefulWidget {
  final String title;
  final String label;
  final String? hint;
  final String? initial;
  final bool autofocus;
  final String confirmText;
  final TextInputType? keyboardType;
  final String? autocomplete;

  _AppInputDialog({
    required this.title,
    this.label = '',
    this.hint,
    this.initial,
    this.autofocus = true,
    required this.confirmText,
    this.keyboardType,
    this.autocomplete,
  });

  @override
  State<_AppInputDialog> createState() => _AppInputDialogState();
}

class _AppInputDialogState extends State<_AppInputDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initial ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    Navigator.pop(context, _controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AppDialogCard(
      header: Text(
        widget.title,
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: AppColors.ink,
        ),
      ),
      content: kIsWeb && widget.autocomplete != null
          ? InputDecorator(
              decoration: appFieldDecoration(widget.label),
              child: SizedBox(
                height: 22,
                child: NativeInput(
                  controller: _controller,
                  autocomplete: widget.autocomplete!,
                  obscure: false,
                  placeholder: widget.hint ?? '',
                  style: TextStyle(fontSize: 15, color: AppColors.ink),
                  autofocus: widget.autofocus,
                  label: widget.label,
                  onSubmitted: (_) => _submit(),
                ),
              ),
            )
          : TextField(
              controller: _controller,
              autofocus: widget.autofocus,
              keyboardType: widget.keyboardType,
              decoration: appFieldDecoration(widget.label, hint: widget.hint),
              onSubmitted: (_) => _submit(),
            ),
      actions: [
        AppDialogButton(
          label: l10n.cancel,
          onPressed: () => Navigator.pop(context),
        ),
        AppDialogButton(
          label: widget.confirmText,
          primary: true,
          onPressed: _submit,
        ),
      ],
    );
  }
}

/// 分区标签（灰色小标题 + 右侧内容）
class SectionHeader extends StatelessWidget {
  final String title;
  final String? count;
  final Widget? trailing;

  const SectionHeader({super.key, required this.title, this.count, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text.rich(
            TextSpan(
              text: title,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.ink3,
                letterSpacing: 0.3,
              ),
              children: [
                if (count != null)
                  TextSpan(
                    text: ' · $count',
                    style: const TextStyle(
                        fontSize: 11, fontWeight: FontWeight.w400),
                  ),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// 列表行（瓦片 + 标题 + 元信息 + 尾部）
class FileRow extends StatelessWidget {
  final int type;
  final String name;
  final String meta;
  final bool selected;
  final VoidCallback? onTap;
  final GestureLongPressStartCallback? onLongPress;
  final Widget? trailing;
  final Widget? leading;

  const FileRow({
    super.key,
    required this.type,
    required this.name,
    required this.meta,
    this.selected = false,
    this.onTap,
    this.onLongPress,
    this.trailing,
    this.leading,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onLongPressStart: onLongPress,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 2),
        decoration: BoxDecoration(
          color: selected ? AppColors.primarySoft : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            if (leading != null)
              leading!
            else
              FileTile(type: type, name: name),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w500,
                        color: AppColors.ink),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    meta,
                    style: TextStyle(fontSize: 12, color: AppColors.ink3),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 4),
              trailing!,
            ],
          ],
        ),
        ),
      ),
    );
  }
}

/// 圆形多选/单选项
class RoundCheck extends StatelessWidget {
  final bool on;

  const RoundCheck({super.key, required this.on});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: on ? AppColors.primary : AppColors.surface,
        border: Border.all(
          color: on ? AppColors.primary : AppColors.line,
          width: 1.8,
        ),
      ),
      child: on
          ? const Icon(Icons.check, size: 14, color: Colors.white)
          : null,
    );
  }
}

/// 空状态（柔和品牌光环 + 可选的行动按钮）
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 柔和品牌光环
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 34, color: AppColors.primary),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: AppColors.ink,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 5),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: AppColors.ink3),
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 18),
              GestureDetector(
                onTap: onAction,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 22, vertical: 9),
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add, size: 16, color: AppColors.primary),
                      const SizedBox(width: 5),
                      Text(
                        actionLabel!,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 排序选项（value 空串表示默认排序）
class SortOption {
  final String value;
  final String label;

  const SortOption(this.value, this.label);
}

/// 排序胶囊（复用存储页样式：胶囊 + 底部弹层选择 + 升降序切换）
class SortChip extends StatelessWidget {
  final List<SortOption> options;

  /// 当前选中值
  final String value;

  /// 当前升降序：'asc' / 'desc' / 空
  final String direction;

  /// 是否展示升降序切换项（如「按是否过期」等无方向概念时置 false）
  final bool enableDirection;

  /// 选择新排序方式（外部负责刷新）
  final ValueChanged<String> onChanged;

  /// 切换升降序（外部负责翻转与刷新）
  final VoidCallback? onToggleDirection;

  const SortChip({
    super.key,
    required this.options,
    required this.value,
    this.direction = '',
    this.enableDirection = true,
    required this.onChanged,
    this.onToggleDirection,
  });

  String get _label {
    final label = options
        .firstWhere((o) => o.value == value,
            orElse: () => options.first)
        .label;
    if (!enableDirection || direction.isEmpty) return label;
    return '$label ${direction == 'asc' ? '↑' : '↓'}';
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        if (useToolbar(context)) {
          showActionMenu(context, menuAnchor(context), [
            for (final o in options)
              (
                icon: o.value == value ? Icons.check : Icons.sort,
                label: o.label,
                onTap: () => onChanged(o.value),
                danger: false
              ),
            if (enableDirection && value.isNotEmpty)
              (
                icon: Icons.swap_vert,
                label: direction == 'desc'
                    ? l10n.switchToAscending
                    : l10n.switchToDescending,
                onTap: () => onToggleDirection?.call(),
                danger: false
              ),
          ]);
          return;
        }
        showAppSheet(
          context: context,
          builder: (sheetCtx) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 12),
                const SheetHandle(),
                const SizedBox(height: 16),
                Text(l10n.sortBy,
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink)),
                const SizedBox(height: 8),
                ...options.map((o) {
                  final selected = o.value == value;
                  return ListTile(
                    title: Text(o.label, style: const TextStyle(fontSize: 14)),
                    trailing: selected
                        ? Icon(Icons.check,
                            size: 18, color: AppColors.primary)
                        : null,
                    onTap: () {
                      Navigator.pop(sheetCtx);
                      onChanged(o.value);
                    },
                  );
                }),
                if (enableDirection && value.isNotEmpty)
                  ListTile(
                    title: Text(
                        direction == 'desc' ? l10n.switchToAscending : l10n.switchToDescending,
                        style: const TextStyle(fontSize: 14)),
                    trailing: Text(
                        direction == 'desc' ? '↓' : '↑',
                        style: TextStyle(
                            fontSize: 14, color: AppColors.ink3)),
                    onTap: () {
                      Navigator.pop(sheetCtx);
                      onToggleDirection?.call();
                    },
                  ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        height: 48,
        child: Center(
          widthFactor: 1,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.line),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.swap_vert, size: 14, color: AppColors.ink2),
                const SizedBox(width: 4),
                Text(_label,
                    style: TextStyle(fontSize: 12, color: AppColors.ink2)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 列表 / 网格项入场动效：一次性 8px 上浮淡入（首帧执行，不做持续动画）。
/// 列表滚离顶部后新构建的项直接显示，滚动时不反复淡入
class ItemEnter extends StatelessWidget {
  final Widget child;

  const ItemEnter({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final position = Scrollable.maybeOf(context)?.position;
    final scrolled =
        position != null && position.hasPixels && position.pixels > 0;
    return TweenAnimationBuilder<double>(
      // begin 只在首次构建时生效
      tween: Tween(begin: scrolled ? 1 : 0, end: 1),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 10 * (1 - t)),
          child: child,
        ),
      ),
    );
  }
}

/// 分组卡片（设置项容器）
class GroupCard extends StatelessWidget {
  final List<Widget> children;

  const GroupCard({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadow,
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}

/// 设置行（彩色小图标 + 标签 + 尾部值 + 箭头）
class SettingRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String label;
  /// 非空时为开关行：右侧显示开关而非箭头
  final bool? toggled;
  final VoidCallback? onTap;
  final bool danger;

  const SettingRow({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.label,
    this.toggled,
    this.onTap,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.line)),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: iconColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w500,
                    color: danger ? AppColors.danger : AppColors.ink,
                  ),
                ),
              ),
              if (toggled == null)
                Icon(Icons.chevron_right, size: 20, color: AppColors.ink3)
              else
                SizedBox(
                  height: 34,
                  child: Switch(
                    value: toggled!,
                    onChanged: onTap == null ? null : (_) => onTap!(),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    activeThumbColor: Colors.white,
                    activeTrackColor: AppColors.primary,
                    inactiveThumbColor: Colors.white,
                    inactiveTrackColor: AppColors.line,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 文件详情底部弹窗（数据来自 /file/info，extended 模式）
Future<void> showFileDetailSheet(
    BuildContext context, String uri, String name) {
  return showAppSheet(
    context: context,
    isScrollControlled: true,
    builder: (_) => FileDetails(uri: uri, name: name),
  );
}

/// 文件详情内容
class FileDetails extends StatefulWidget {
  final String uri;
  final String name;

  /// 提供时在顶部显示缩略图（桌面端右侧面板）
  final FileItemModel? file;

  const FileDetails(
      {super.key, required this.uri, required this.name, this.file});

  @override
  State<FileDetails> createState() => _FileDetailsState();
}

class _FileDetailsState extends State<FileDetails> {
  Map<String, dynamic>? _info;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final info = await FileApi.getFileInfo(widget.uri, extended: true);
      if (!mounted) return;
      setState(() {
        _info = info;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = errorText(e, l10n.loadDetailsFailed);
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // 高度受限 + 可滚动：任何类型 / 长路径 / 多元数据都不会溢出边界
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: widget.file != null
              ? double.infinity
              : MediaQuery.of(context).size.height * 0.75,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(pagePad, 12, pagePad, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.file != null)
                Center(child: GridThumb(file: widget.file!, size: 180))
              else
                const Center(child: SheetHandle()),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      (_info?['type'] ?? 0) == 1
                          ? Icons.folder_outlined
                          : Icons.insert_drive_file_outlined,
                      size: 22,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                      child: CircularProgressIndicator(strokeWidth: 3)),
                )
              else if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: Text(_error!,
                        style: TextStyle(fontSize: 13, color: AppColors.ink3)),
                  ),
                )
              else ...[
                _buildDetails(_info!),
                FileDetailExtras(
                    uri: widget.uri,
                    name: widget.name,
                    info: _info!,
                    onChanged: _load),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetails(Map<String, dynamic> info) {
    final isDir = info['type'] == 1;
    final ext = widget.name.contains('.')
        ? widget.name.split('.').last.toUpperCase()
        : '';
    // 文件夹自身 size 恒为 0，实际大小在 folder_summary
    final summary = info['folder_summary'];
    var size = formatBytes((info['size'] ?? 0) as int);
    if (isDir && summary is Map) {
      size = formatBytes((summary['size'] ?? 0) as int);
      // 子项过多时服务端只统计了一部分
      if (summary['completed'] == false) size = '≥ $size';
    }
    final rows = <(String, String)>[
      (l10n.type, isDir ? l10n.folder : (ext.isNotEmpty ? l10n.fileOfType(ext) : l10n.file)),
      (l10n.size, size),
      (l10n.createdTime, formatTime(info['created_at'])),
      (l10n.modifiedTime, formatTime(info['updated_at'])),
      (l10n.path, info['path']?.toString() ?? widget.uri),
      (l10n.shareStatus, info['shared'] == true ? l10n.shared : l10n.notShared),
    ];
    // 扩展信息：上传者 / 存储策略（若有）
    final extInfo = info['extended_info'];
    if (extInfo is Map) {
      final entities = extInfo['entities'];
      if (entities is List && entities.isNotEmpty) {
        final first = entities.first;
        if (first is Map) {
          final cb = first['created_by'];
          if (cb is Map && cb['nickname'] != null) {
            rows.add((l10n.uploadedBy, cb['nickname'].toString()));
          }
        }
      }
      final sp = extInfo['storage_policy'];
      if (sp is Map && sp['name'] != null) {
        rows.add((l10n.storagePolicy, sp['name'].toString()));
      }
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (label, value) in rows)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.line)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 72,
                  child: Text(label,
                      style: TextStyle(fontSize: 13, color: AppColors.ink3)),
                ),
                Expanded(
                  child: Text(value,
                      style:
                          TextStyle(fontSize: 13.5, color: AppColors.ink)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// 列表用的短日期：按界面语言排版，非今年时带年份
String formatDate(String? time) {
  final d = DateTime.tryParse(time ?? '')?.toLocal();
  if (d == null) return '';
  final locale = l10n.localeName;
  return (d.year == DateTime.now().year
          ? DateFormat.MMMd(locale)
          : DateFormat.yMMMd(locale))
      .format(d);
}

/// ISO8601 → 本地可读时间
String formatTime(Object? time) {
  if (time == null) return '-';
  final dt = DateTime.tryParse(time.toString());
  if (dt == null) return time.toString();
  final l = dt.toLocal();
  String two(int v) => v.toString().padLeft(2, '0');
  return '${l.year}-${two(l.month)}-${two(l.day)} '
      '${two(l.hour)}:${two(l.minute)}:${two(l.second)}';
}

/// 快捷操作行
class QuickAction extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color bg;
  final String label;
  final VoidCallback onTap;

  const QuickAction({
    required this.icon,
    required this.color,
    required this.bg,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 21, color: color),
            ),
            const SizedBox(width: 14),
            Text(
              label,
              style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: AppColors.ink),
            ),
          ],
        ),
      ),
    );
  }
}

/// 首次加载时的静态占位：按列表或网格的形状排布
class FileSkeleton extends StatelessWidget {
  final bool grid;

  const FileSkeleton({super.key, this.grid = false});

  Widget _bar(double width, double height) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: AppColors.line,
          borderRadius: BorderRadius.circular(height > 20 ? 12 : 5),
        ),
      );

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    const padding = EdgeInsets.fromLTRB(pagePad, 12, pagePad, 0);
    return Semantics(
      label: l10n.loading,
      child: grid
          ? GridView.builder(
              padding: padding,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: fileGridDelegate(context),
              itemCount: 12,
              itemBuilder: (_, __) => Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [_bar(64, 64), const SizedBox(height: 10), _bar(72, 10)],
              ),
            )
          : ListView.builder(
              padding: padding,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: 8,
              itemBuilder: (_, i) => Padding(
                padding:
                    const EdgeInsets.symmetric(vertical: 11, horizontal: 2),
                child: Row(children: [
                  _bar(44, 44),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _bar(i.isEven ? 180 : 130, 12),
                      const SizedBox(height: 8),
                      _bar(72, 10),
                    ],
                  ),
                ]),
              ),
            ),
    );
  }
}
