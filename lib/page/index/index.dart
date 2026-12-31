import 'package:flutter/foundation.dart' show kIsWeb, ValueListenable;
import 'package:cloudpavilion/page/tools/notices.dart';
import 'dart:async';
import 'dart:convert';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart' hide FileType;
import 'package:flutter/material.dart';
import 'package:cloudpavilion/config/Responsive.dart';
import 'package:cloudpavilion/api/FileApi.dart';
import 'package:cloudpavilion/api/WorkflowApi.dart';
import 'package:cloudpavilion/config/AppTheme.dart';
import 'package:cloudpavilion/config/AppWidgets.dart';
import 'package:cloudpavilion/config/FileTable.dart';
import 'package:cloudpavilion/enums/FileType.dart';
import 'package:cloudpavilion/model/FileItemModel.dart';
import 'package:cloudpavilion/model/FileListPage.dart';
import 'package:cloudpavilion/page/index/FileSelectionMixin.dart';
import 'package:cloudpavilion/page/index/SideBar.dart';
import 'package:cloudpavilion/page/index/offline.dart';
import 'package:cloudpavilion/page/index/download.dart';
import 'package:cloudpavilion/page/index/search.dart';
import 'package:cloudpavilion/page/preview/AudioPlayerPage.dart';
import 'package:cloudpavilion/page/preview/PreviewPage.dart';
import 'package:cloudpavilion/page/tools/AddShareLink.dart';
import 'package:cloudpavilion/page/tools/FolderPicker.dart';
import 'package:cloudpavilion/page/tools/OfflineDownloadPage.dart';
import 'package:cloudpavilion/page/tools/SyncFoldersPage.dart';
import 'package:cloudpavilion/page/tools/upload_plan.dart';
import '../../util/AudioPlayerService.dart';
import '../../util/DownloadManager.dart';
import '../../util/ErrorText.dart';
import '../../util/Pins.dart';
import '../../util/SpUtils.dart';
import '../../util/SyncManager.dart';
import '../../util/UploadManager.dart';
import '../../util/WorkflowTaskManager.dart';
import 'package:cloudpavilion/l10n/l10n.dart';

/// 存储主页（列表 / 网格 / 多选）
/// 存储页视图：列表 / 网格 / 画廊（画廊为纯缩略图墙，全局共用）
enum _View { list, grid, gallery }

class Index extends StatefulWidget {
  /// 多选状态变化回调（用于隐藏底部主导航栏）
  final ValueChanged<bool>? onSelectionChanged;

  /// 「电脑」模式：只浏览各电脑的同步文件夹（Computer 目录）
  final bool computer;

  /// 是否为当前显示的标签页：页面常驻内存，后台时不响应返回键与快捷键
  final bool active;

  /// 每次变化即回到根目录（从侧边栏进入时）
  final ValueListenable<int>? toRoot;

  Index({
    super.key,
    this.onSelectionChanged,
    this.computer = false,
    this.active = true,
    this.toRoot,
  });

  @override
  State<Index> createState() => _IndexState();
}

