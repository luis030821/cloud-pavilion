import 'package:flutter/foundation.dart';
import 'package:cloudpavilion/page/tools/notices.dart';
import 'package:flutter/material.dart';
import 'package:cloudpavilion/api/FileApi.dart';
import 'package:cloudpavilion/page/tools/FolderPicker.dart';
import 'package:cloudpavilion/page/tools/upload_plan.dart';
import 'package:cloudpavilion/util/SharedFiles.dart';
import 'package:cloudpavilion/util/UploadManager.dart';
import 'package:cloudpavilion/config/Responsive.dart';
import 'package:cloudpavilion/config/AppTheme.dart';
import 'package:cloudpavilion/page/index/account.dart';
import 'package:cloudpavilion/page/index/category.dart';
import 'package:cloudpavilion/page/index/download.dart';
import 'package:cloudpavilion/page/index/gallery.dart';
import 'package:cloudpavilion/util/PhotoBackup.dart';
import 'package:cloudpavilion/page/index/index.dart';
import 'package:cloudpavilion/page/index/shares.dart';
import 'package:cloudpavilion/page/index/SideBar.dart';
import 'package:cloudpavilion/page/index/trash.dart';
import 'package:cloudpavilion/util/UpdateChecker.dart';
import 'package:cloudpavilion/l10n/l10n.dart';

/// 底部通栏导航：纯白底色，选中态柔和浅蓝圆角按钮
class Bottom extends StatefulWidget {
  Bottom({super.key});

  @override
  State<Bottom> createState() => _BottomState();
}

class _BottomState extends State<Bottom> with WidgetsBindingObserver {
  // 页面控制器
  PageController _pageController = PageController();
  final _navigator = GlobalKey<NavigatorState>();
  var _selectedIndex = 0;
  // 多选模式下隐藏底部导航，避免双层底栏
  bool _hideNav = false;
  // 进入「用户」页次数（用于重播容量卡入场动画）
  int _accountTick = 0;
  // 侧边栏进入「文件」/「电脑」时回到根目录（下标即页码）
  final _toRoot = [ValueNotifier(0), ValueNotifier(0)];

  @override
  void initState() {
    super.initState();
    // 启动后静默检查更新（24h 冷却，失败不打扰）
    UpdateChecker.check(context: context);
    WidgetsBinding.instance.addObserver(this);
    galleryInNav.addListener(_onGalleryNav);
    loadGalleryNav();
    WidgetsBinding.instance.addPostFrameCallback((_) => _receiveShares());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    galleryInNav.removeListener(_onGalleryNav);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _receiveShares();
  }

  /// 相册是否在导航栏（0 / 1）：插在「分类」之前，其后的页码顺延
  int _g = 0;

  void _onGalleryNav() {
    final g = PhotoBackup.supported && galleryInNav.value ? 1 : 0;
    if (g == _g || !mounted) return;
    // 停留在原来的页面；移除相册页时回到「分类」（同一下标）
    var index = _selectedIndex;
    if (g > _g ? index >= 2 : index > 2) index += g - _g;
    setState(() {
      _g = g;
      _selectedIndex = index;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _pageController.jumpToPage(index);
    });
  }

  bool _receiving = false;

