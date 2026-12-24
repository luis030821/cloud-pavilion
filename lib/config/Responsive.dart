import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cloudpavilion/config/AppTheme.dart';

/// 布局由窗口宽度决定：手机 < 600 ≤ 平板 < 1024 ≤ 桌面
bool isCompact(BuildContext context) => MediaQuery.sizeOf(context).width < 600;
bool isExpanded(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= 1024;

/// 交互由平台决定：桌面系统用鼠标键盘（单击选中 / 双击打开 / 右键菜单）
bool get isDesktopOS => switch (defaultTargetPlatform) {
      TargetPlatform.linux ||
      TargetPlatform.windows ||
      TargetPlatform.macOS =>
        true,
      _ => false,
    };

/// 文件页使用顶部工具栏 + 表格（而非手机的底部操作栏 + 悬浮按钮）
bool useToolbar(BuildContext context) => isDesktopOS || !isCompact(context);

/// 限制内容宽度并居中，避免表单 / 列表在宽屏上被拉满
class PageWidth extends StatelessWidget {
  final double maxWidth;
  final Widget child;

  const PageWidth({super.key, this.maxWidth = 1100, required this.child});

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return ColoredBox(
      color: AppColors.bg,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: child,
        ),
      ),
    );
  }
}

/// 打开二级页面：宽屏在侧边栏右侧打开；手机与 [fullWindow]（预览）占满窗口
Future<T?> openPage<T>(BuildContext context, Widget page,
    {double maxWidth = 1100, bool fullWindow = false}) {
  return Navigator.of(context, rootNavigator: fullWindow || isCompact(context))
      .push<T>(MaterialPageRoute(
          builder: (_) => PageWidth(maxWidth: maxWidth, child: page)));
}

/// 手机：底部弹层；平板：限宽居中的底部弹层；桌面：居中对话框
Future<T?> showAppSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
}) {
  if (isExpanded(context)) {
    return showDialog<T>(
      context: context,
      builder: (ctx) => Dialog(
        constraints: const BoxConstraints(minWidth: 280, maxWidth: 440),
        child: builder(ctx),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: isScrollControlled,
    backgroundColor: AppColors.surface,
    constraints: const BoxConstraints(maxWidth: 560),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: builder,
  );
}

typedef MenuAction = ({
  IconData icon,
  String label,
  VoidCallback onTap,
  bool danger
});

/// 在 [position]（全局坐标）处弹出操作菜单
Future<void> showActionMenu(
    BuildContext context, Offset position, List<MenuAction> actions) async {
  final overlay =
      Overlay.of(context, rootOverlay: true).context.findRenderObject()!
          as RenderBox;
  final action = await showMenu<MenuAction>(
    context: context,
    useRootNavigator: true,
    color: AppColors.surface,
    surfaceTintColor: Colors.transparent,
    position: RelativeRect.fromRect(
        position & Size.zero, Offset.zero & overlay.size),
    items: [
      for (final a in actions)
        PopupMenuItem(
          value: a,
          height: 40,
          child: Row(
            children: [
              Icon(a.icon,
                  size: 18, color: a.danger ? AppColors.danger : AppColors.ink2),
              const SizedBox(width: 12),
              Flexible(
                child: Text(a.label,
                    style: TextStyle(
                        fontSize: 14,
                        color: a.danger ? AppColors.danger : AppColors.ink)),
              ),
            ],
          ),
        ),
    ],
  );
  action?.onTap();
}

/// 菜单弹出位置：触发控件的左下角
Offset menuAnchor(BuildContext context) {
  final box = context.findRenderObject()! as RenderBox;
  return box.localToGlobal(Offset(0, box.size.height + 4));
}

/// 文件网格：手机固定 3 列，宽屏按宽度自动增减列数
SliverGridDelegate fileGridDelegate(BuildContext context,
    {bool gallery = false}) {
  if (isCompact(context)) {
    return SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: 3,
      mainAxisSpacing: gallery ? 4 : 14,
      crossAxisSpacing: gallery ? 4 : 12,
      childAspectRatio: gallery ? 1 : 0.82,
    );
  }
  return gallery
      ? const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 190, mainAxisSpacing: 4, crossAxisSpacing: 4)
      : const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 140,
          mainAxisExtent: 136,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8);
}