class _IndexState extends State<Index>
    with AutomaticKeepAliveClientMixin, FileSelectionMixin<Index> {
  late List<FileItemModel> currentList = [];

  /// 有文件正拖在窗口上方
  bool _dragging = false;

  /// 首次加载尚无任何内容：显示加载中而不是「空文件夹」
  bool _loading = true;

  /// 目录从未加载成功时的错误：显示错误与重试而不是「空文件夹」
  String? _loadError;

  /// 目录切换序号：丢弃切换前发出的请求结果
  int _nav = 0;

  /// 当前列表所属的目录与层级（切换时播放过渡动画，层级决定方向）
  String _shownUri = '';
  int _shownDepth = 0;
  bool _forward = true;

  void _markShown() {
    final uri = currentFolderUri;
    if (uri == _shownUri) return;
    _forward = _folderStack.length >= _shownDepth;
    _shownUri = uri;
    _shownDepth = _folderStack.length;
  }

  String get _order => '$_orderBy|$_orderDirection';

  String get _rootUri =>
      widget.computer ? FileApi.computerRootUri : FileApi.myRootUri;

  /// 浏览位置的持久化 key（「电脑」与「存储」互不影响）
  @override
  String get menuKey => widget.computer ? 'computerMenu' : 'currentMenu';
  String get _stackKey => widget.computer ? 'computerStack' : 'folderStack';

  /// 「电脑」的前两层（电脑列表 / 某台电脑）不属于任何同步文件夹
  bool get _outsideSync => widget.computer && _folderStack.length < 2;

  void _openSyncFolders() => openPage(context, const SyncFoldersPage());
  // 视图与排序
  bool _isGridView = false;
  // 画廊模式（纯缩略图墙，全局共用）
  bool _isGallery = false;
  String _orderBy = '';
  String _orderDirection = '';
  // 文件夹导航栈（用于面包屑与返回上级）
  final List<FileItemModel> _folderStack = [];

  /// 下一页游标（游标分页；空串表示已到末页）
  String _nextToken = '';
  /// 列表总条数（服务端 pagination 返回值，0 表示未知）
  int _totalItems = 0;
  /// 是否正在加载下一页（防重复触发）
  bool _loadingMore = false;

  /// 是否还有更多文件可加载
  bool get _hasMore => _nextToken.isNotEmpty;

  /// 当前生效的视图
  _View get _currentView {
    if (_isGallery) return _View.gallery;
    return _isGridView ? _View.grid : _View.list;
  }

  /// 视图切换图标：显示「下一档」的图标（列表→网格→画廊→列表）
  IconData get _viewIcon {
    switch (_currentView) {
      case _View.list:
        return Icons.grid_view_outlined;
      case _View.grid:
        return Icons.photo_library_outlined;
      case _View.gallery:
        return Icons.view_list_outlined;
    }
  }

  @override
  ValueChanged<bool>? get onSelectionChanged => widget.onSelectionChanged;

  /// 批量操作完成后的列表刷新
  @override
  void afterAction() => _refresh();

  @override
  List<FileItemModel> get visibleItems => currentList;

  @override
  String get currentFolderUri =>
      _folderStack.isEmpty ? _rootUri : _folderStack.last.path;

  @override
  void openItem(FileItemModel obj) => _openFile(obj);

  @override
  void didUpdateWidget(covariant Index oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) pageFocus.requestFocus();
  }

  @override
  List<MenuAction> fileActions() {
    final items = selected.toList();
    final actions = super.fileActions();
    // 压缩 / 解压置于「删除」之前
    actions.insertAll(actions.length - 1, [
      (
        icon: Icons.archive_outlined,
        label: l10n.compressToZip,
        onTap: _batchCompress,
        danger: false
      ),
      if (items.any((e) => _isArchiveFile(e.name)))
        (
          icon: Icons.unarchive_outlined,
          label: l10n.extract,
          onTap: _batchExtract,
          danger: false
        ),
    ]);
    return actions;
  }

  /// 上传结束后待执行的刷新
  Timer? _uploadRefresh;

  // 控件被创建的时候，会执行 initState
  @override
  void initState() {
    super.initState();
    // 文件夹打包下载（服务器压缩后自动下载）
    onFolderDownload = _downloadFolder;
    // 首次创建前就从侧边栏进入：丢弃上次的浏览位置
    if ((widget.toRoot?.value ?? 0) > 0) {
      SpUtils.setString(menuKey, '');
      SpUtils.setString(_stackKey, '');
    }
    widget.toRoot?.addListener(_goRoot);
    getRootFileList();
    _loadGridView();
    // 上传任务结束（完成/失败/取消）时刷新当前目录列表。
    // 监听 listChanged 而非 UploadManager 本身：后者在进度回调中每 250ms
    // 通知一次，直接监听会让上传期间持续重新拉取整个目录。
    UploadManager.instance.listChanged.addListener(_onUploadChanged);
    // 服务器端压缩/解压任务完成时刷新当前目录列表
    WorkflowTaskManager.instance.addListener(_onWorkflowTaskChanged);
    if (!widget.computer) {
      Pins.open.addListener(_onOpenPin);
      Pins.load();
    }
  }

  void _goRoot() => _jumpToLevel(0);

  /// 打开收藏的文件夹（来自侧边栏或根目录的收藏栏）
  void _onOpenPin() {
    final pin = Pins.open.value;
    if (pin == null) return;
    Pins.open.value = null;
    exitSelection();
    setState(() => _folderStack
      ..clear()
      ..addAll(Pins.trail(pin)));
    final menu = currentFolderUri;
    SpUtils.setString(menuKey, menu);
    _showFolder(menu);
    _saveFolderStack();
  }

  /// 恢复全局视图模式（列表 / 网格 / 画廊）
  Future<void> _loadGridView() async {
    final values = await Future.wait([
      SpUtils.getBool('gridView'),
      SpUtils.getBool('galleryView'),
    ]);
    if (!mounted) return;
    setState(() {
      if (values[0] != _isGridView) _isGridView = values[0];
      if (values[1] != _isGallery) _isGallery = values[1];
    });
  }

  @override
  void dispose() {
    UploadManager.instance.listChanged.removeListener(_onUploadChanged);
    _uploadRefresh?.cancel();
    Pins.open.removeListener(_onOpenPin);
    widget.toRoot?.removeListener(_goRoot);
    WorkflowTaskManager.instance.removeListener(_onWorkflowTaskChanged);
    super.dispose();
  }

  /// 上传任务结束时刷新当前目录列表。批量上传时每 2 秒最多刷新一次
  void _onUploadChanged() {
    _uploadRefresh ??= Timer(const Duration(seconds: 2), () {
      _uploadRefresh = null;
      if (mounted) _refresh();
    });
  }

  /// 服务器端压缩/解压任务完成时刷新当前目录列表
  void _onWorkflowTaskChanged() {
    if (mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    // 订阅主题：深浅色切换时重建页面与文件图标配色
    Theme.of(context);
    final wide = useToolbar(context);
    return PopScope(
      canPop: !widget.active || (!selectionMode && _folderStack.isEmpty),
      onPopInvokedWithResult: (didPop, result) {
        if (didPop || !widget.active) return;
        if (selectionMode) {
          // 多选模式下返回键优先退出多选
          setSelectionMode(false);
        } else if (_folderStack.isNotEmpty) {
          // 子目录内按系统返回键 → 返回上级
          goUp();
        }
      },
      child: Scaffold(
      backgroundColor: AppColors.bg,
      body: DropTarget(
        enable: widget.active && (kIsWeb || isDesktopOS),
        onDragEntered: (_) => setState(() => _dragging = true),
        onDragExited: (_) => setState(() => _dragging = false),
        onDragDone: _onDrop,
        child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
            border: _dragging
                ? Border.all(color: AppColors.primary, width: 3)
                : null),
        child: buildFileArea(
        active: widget.active,
        child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: pagePad),
            child: _buildHeader(),
          ),
          if (wide && currentList.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: pagePad),
              child: Column(
                children: [
                  buildToolbar(idle: Center(child: _buildSectionHeader())),
                  if (_currentView == _View.list)
                    FileTableHeader(
                      orderBy: _orderBy,
                      direction: _orderDirection,
                      onSort: _setOrder,
                    ),
                ],
              ),
            ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () {
                if (!widget.computer) Pins.load();
                return _refresh();
              },
              child: NotificationListener<ScrollNotification>(
                onNotification: _onScroll,
                child: _FolderTransition(
                // 加载完成后内容同样淡入
                key: ValueKey((_shownUri, currentList.isEmpty && _loading)),
                forward: _forward,
                child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  // 有侧边栏时收藏显示在侧边栏
                  if (!widget.computer &&
                      _folderStack.isEmpty &&
                      isCompact(context))
                    const SliverToBoxAdapter(child: _PinBar()),
                  if (currentList.isNotEmpty && !wide)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(pagePad,
                            _folderStack.isEmpty ? 20 : 0, pagePad, 6),
                        child: _buildSectionHeader(),
                      ),
                    ),
                  if (currentList.isEmpty && _loading)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (currentList.isEmpty && _loadError != null)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: EmptyState(
                        icon: Icons.cloud_off,
                        title: l10n.loadFailed(_loadError!),
                        actionLabel: l10n.retry,
                        onAction: getRootFileList,
                      ),
                    )
                  else if (currentList.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _outsideSync
                          ? EmptyState(
                              icon: Icons.computer_outlined,
                              title: l10n.computerEmpty,
                              subtitle: l10n.computerEmptyHint,
                              actionLabel: SyncManager.supported
                                  ? l10n.syncAddFolder
                                  : null,
                              onAction: SyncManager.supported
                                  ? _openSyncFolders
                                  : null,
                            )
                          : EmptyState(
                        icon: Icons.cloud_outlined,
                        title: l10n.emptyFolder,
                        subtitle: l10n.emptyFolderHint,
                        actionLabel: l10n.uploadFiles,
                        onAction: onUpload,
                      ),
                    )
                  else if (_currentView == _View.gallery)
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(4, 6, 4, 16),
                      sliver: SliverGrid(
                        gridDelegate: fileGridDelegate(context, gallery: true),
                        delegate: SliverChildBuilderDelegate(
                          (context, index) =>
                              _buildGalleryItem(currentList[index]),
                          childCount: currentList.length,
                        ),
                      ),
                    )
                  else if (_isGridView)
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                          pagePad, 6, pagePad, 16),
                      sliver: SliverGrid(
                        gridDelegate: fileGridDelegate(context),
                        delegate: SliverChildBuilderDelegate(
                          _buildGridItem,
                          childCount: currentList.length,
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                          pagePad, 6, pagePad, 16),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) => wide
                              ? buildTableRow(currentList[index])
                              : _buildListItem(context, index),
                          childCount: currentList.length,
                        ),
                      ),
                    ),
                  // 底部加载指示：还有下一页时展示，滚动到底自动续拉
                  if (_hasMore)
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Center(
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              ),
              ),
            ),
          ),
        ],
      ),
      ),
      ),
      ),
      floatingActionButton: wide || selectionMode
          ? null
          : FloatingActionButton(
              tooltip: l10n.quickActions,
              onPressed: _showQuickMenu,
              backgroundColor: AppColors.primarySoft,
              foregroundColor: AppColors.primary,
              elevation: 0,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              child: const Icon(Icons.add, size: 26),
            ),
      bottomNavigationBar:
          selectionMode && !wide ? buildActionBar() : null,
      ),
    );
  }

  /// 列表标题 + 数量 + 排序
  Widget _buildSectionHeader() => SectionHeader(
      title: l10n.allFiles,
      // 分页后 currentList 只是已加载部分：有总数时显示
      // 「已加载/总数」，让用户知道下方还可继续加载
      count: _totalItems > currentList.length
          ? '${currentList.length}/$_totalItems'
          : '${currentList.length}',
      trailing: SortChip(
        options: [
          SortOption('', l10n.sortDefault),
          SortOption('name', l10n.sortByName),
          SortOption('size', l10n.sortBySize),
          SortOption('updated_at', l10n.sortByModified),
        ],
        value: _orderBy,
        direction: _orderDirection,
        onChanged: (field) =>
            _setOrder(field, field.isEmpty ? '' : _orderDirection),
        onToggleDirection: () => _setOrder(
            _orderBy, _orderDirection == 'desc' ? 'asc' : 'desc'),
      ),
    );

  /// 自定义头部
  Widget _buildHeader() {
    if (useToolbar(context)) return _buildWideHeader();
    if (selectionMode) {
      return PageHeader(
        leading: IconTile(
          icon: Icons.close,
          onTap: exitSelection,
        ),
        title: l10n.selectedCount(selected.length),
        actions: [
          TextButton(
            onPressed: () => selectAll(currentList),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.primary,
              textStyle: const TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w600),
            ),
            child: Text(l10n.selectAll),
          ),
        ],
      );
    }
    // 顶部两行布局：上行返回箭头 + 右侧功能图标；下行独立面包屑
    return Padding(
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 8,
        bottom: 8,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (_folderStack.isEmpty)
                Text(
                  widget.computer ? l10n.tabComputer : l10n.tabFiles,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                    color: AppColors.ink,
                  ),
                )
              else
                IconTile(
                  icon: Icons.arrow_back_ios_new,
                  filled: false,
                  compact: true,
                  onTap: goUp,
                ),
              const Spacer(),
              if (widget.computer && SyncManager.supported)
                IconTile(icon: Icons.sync, tooltip: l10n.syncFolders, onTap: _openSyncFolders),
              // 音乐悬浮入口：仅后台播放时显示，节省顶部空间
              ListenableBuilder(
                listenable: AudioPlayerService.instance,
                builder: (context, _) {
                  if (!AudioPlayerService.instance.isActive) {
                    return const SizedBox.shrink();
                  }
                  return IconTile(
                    icon: Icons.music_note, tooltip: l10n.musicPlayback,
                    onTap: () => openPage(context, const AudioPlayerPage(), maxWidth: 560, fullWindow: true),
                    child: Icon(Icons.music_note,
                        size: 22, color: AppColors.primary),
                  );
                },
              ),
              IconTile(
                icon: Icons.search,
                onTap: () => openPage(context, SearchPage(folderUri: currentFolderUri)),
              ),
              if (!widget.computer)
                IconTile(
                  icon: Icons.import_export,
                  tooltip: l10n.tabTransfers,
                  onTap: _openTransfers,
                  child: TransferBadge(
                      child: Icon(Icons.import_export,
                          size: 22, color: AppColors.ink)),
                ),
              // 视图切换：三态循环（列表→网格→画廊）
              IconTile(
                icon: _viewIcon, tooltip: l10n.changeView,
                onTap: _cycleView,
              ),
            ],
          ),
          const SizedBox(height: 6),
          // 面包屑独立成行，单行可横向滑动查看完整路径
          _buildBreadcrumb(),
        ],
      ),
    );
  }

  void _openTransfers() => openPage(context, Download(), maxWidth: 900);

  /// 宽屏头部：面包屑 + 搜索 + 视图 / 刷新 / 新建，单行排列
  Widget _buildWideHeader() {
    Widget button(IconData icon, String tip, VoidCallback onTap) => IconButton(
        tooltip: tip,
        icon: Icon(icon, size: 21, color: AppColors.ink2),
        onPressed: onTap);
    void search() =>
        openPage(context, SearchPage(folderUri: currentFolderUri));
    return Padding(
      padding: EdgeInsets.only(
          top: MediaQuery.of(context).padding.top + 12, bottom: 4),
      child: Row(
        children: [
          if (_folderStack.isNotEmpty)
            button(Icons.arrow_upward, l10n.parentFolder, goUp),
          Expanded(child: _buildBreadcrumb()),
          const SizedBox(width: 12),
          if (isExpanded(context))
            Material(
              color: AppColors.surface,
              shape: StadiumBorder(side: BorderSide(color: AppColors.line)),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: search,
                child: SizedBox(
                  width: 200,
                  height: 36,
                  child: Row(
                    children: [
                      const SizedBox(width: 12),
                      Icon(Icons.search, size: 18, color: AppColors.ink3),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(l10n.searchFiles,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 13, color: AppColors.ink3)),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            button(Icons.search, l10n.searchFiles, search),
          // 窄窗口没有侧边栏，传输入口放在搜索旁
          if (!widget.computer && isCompact(context))
            TransferBadge(
                child: button(
                    Icons.import_export, l10n.tabTransfers, _openTransfers)),
          ListenableBuilder(
            listenable: AudioPlayerService.instance,
            builder: (context, _) => AudioPlayerService.instance.isActive
                ? button(
                    Icons.music_note,
                    l10n.musicPlayback,
                    () => openPage(context, const AudioPlayerPage(),
                        maxWidth: 560, fullWindow: true))
                : const SizedBox.shrink(),
          ),
          if (widget.computer && SyncManager.supported)
            button(Icons.sync, l10n.syncFolders, _openSyncFolders),
          button(Icons.refresh, l10n.refresh, _refresh),
          button(_viewIcon, l10n.changeView, _cycleView),
          if (hasDetailsPanel(context)) buildDetailsToggle(),
          const SizedBox(width: 8),
          Builder(
            builder: (ctx) => FilledButton.icon(
              icon: const Icon(Icons.add, size: 18),
              label: Text(l10n.newItem),
              onPressed: () =>
                  showActionMenu(context, menuAnchor(ctx), _createActions()),
            ),
          ),
        ],
      ),
    );
  }

  /// 新建 / 上传操作（宽屏「新建」菜单与手机快捷菜单共用）
  List<MenuAction> _createActions() => [
        if (_outsideSync && SyncManager.supported)
          (
            icon: Icons.drive_folder_upload_outlined,
            label: l10n.syncAddFolder,
            onTap: () async {
              await pickSyncFolder(context);
              if (mounted) await _refresh();
            },
            danger: false
          ),
        (
          icon: Icons.file_upload_outlined,
          label: l10n.uploadFiles,
          onTap: onUpload,
          danger: false
        ),
        if (isDesktopOS && !kIsWeb)
          (
            icon: Icons.drive_folder_upload_outlined,
            label: l10n.uploadFolder,
            onTap: onUploadFolder,
            danger: false
          ),
        (
          icon: Icons.create_new_folder_outlined,
          label: l10n.newFolder,
          onTap: onCreateFolder,
          danger: false
        ),
        (
          icon: Icons.note_add_outlined,
          label: l10n.newFile,
          onTap: onCreateFile,
          danger: false
        ),
        (
          icon: Icons.cloud_download_outlined,
          label: l10n.remoteDownload,
          onTap: _offlineDownload,
          danger: false
        ),
        (
          icon: Icons.add_link,
          label: l10n.addShareLink,
          onTap: _addShareLink,
          danger: false
        ),
      ];

  Future<void> _addShareLink() async {
    // 分享内容内部不可写：存到根目录
    final current = currentFolderUri;
    final folder = current.startsWith(FileApi.myRootUri) ? current : _rootUri;
    if (await addShareLink(context, folder) && mounted) _refresh();
  }

  /// 悬浮按钮快捷菜单
  void _showQuickMenu() {
    showAppSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(pagePad),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 6),
              const SheetHandle(),
              const SizedBox(height: 16),
              Text(
                l10n.quickActions,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.ink3),
              ),
              const SizedBox(height: 12),
              for (final (action, color) in [
                for (final (i, a) in _createActions().indexed)
                  (
                    a,
                    [
                      (AppColors.primary, AppColors.primarySoft),
                      (FileType.IMAGE.fg, FileType.IMAGE.bg),
                      (FileType.AUDIO.fg, FileType.AUDIO.bg),
                      (FileType.DOC.fg, FileType.DOC.bg),
                    ][i % 4]
                  ),
              ])
                _QuickAction(
                  icon: action.icon,
                  color: color.$1,
                  bg: color.$2,
                  label: action.label,
                  onTap: () {
                    Navigator.pop(ctx);
                    action.onTap();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  void getRootFileList() async {
    String menu = await SpUtils.getString(menuKey);
    if (menu.isEmpty) {
      menu = _rootUri;
      await SpUtils.setString(menuKey, menu);
    }
    // 恢复上次浏览路径（面包屑栈）
    final restored = await _loadFolderStack();
    if (restored.isNotEmpty && restored.last.path != menu) {
      // 与当前目录不一致（如切换账号），丢弃旧栈
      restored.clear();
    }
    setState(() {
      _folderStack
        ..clear()
        ..addAll(restored);
    });
    _saveFolderStack();
    final orderBy = await SpUtils.getString('${menuKey}OrderBy');
    final direction = await SpUtils.getString('${menuKey}Direction');
    if (!mounted) return;
    setState(() {
      _orderBy = orderBy;
      _orderDirection = direction;
    });
    await _showFolder(menu,
        // 首次使用时「电脑」目录尚不存在（已存在则服务端直接返回）
        before: widget.computer
            ? () => FileApi.createFile(_rootUri, 'folder')
            : null);
  }

  void inDir(FileItemModel obj) async {
    if (!obj.isDir) return;
    obj = obj.followed;
    final nav = ++_nav;
    await SpUtils.setString(menuKey, obj.path);
    final snapshot = await FileApi.readSnapshot(obj.path, _order);
    if (!mounted || nav != _nav) return;
    void enter() {
      _folderStack.add(obj);
      _saveFolderStack();
    }

    // 有缓存立即进入；没有则等请求成功后再进入
    if (snapshot != null) {
      enter();
      _showPage(snapshot);
    }
    try {
      final data = await _fetch(obj.path, nav);
      if (data == null) return;
      if (snapshot == null) enter();
      _showFresh(obj.path, data);
      reselect(currentList);
    } catch (e) {
      _showLoadError(e);
    }
  }

  /// 返回上级目录
  @override
  void goUp() {
    if (_folderStack.isEmpty) return;
    exitSelection();
    final parent = _folderStack.length > 1
        ? _folderStack[_folderStack.length - 2]
        : null;
    _folderStack.removeLast();
    final menu = parent == null ? _rootUri : parent.path;
    SpUtils.setString(menuKey, menu);
    _showFolder(menu);
    _saveFolderStack();
  }

  /// 面包屑导航（置于头部，每段可点击跳转；根目录显示「我的存储」）
  Widget _buildBreadcrumb() {
    final segments = <Widget>[
      _BreadcrumbSegment(
        label: widget.computer ? l10n.tabComputer : l10n.myFiles,
        active: _folderStack.isEmpty,
        onTap: _folderStack.isEmpty ? null : () => _jumpToLevel(0),
      ),
    ];
    for (var i = 0; i < _folderStack.length; i++) {
      final isLast = i == _folderStack.length - 1;
      segments.add(Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Icon(Icons.chevron_right, size: 18, color: AppColors.ink3),
      ));
      segments.add(_BreadcrumbSegment(
        label: _folderStack[i].name,
        active: isLast,
        pill: isLast,
        onTap: isLast ? null : () => _jumpToLevel(i + 1),
      ));
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: segments),
    );
  }

  /// 跳转到面包屑指定层级（index 为段序号，0 = 根目录）
  void _jumpToLevel(int index) {
    if (index < 0 || index > _folderStack.length) return;
    if (index == _folderStack.length) return;
    exitSelection();
    // 被点的面包屑段会移除，把焦点还给列表，方向键继续可用
    pageFocus.requestFocus();
    final target = index == 0 ? null : _folderStack[index - 1];
    _folderStack.removeRange(index, _folderStack.length);
    final menu = target == null ? _rootUri : target.path;
    SpUtils.setString(menuKey, menu);
    _showFolder(menu);
    _saveFolderStack();
  }

  /// 持久化面包屑栈（保存 {name, path} 列表，重启后恢复）
  Future<void> _saveFolderStack() {
    final data =
        _folderStack.map((e) => {'name': e.name, 'path': e.path}).toList();
    return SpUtils.setString(_stackKey, jsonEncode(data));
  }

  /// 读取持久化的面包屑栈
  Future<List<FileItemModel>> _loadFolderStack() async {
    final raw = await SpUtils.getString(_stackKey);
    if (raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list.map((e) {
        final m = e as Map<String, dynamic>;
        return FileItemModel(
          type: 1,
          id: '',
          name: m['name']?.toString() ?? '',
          size: 0,
          path: m['path']?.toString() ?? '',
        );
      }).toList();
    } catch (_) {
      return [];
    }
  }

  /// 显示某目录的首页列表
  void _showPage(Map<String, dynamic> data) {
    final page = FileListPage.fromData(data);
    setState(() {
      _markShown();
      _loading = false;
      _loadError = null;
      currentList = page.items;
      _nextToken = page.nextToken;
      _totalItems = page.totalItems;
    });
  }

  /// 请求首页；期间已切换目录返回 null，期间改了排序则按新排序重拉
  Future<Map<String, dynamic>?> _fetch(String uri, int nav,
      {bool useCache = true}) async {
    while (true) {
      final order = _order;
      final data = await FileApi.listFiles(uri,
          orderBy: _orderBy,
          orderDirection: _orderDirection,
          useCache: useCache);
      if (!mounted || nav != _nav) return null;
      if (order == _order) return data;
    }
  }

  /// 显示服务端返回的首页，并缓存供下次立即显示
  void _showFresh(String uri, Map<String, dynamic> data) {
    _showPage(data);
    FileApi.saveSnapshot(uri, _order, data);
  }

  /// 显示目录：先用缓存（没有则显示加载中），再向服务端刷新
  Future<void> _showFolder(String uri,
      {Future<void> Function()? before}) async {
    final nav = ++_nav;
    final snapshot = await FileApi.readSnapshot(uri, _order);
    if (!mounted || nav != _nav) return;
    if (snapshot != null) {
      _showPage(snapshot);
    } else {
      setState(() {
        _markShown();
        _loading = true;
        _loadError = null;
        currentList = [];
        _nextToken = '';
        _totalItems = 0;
      });
    }
    try {
      await before?.call();
      final data = await _fetch(uri, nav);
      if (data == null) return;
      _showFresh(uri, data);
      reselect(currentList);
    } catch (e) {
      if (!mounted || nav != _nav) return;
      _failLoad(e);
    }
  }

  Future<void> _refresh() async {
    final nav = _nav;
    String menu = await SpUtils.getString(menuKey);
    if (menu.isEmpty) menu = _rootUri;
    // 下拉刷新：绕过列表缓存，成功后自动更新缓存
    try {
      final data = await _fetch(menu, nav, useCache: false);
      if (data == null) return;
      _showFresh(menu, data);
      reselect(currentList);
    } catch (e) {
      if (mounted && nav == _nav) _failLoad(e);
    }
  }

  /// 加载下一页（滚动到底部时触发）
  ///
  /// Cloudreve V4 默认游标分页，翻页靠 [_nextToken]；末页时 [_nextToken]
  /// 为空串，直接短路。
  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore) return;
    _loadingMore = true;
    final list = currentList;
    try {
      String menu = await SpUtils.getString(menuKey);
      if (menu.isEmpty) menu = _rootUri;
      final data = await FileApi.listFiles(menu,
          orderBy: _orderBy,
          orderDirection: _orderDirection,
          nextPageToken: _nextToken,
          useCache: false);
      if (!mounted || !identical(list, currentList)) return;
      final page = FileListPage.fromData(data,
          loadedBefore: currentList.length);
      setState(() {
        currentList = [...currentList, ...page.items];
        _nextToken = page.nextToken;
        _totalItems = page.totalItems;
      });
      // 服务端返回空页但仍有 token：防止无限续拉，视为末页
      if (page.items.isEmpty) {
        setState(() => _nextToken = '');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(appSnack(l10n.loadMoreFailed(errorText(e, l10n.pleaseRetry))));
      }
    } finally {
      _loadingMore = false;
    }
  }

  /// 还没有可显示的内容时展示错误状态，否则保留列表只弹提示
  void _failLoad(Object e) {
    if (_loading || _loadError != null) {
      setState(() {
        _loading = false;
        _loadError = errorText(e, l10n.pullToRetry);
      });
    } else {
      _showLoadError(e);
    }
  }

  /// 列表加载失败提示（如登录态失效 / 网络异常），不打断页面状态
  void _showLoadError(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(appSnack(l10n.loadFailed(errorText(e, l10n.pullToRetry))));
  }

  /// 滚动到底部时自动加载下一页
  bool _onScroll(ScrollNotification n) {
    if (n.metrics.extentAfter < 400) _loadMore();
    return false;
  }

  /// 设置排序、记住选择并刷新
  void _setOrder(String field, String direction) {
    setState(() {
      _orderBy = field;
      _orderDirection = direction;
    });
    SpUtils.setString('${menuKey}OrderBy', field);
    SpUtils.setString('${menuKey}Direction', direction);
    _refresh();
  }

  /// 切换视图模式（全局生效并持久化）
  void _setGridView(bool grid) {
    setState(() => _isGridView = grid);
    SpUtils.setBool('gridView', grid);
  }

  /// 三态循环视图：列表→网格→画廊→列表
  void _cycleView() {
    switch (_currentView) {
      case _View.gallery:
        // 画廊 → 列表
        setState(() {
          _isGallery = false;
          _isGridView = false;
        });
        SpUtils.setBool('galleryView', false);
        SpUtils.setBool('gridView', false);
      case _View.grid:
        // 网格 → 画廊
        setState(() => _isGallery = true);
        SpUtils.setBool('galleryView', true);
      case _View.list:
        // 列表 → 网格
        _setGridView(true);
    }
  }

  /// 列表视图项
  Widget _buildListItem(BuildContext context, int index) {
    final obj = currentList[index];
    final isSelected = selectionMode && selected.contains(obj);
    return ItemEnter(
      child: FileRow(
      type: obj.type,
      name: obj.name,
      meta: _metaOf(obj),
      selected: isSelected,
      leading: selectionMode
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  onTap: () => toggleSelect(obj),
                  child: RoundCheck(on: isSelected),
                ),
                const SizedBox(width: 12),
                FileTile(type: obj.type, name: obj.name),
              ],
            )
          : null,
      trailing: selectionMode
          ? null
          : Icon(Icons.chevron_right, size: 20, color: AppColors.ink3),
      onTap: () {
        if (selectionMode) {
          toggleSelect(obj);
        } else {
          _openFile(obj);
        }
      },
      onLongPress: (details) {
        // 与网格页一致：长按直接进入多选并选中当前项，底部展示操作栏
        if (!selectionMode) {
          setSelectionMode(true);
        }
        toggleSelect(obj);
      },
      ),
    );
  }

  /// 网格视图项
  Widget _buildGridItem(BuildContext context, int index) {
    final obj = currentList[index];
    final isSelected = selectionMode && selected.contains(obj);
    return ItemEnter(
      child: itemGestures(
          obj,
          Container(
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primarySoft : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                children: [
                  GridThumb(key: ValueKey(obj.path), file: obj, size: 58),
                  if (selectionMode)
                    Positioned(
                      right: -2,
                      top: -2,
                      child: RoundCheck(on: isSelected),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                obj.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 12, color: AppColors.ink, height: 1.3),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 画廊项：方形大缩略图近全屏铺满、无文字；视频叠加小播放角标；支持多选
  Widget _buildGalleryItem(FileItemModel obj) {
    final isSelected = selectionMode && selected.contains(obj);
    return LayoutBuilder(
      builder: (context, constraints) {
        final tile = constraints.maxWidth;
        return itemGestures(
          obj,
          Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(
                color: AppColors.surface,
                child: GridThumb(
                    key: ValueKey(obj.path),
                    file: obj,
                    size: tile,
                    borderRadius: 0),
              ),
              // 视频小播放角标
              if (FileType.isVideo(obj.type, obj.name))
                Positioned(
                  right: 6,
                  bottom: 6,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: const BoxDecoration(
                      color: Colors.black54,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.play_arrow,
                        size: 14, color: Colors.white),
                  ),
                ),
              // 多选勾选与选中高亮
              if (selectionMode)
                Positioned(
                  left: 6,
                  top: 6,
                  child: RoundCheck(on: isSelected),
                ),
              if (isSelected)
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.22),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  String _metaOf(FileItemModel obj) {
    if (obj.isShortcut) {
      return '${l10n.shortcut} · ${formatDate(obj.updatedAt)}';
    }
    if (obj.isDir) {
      return l10n.folderWithTime(formatDate(obj.updatedAt));
    }
    return '${formatBytes(obj.size)} · ${formatDate(obj.updatedAt)}';
  }

  /// 打开文件（文件夹进入，文件预览；音频进入播放页）
  void _openFile(FileItemModel obj) {
    if (obj.isDir) {
      inDir(obj);
      return;
    }
    if (FileType.isAudio(obj.type, obj.name)) {
      // 音频：以全站音频库为播放列表，定位到当前歌曲开始播放
      AudioPlayerService.instance.playFromLibrary(obj);
      openPage(context, const AudioPlayerPage(), maxWidth: 560, fullWindow: true);
      return;
    }
    _openPreview(obj);
  }

  /// 打开文件预览（传入同目录列表以支持左右滑动切换；删除后返回刷新）
  Future<void> _openPreview(FileItemModel obj) async {
    final refreshed = await openPage<bool>(
      context,
      PreviewPage(
        fileUri: obj.path,
        fileName: obj.name,
        siblings: currentList,
        initialIndex: currentList.indexOf(obj),
      ),
      maxWidth: double.infinity,
      fullWindow: true,
    );
    if (refreshed == true && mounted) _refresh();
  }

  /// 批量压缩为 ZIP
  Future<void> _batchCompress() async {
    final items = selected.toList();
    exitSelection();
    await onCompress(items);
  }

  /// 低频操作弹窗：压缩 / 解压
  void showMoreActions() {
    final hasArchive = selected.any((e) => _isArchiveFile(e.name));
    final pin = selected.length == 1 && selected.first.isDir
        ? pinAction(selected.first)
        : null;
    final offline = !kIsWeb && selected.any((e) => !e.isDir)
        ? offlineAction(selected.toList(), exitSelection)
        : null;
    showAppSheet(
      context: context,
      // 按内容高度显示，小屏放不下时可滚动
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(pagePad),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 6),
              const SheetHandle(),
              const SizedBox(height: 16),
              Text(
                l10n.moreActions,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.ink3),
              ),
              const SizedBox(height: 12),
              _QuickAction(
                icon: Icons.drive_file_rename_outline,
                color: AppColors.primary,
                bg: AppColors.primarySoft,
                label: l10n.rename,
                onTap: () {
                  Navigator.pop(ctx);
                  batchRename(selected.toList());
                },
              ),
              _QuickAction(
                icon: Icons.drive_file_move_outline,
                color: FileType.IMAGE.fg,
                bg: FileType.IMAGE.bg,
                label: l10n.moveOrCopy,
                onTap: () {
                  Navigator.pop(ctx);
                  batchMove(selected.toList());
                },
              ),
              if (offline != null)
                _QuickAction(
                  icon: offline.icon,
                  color: AppColors.primary,
                  bg: AppColors.primarySoft,
                  label: offline.label,
                  onTap: () {
                    Navigator.pop(ctx);
                    offline.onTap();
                  },
                ),
              if (pin != null)
                _QuickAction(
                  icon: pin.icon,
                  color: AppColors.primary,
                  bg: AppColors.primarySoft,
                  label: pin.label,
                  onTap: () {
                    Navigator.pop(ctx);
                    pin.onTap();
                  },
                ),
              _QuickAction(
                icon: Icons.archive_outlined,
                color: FileType.DOC.fg,
                bg: FileType.DOC.bg,
                label: l10n.compressToZip,
                onTap: () {
                  Navigator.pop(ctx);
                  _batchCompress();
                },
              ),
              if (hasArchive)
                _QuickAction(
                  icon: Icons.unarchive_outlined,
                  color: FileType.AUDIO.fg,
                  bg: FileType.AUDIO.bg,
                  label: l10n.extract,
                  onTap: () {
                    Navigator.pop(ctx);
                    _batchExtract();
                  },
                ),
              _QuickAction(
                icon: Icons.info_outline,
                color: AppColors.info,
                bg: AppColors.infoBg,
                label: l10n.details,
                onTap: () {
                  Navigator.pop(ctx);
                  if (selected.length != 1) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context)
                        .showSnackBar(appSnack(l10n.detailsSingleOnly));
                    return;
                  }
                  final obj = selected.first;
                  showFileDetailSheet(context, obj.path, obj.name);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 批量解压（选中的压缩包解压到当前目录）
  Future<void> _batchExtract() async {
    final archives =
        selected.where((e) => _isArchiveFile(e.name)).toList();
    if (archives.isEmpty || rejectShortcuts(archives)) return;
    final confirmed = await showConfirmDialog(
        l10n.extract, l10n.extractConfirm(archives.length));
    if (confirmed != true) return;
    final dir = await SpUtils.getString(menuKey);
    if (!mounted) return;
    // 选择解压目标目录（默认当前目录）
    final pick = await FolderPicker.pick(
      context,
      startUri: dir.isEmpty ? _rootUri : dir,
      allowCopy: false,
      title: l10n.extractTo,
      confirmLabel: l10n.extractHere,
    );
    if (pick == null) return;
    exitSelection();
    for (final obj in archives) {
      try {
        final task = await WorkflowApi.extractArchive(obj.path, pick.uri);
        final id = task['id']?.toString() ?? '';
        WorkflowTaskManager.instance.track(id, l10n.extractTask(obj.name));
      } catch (_) {}
    }
    _refresh();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        appSnack(l10n.extractStarted));
  }

  /// 是否为可解压的压缩包
  bool _isArchiveFile(String name) {
    final dot = name.lastIndexOf('.');
    if (dot == -1 || dot == name.length - 1) return false;
    return const {'zip', '7z', 'rar'}
        .contains(name.substring(dot + 1).toLowerCase());
  }

  /// 轮询后台任务直到完成（超时返回 false）
  Future<bool> _pollTask(String id, {int timeoutSeconds = 120}) async {
    final deadline = DateTime.now().add(Duration(seconds: timeoutSeconds));
    while (DateTime.now().isBefore(deadline)) {
      await Future.delayed(const Duration(seconds: 2));
      try {
        final task = await WorkflowApi.findTaskById(id);
        if (task == null) continue;
        final status = task['status']?.toString() ?? '';
        if (status == 'completed') return true;
        if (status == 'error' || status == 'failed' || status == 'cancelled') {
          return false;
        }
      } catch (_) {}
    }
    return false;
  }

  /// 文件夹打包下载：服务端流式压缩；无权限时改为生成 zip 文件后下载
  Future<void> _downloadFolder(FileItemModel obj) async {
    final confirmed = await showConfirmDialog(
        l10n.downloadAsZip, l10n.downloadAsZipConfirm(obj.name));
    if (confirmed != true) return;
    try {
      // 优先流式下载；账号无此权限时才在网盘中生成压缩包
      if (await DownloadManager.instance
          .startArchiveDownload('${obj.name}.zip', obj.path)) {
        if (!mounted) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(transferSnack(context, l10n.downloadStartedZip(obj.name)));
        return;
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(appSnack(
          l10n.zipDownloadFailed(errorText(e, l10n.networkError))));
      return;
    }
    final dir = await SpUtils.getString(menuKey);
    if (dir.isEmpty) return;
    final zipUri = '$dir/${Uri.encodeComponent('${obj.name}.zip')}';
    try {
      final task = await WorkflowApi.createArchive([obj.path], zipUri);
      final taskId = task['id']?.toString() ?? '';
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(appSnack(l10n.zipDownloadStarted));
      if (taskId.isNotEmpty) {
        final ok = await _pollTask(taskId);
        if (!mounted) return;
        if (!ok) {
          ScaffoldMessenger.of(context)
              .showSnackBar(appSnack(l10n.zipFailedRetry));
          return;
        }
      }
      final url = await FileApi.getDownloadUrl(zipUri);
      DownloadManager.instance.startDownload('${obj.name}.zip', url, sourceUri: zipUri);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(transferSnack(context, l10n.downloadStartedZip(obj.name)));
      _refresh();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(appSnack(l10n.zipDownloadFailed(errorText(e, l10n.unknownError))));
    }
  }

  /// 压缩为 ZIP（单个或批量，可选输出目录）
  Future<void> onCompress(List<FileItemModel> items) async {
    if (rejectShortcuts(items)) return;
    final dir = await SpUtils.getString(menuKey);
    if (!mounted) return;
    final pick = await FolderPicker.pick(
      context,
      startUri: dir.isEmpty ? _rootUri : dir,
      allowCopy: false,
      title: l10n.compressTo,
      confirmLabel: l10n.compressHere,
    );
    if (pick == null) return;
    var name = await showInputDialog(l10n.compressToZip, l10n.zipName,
        initial: 'archive.zip');
    if (name == null || name.isEmpty) return;
    if (!name.toLowerCase().endsWith('.zip')) name = '$name.zip';
    final dst = '${pick.uri}/${Uri.encodeComponent(name)}';
    try {
      final task = await WorkflowApi.createArchive(
          items.map((e) => e.path).toList(), dst);
      final id = task['id']?.toString() ?? '';
      WorkflowTaskManager.instance.track(id, l10n.compressTask(name));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(appSnack(l10n.compressFailed(errorText(e, l10n.unknownError))));
      return;
    }
    _refresh();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(appSnack(l10n.compressStarted));
  }

  /// 新建文件夹
  void onCreateFolder() async {
    final name = await showInputDialog(l10n.newFolder, l10n.folderName);
    if (name == null || name.isEmpty) return;
    final menu = await SpUtils.getString(menuKey);
    if (menu.isEmpty) return;
    try {
      await FileApi.createFolder(menu, name);
    } catch (e) {
      // 网络 / 业务失败：明确提示，避免「已创建」但实际未创建
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(appSnack(l10n.createFolderFailed(errorText(e, l10n.unknownError))));
      return;
    }
    _refresh();
  }

  /// 上传文件（后台静默，任务进入「传输」页，不阻塞操作）
  void onUpload() async {
    final picked = await FilePicker.platform
        .pickFiles(allowMultiple: true, withData: kIsWeb);
    if (picked == null || picked.files.isEmpty) return;
    await _upload([
      for (final f in picked.files)
        // Web 端访问 path 会抛异常，只能用内存数据
        if (kIsWeb ? f.bytes != null : f.path != null)
          (
            name: f.name,
            path: kIsWeb ? '' : f.path!,
            size: f.size,
            bytes: f.bytes,
            dir: ''
          ),
    ]);
  }

  /// 选择一个本地文件夹整体上传（桌面端）
  void onUploadFolder() async {
    final path = await FilePicker.platform.getDirectoryPath();
    if (path != null) await _upload(const [], folders: [path]);
  }

  /// 拖入窗口的文件上传到当前目录
  Future<void> _onDrop(DropDoneDetails details) async {
    setState(() => _dragging = false);
    // 上层有页面 / 弹窗时不接收
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    final files = <UploadFile>[];
    final folders = <String>[];
    for (final f in details.files) {
      if (f is DropItemDirectory) {
        folders.add(f.path);
        continue;
      }
      final bytes = kIsWeb ? await f.readAsBytes() : null;
      files.add((
        name: f.name,
        path: kIsWeb ? '' : f.path,
        size: bytes?.length ?? await f.length(),
        bytes: bytes,
        dir: ''
      ));
    }
    // Web 端无法遍历拖入的文件夹
    await _upload(files, folders: kIsWeb ? const [] : folders);
    if (kIsWeb && mounted && folders.isNotEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(appSnack(l10n.dropFoldersSkipped));
    }
  }

  Future<void> _upload(List<UploadFile> files,
      {List<String> folders = const []}) async {
    if (files.isEmpty && folders.isEmpty) return;
    final menu = await SpUtils.getString(menuKey);
    if (menu.isEmpty) return;
    if (folders.isNotEmpty) {
      final tree = await prepareFolders(menu, folders);
      files = [...files, ...tree.files];
      if (mounted) {
        final messenger = ScaffoldMessenger.of(context);
        if (tree.error != null) {
          messenger.showSnackBar(appSnack(l10n.createFolderFailed(
              errorText(tree.error!, l10n.unknownError))));
        }
        if (tree.unreadable > 0) {
          messenger.showSnackBar(
              appSnack(l10n.unreadableSkipped(tree.unreadable)));
        }
        // 空文件夹没有上传任务来触发刷新
        _refresh();
      }
    }
    if (!mounted) return;
    final planned = await planUploads(menu, files,
        conflictDialog(context, applyToAll: folders.isNotEmpty));
    for (final p in planned) {
      UploadManager.instance.startUpload(
        name: p.name,
        uri: p.uri,
        sourcePath: p.file.path,
        size: p.file.size,
        bytes: p.file.bytes,
        previous: p.previous,
      );
    }
    final added = planned.length;
    if (added == 0 || !mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(transferSnack(context, l10n.uploadsAdded(added), upload: true));
  }

  /// 新建文件（创建空文本文件）
  void onCreateFile() async {
    final name = await showInputDialog(l10n.newFile, l10n.fileNameHint,
        initial: l10n.defaultFileName);
    if (name == null || name.isEmpty) return;
    final menu = await SpUtils.getString(menuKey);
    if (menu.isEmpty) return;
    final uri = '$menu/${Uri.encodeComponent(name)}';
    try {
      await FileApi.updateFileContent(uri, '');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(appSnack(l10n.createFileFailed(errorText(e, l10n.unknownError))));
      return;
    }
    _refresh();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(appSnack(l10n.itemCreated(name)));
  }

  /// 离线下载：服务器后台下载链接到当前目录
  Future<void> _offlineDownload() async {
    final dir = await SpUtils.getString(menuKey);
    if (dir.isEmpty) return;
    if (!mounted) return;
    final created = await showCreateRemoteDownloadDialog(
      context,
      startUri: dir,
    );
    // 创建成功后刷新列表（新文件会出现在当前目录）
    if (created && mounted) _refresh();
  }

  /// 保持页面状态
  @override
  bool get wantKeepAlive => true;
}

/// 手机根目录顶部的收藏栏
class _PinBar extends StatelessWidget {
  const _PinBar();

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: Pins.list,
        builder: (context, pins, _) => pins.isEmpty
            ? const SizedBox.shrink()
            : SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(pagePad, 8, pagePad, 0),
                child: Row(
                  children: [
                    for (final pin in pins)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: PinMenu(
                          pin: pin,
                          child: ActionChip(
                            avatar: Icon(Icons.star,
                                size: 18, color: AppColors.primary),
                            label: Text(pin.name),
                            onPressed: () => Pins.open.value = pin,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
      );
}

/// 面包屑段（可点击跳转；当前层级为高亮不可点）
class _BreadcrumbSegment extends StatelessWidget {
  final String label;
  final bool active;

  /// 当前文件夹：浅色胶囊背景
  final bool pill;
  final VoidCallback? onTap;

  const _BreadcrumbSegment({
    required this.label,
    this.active = false,
    this.pill = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // InkWell：可用 Tab 聚焦、Enter 打开
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        // 仅胶囊带水平内边距；首段不用胶囊，与标题、「全部文件」保持左对齐
        padding: EdgeInsets.symmetric(vertical: 5, horizontal: pill ? 12 : 0),
        decoration: pill
            ? BoxDecoration(
                color: AppColors.primarySoft.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(999),
              )
            : null,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 15,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
            color: active ? AppColors.primary : AppColors.ink2,
          ),
        ),
      ),
    );
  }
}

/// 快捷操作行
class _QuickAction extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color bg;
  final String label;
  final VoidCallback onTap;

  const _QuickAction({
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

/// 进入 / 返回目录时的过渡：淡入并沿导航方向轻微滑入
class _FolderTransition extends StatelessWidget {
  const _FolderTransition(
      {super.key, required this.forward, required this.child});

  final bool forward;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        child: child,
        builder: (_, t, child) => Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset((forward ? 24 : -24) * (1 - t), 0),
            child: child,
          ),
        ),
      );
}