  /// 其他应用分享来的文件：选择目录后上传，取消则丢弃副本
  Future<void> _receiveShares() async {
    if (_receiving ||
        kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    _receiving = true;
    try {
      final files = await pendingShares();
      if (files.isEmpty || !mounted) return;
      final pick = await FolderPicker.pick(context,
          startUri: FileApi.myRootUri,
          allowCopy: false,
          title: l10n.uploadTo,
          confirmLabel: l10n.uploadHere);
      // 选择期间登出：保留文件，下次登录再问
      if (!mounted) return;
      final ask = conflictDialog(context);
      final planned = pick == null
          ? <PlannedUpload>[]
          : await planUploads(
              pick.uri,
              [
                for (final file in files)
                  (
                    name: file.uri.pathSegments.last,
                    path: file.path,
                    size: await file.length(),
                    bytes: null,
                    dir: ''
                  ),
              ],
              ask);
      if (!mounted) return;
      for (final file in files) {
        final p = planned.where((p) => p.file.path == file.path).firstOrNull;
        // 取消或选择跳过：丢弃副本
        if (p == null) {
          await file.parent.delete(recursive: true);
          continue;
        }
        final queued = await claimShare(file);
        UploadManager.instance.startUpload(
          name: p.name,
          uri: p.uri,
          sourcePath: queued.path,
          size: p.file.size,
          previous: p.previous,
        );
      }
      if (planned.isNotEmpty && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(transferSnack(context, l10n.uploadsAdded(planned.length),
                upload: true));
      }
    } catch (e) {
      // 文件仍留在 shared/，下次回到应用时重试
      debugPrint('share: $e');
    } finally {
      _receiving = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    // 订阅主题：深浅色切换时重建导航与各 Tab
    Theme.of(context);
    final compact = isCompact(context);
    final g = _g;
    final tabs = <SideBarItem>[
      (icon: Icons.cloud_outlined, label: l10n.tabFiles, page: 0),
      (icon: Icons.computer_outlined, label: l10n.tabComputer, page: 1),
      if (g == 1)
        (icon: Icons.photo_library_outlined, label: l10n.tabGallery, page: 2),
      (icon: Icons.category_outlined, label: l10n.tabCategories, page: 2 + g),
      (
        icon: Icons.account_circle_outlined,
        label: l10n.tabAccount,
        page: 3 + g
      ),
    ];
    if (compact && _selectedIndex >= tabs.length) {
      // 窗口缩窄到手机布局：侧边栏独有的页面不再可用，回到首页
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _selectedIndex >= tabs.length) _switch(0);
      });
    }
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Row(
        children: [
          if (!compact)
            SideBar(
              items: [
                ...tabs.take(3 + g),
                (
                  icon: Icons.import_export,
                  label: l10n.tabTransfers,
                  page: 4 + g
                ),
                (icon: Icons.link, label: l10n.myShares, page: 5 + g),
                (icon: Icons.delete_outline, label: l10n.trash, page: 6 + g),
              ],
              accountPage: tabs.last.page,
              selected: _selectedIndex,
              onSelect: _switch,
            ),
          // 固定 key：窗口跨越断点时保留各页面状态
          Expanded(
            key: const ValueKey('content'),
            // 内层导航：宽屏的二级页面在侧边栏右侧打开
            child: NavigatorPopHandler(
              onPopWithResult: (_) => _navigator.currentState?.maybePop(),
              child: Navigator(
                key: _navigator,
                onDidRemovePage: (_) {},
                pages: [MaterialPage(child: _buildPages(compact))],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: !compact || (_hideNav && !isDesktopOS)
          ? null
          : Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                boxShadow: const [
                  BoxShadow(
                    color: AppColors.shadow,
                    blurRadius: 24,
                    offset: Offset(0, -8),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      for (final t in tabs)
                        _NavItem(
                          icon: t.icon,
                          label: t.label,
                          active: _selectedIndex == t.page,
                          onTap: () => _switch(t.page),
                        ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildPages(bool compact) {
    return ValueListenableBuilder(
      valueListenable: galleryBusy,
      builder: (context, busy, _) => PageView(
      controller: _pageController,
      // 宽屏由侧边栏切换，不做横向滑动；相册捏合 / 框选时也锁定
      physics:
          compact && !busy ? null : const NeverScrollableScrollPhysics(),
      onPageChanged: _onPageChanged,
      children: [
        Index(
            onSelectionChanged: _onSelectionChanged,
            toRoot: _toRoot[0],
            active: _selectedIndex == 0),
        Index(
            onSelectionChanged: _onSelectionChanged,
            computer: true,
            toRoot: _toRoot[1],
            active: _selectedIndex == 1),
        if (_g == 1) const PageWidth(child: GalleryPage()),
        // 固定 key：相册页插入 / 移除时保留后面页面的状态
        const PageWidth(key: ValueKey('categories'), child: CategoryPage()),
        PageWidth(
            key: const ValueKey('account'),
            maxWidth: 720,
            child: Account(replayTick: _accountTick)),
        if (!compact) ...[
          PageWidth(maxWidth: 900, child: Download()),
          const PageWidth(child: SharesPage()),
          const PageWidth(child: TrashPage()),
        ],
      ],
      ),
    );
  }

  /// 存储页多选状态变化时隐藏/显示底部导航
  void _onSelectionChanged(bool selected) {
    if (mounted) setState(() => _hideNav = selected);
  }

  /// 页面切换回调：同步选中态，并在进入「用户」页时递增重播计数
  void _onPageChanged(int index) {
    setState(() {
      _selectedIndex = index;
      if (index == 3 + _g) _accountTick++;
    });
  }

  void _switch(int index) {
    // 关闭右侧已打开的二级页面
    _navigator.currentState?.popUntil((route) => route.isFirst);
    if (!isCompact(context) && index < _toRoot.length) _toRoot[index].value++;
    setState(() => _selectedIndex = index);
    // 直接跳转到目标页，跳过中间页面遍历，避免逐页滑动卡顿
    _pageController.jumpToPage(index);
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 48,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(
            color: active ? AppColors.primarySoft : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                active ? _activeIcon : icon,
                size: 22,
                color: active ? AppColors.primary : AppColors.ink3,
              ),
              const SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  color: active ? AppColors.primary : AppColors.ink3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData get _activeIcon {
    switch (icon) {
      case Icons.cloud_outlined:
        return Icons.cloud;
      case Icons.computer_outlined:
        return Icons.computer;
      case Icons.photo_library_outlined:
        return Icons.photo_library;
      case Icons.category_outlined:
        return Icons.category;
      default:
        return Icons.account_circle;
    }
  }
}
