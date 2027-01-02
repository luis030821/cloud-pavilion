import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderSliver;
import 'package:cloudpavilion/config/Responsive.dart';
import 'package:cloudpavilion/api/FileApi.dart';
import 'package:cloudpavilion/config/AppTheme.dart';
import 'package:cloudpavilion/config/AppWidgets.dart';
import 'package:cloudpavilion/config/FileTable.dart';
import 'package:cloudpavilion/enums/FileType.dart';
import 'package:cloudpavilion/model/FileItemModel.dart';
import 'package:cloudpavilion/model/FileListPage.dart';
import 'package:cloudpavilion/page/index/FileSelectionMixin.dart';
import 'package:cloudpavilion/page/index/gallery.dart';
import 'package:cloudpavilion/util/PhotoBackup.dart';
import 'package:cloudpavilion/page/preview/AudioPlayerPage.dart';
import 'package:cloudpavilion/page/preview/PreviewPage.dart';
import 'package:cloudpavilion/util/AudioPlayerService.dart';
import 'package:cloudpavilion/util/ErrorText.dart';
import 'package:cloudpavilion/util/PhotoTimeline.dart';
import '../../util/SpUtils.dart';
import 'package:cloudpavilion/l10n/l10n.dart';

/// 分类页：按文件类型快速筛选（图片 / 视频 / 音乐 / 文档）
class CategoryPage extends StatefulWidget {
  const CategoryPage({super.key});

  @override
  State<CategoryPage> createState() => _CategoryPageState();
}

class _CategoryPageState extends State<CategoryPage>
    with AutomaticKeepAliveClientMixin {
  static List<_CategoryItem> get _items => [
    // 手机本地相册（仅 Android / iOS）
    if (PhotoBackup.supported)
      _CategoryItem(
          cat: 'gallery',
          title: l10n.tabGallery,
          desc: l10n.galleryDesc,
          type: FileType.IMAGE,
          icon: Icons.photo_library_outlined),
    _CategoryItem(
        cat: 'image',
        title: l10n.images,
        desc: 'png · jpg · webp · gif',
        type: FileType.IMAGE),
    _CategoryItem(
        cat: 'video',
        title: l10n.videos,
        desc: 'mp4 · mkv · mov',
        type: FileType.VIDEO),
    _CategoryItem(
        cat: 'audio',
        title: l10n.music,
        desc: 'mp3 · wav · flac',
        type: FileType.AUDIO),
    _CategoryItem(
        cat: 'document',
        title: l10n.documents,
        desc: 'pdf · doc · txt · md',
        type: FileType.DOC),
  ];

  /// 分类页自身展示：双列卡片 / 列表行（独立持久化，默认卡片网格）
  bool _isGridView = true;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _loadView();
  }

  /// 恢复分类页视图模式
  Future<void> _loadView() async {
    final grid = await SpUtils.getBool('categoryView', true);
    if (mounted && grid != _isGridView) {
      setState(() => _isGridView = grid);
    }
  }

  /// 切换分类页视图模式（网格 / 列表），持久化
  void _toggleView() {
    setState(() => _isGridView = !_isGridView);
    SpUtils.setBool('categoryView', _isGridView);
  }

  /// 下拉刷新：分类页本身是静态入口卡片，下拉即失效文件列表缓存，
  /// 让下次进入分类文件页时拉取最新数据
  Future<void> _refreshCategories() async {
    FileApi.invalidateListCache();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    // 订阅主题：深浅色切换时重建页面
    Theme.of(context);
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: pagePad),
            child: PageHeader(
              title: l10n.tabCategories,
              subtitle: l10n.categoriesSubtitle,
              actions: [
                // 视图切换：当前为网格时显示列表图标，反之显示网格图标（与存储页一致）
                IconTile(
                  tooltip: l10n.changeView,
                  icon: _isGridView
                      ? Icons.view_list_outlined
                      : Icons.grid_view_outlined,
                  onTap: _toggleView,
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _refreshCategories,
              child: _isGridView
                  ? _buildGrid()
                  : ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(pagePad, 6, pagePad, 16),
                      itemCount: _items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) =>
                          _buildCard(_items[index], listMode: true),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  /// 双列卡片网格
  Widget _buildGrid() {
    return GridView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(pagePad, 6, pagePad, 16),
      gridDelegate: isCompact(context)
          ? const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.5)
          : const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 300,
              mainAxisExtent: 92,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12),
      children: [for (final item in _items) _buildCard(item)],
    );
  }

  /// 分类卡片（网格 / 列表两种形态共用同一视觉组件）
  Widget _buildCard(_CategoryItem item, {bool listMode = false}) {
    return GestureDetector(
      onTap: () => openPage(
        context,
        item.cat == 'gallery'
            ? const GalleryPage()
            : CategoryFilesPage(category: item.cat, title: item.title),
        maxWidth: double.infinity,
      ),
      child: Container(
        padding: listMode
            ? const EdgeInsets.symmetric(horizontal: 16, vertical: 12)
            : const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border.all(color: AppColors.line),
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [
            BoxShadow(
              color: AppColors.shadow,
              blurRadius: 16,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: item.type.bg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(item.icon ?? item.type.icon,
                  size: 24, color: item.type.fg),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    item.desc,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: AppColors.ink3),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, size: 20, color: AppColors.ink3),
          ],
        ),
      ),
    );
  }
}

class _CategoryItem {
  final String cat;
  final String title;
  final String desc;
  final FileType type;
  final IconData? icon;

  const _CategoryItem({
    this.icon,
    required this.cat,
    required this.title,
    required this.desc,
    required this.type,
  });
}

/// 分类筛选结果列表页（复用存储文件夹的视图切换 + 排序功能）
class CategoryFilesPage extends StatefulWidget {
  final String category; // image / video / audio / document
  final String title;

  const CategoryFilesPage({
    super.key,
    required this.category,
    required this.title,
  });

  @override
  State<CategoryFilesPage> createState() => _CategoryFilesPageState();
}

/// 分类文件页视图：列表 / 网格 / 画廊（画廊仅图片、视频分类可用）
enum _CatView { list, grid, gallery }

class _CategoryFilesPageState extends State<CategoryFilesPage>
    with FileSelectionMixin<CategoryFilesPage> {
  List<FileItemModel> _items = [];
  bool _loading = true;
  // 与存储页共用的全局文件视图模式（列表 / 网格）
  bool _isGridView = false;
  // 画廊模式（仅图片 / 视频分类生效，分类页独立持久化）
  bool _isGallery = false;
  // 排序
  String _orderBy = '';
  String _orderDirection = '';
  /// 下一页游标（游标分页；空串表示已到末页）
  String _nextToken = '';
  String? _error;
  /// 是否正在加载下一页（防重复触发）
  bool _loadingMore = false;

  /// 是否还有更多文件可加载
  bool get _hasMore => _nextToken.isNotEmpty;

  bool get _canGallery =>
      widget.category == 'image' || widget.category == 'video';

  /// 画廊按月分组；按名称 / 大小排序时不分组
  bool get _isTimeline =>
      _currentView == _CatView.gallery &&
      (_orderBy.isEmpty || _orderBy == 'updated_at');
  List<MonthGroup> _months = [];
  final _timelineKey = GlobalKey();

  /// 各月标题相对时间线起点的偏移，用于跳转
  final Map<DateTime, double> _monthOffsets = {};

  /// 更新列表；时间线按拍摄时间重排，使预览时的左右滑动顺序与画面一致
  void _setItems(List<FileItemModel> items) {
    _months = _isTimeline
        ? groupByMonth(items, ascending: _orderDirection == 'asc')
        : [];
    _items = _isTimeline ? [for (final m in _months) ...m.files] : items;
  }

  /// 当前生效的视图
  _CatView get _currentView {
    if (_isGallery && _canGallery) return _CatView.gallery;
    return _isGridView ? _CatView.grid : _CatView.list;
  }

  /// 视图切换图标：显示「下一档」的图标（列表→网格→画廊→列表）
  IconData get _viewIcon {
    switch (_currentView) {
      case _CatView.list:
        return Icons.grid_view_outlined;
      case _CatView.grid:
        return _canGallery
            ? Icons.photo_library_outlined
            : Icons.view_list_outlined;
      case _CatView.gallery:
        return Icons.view_list_outlined;
    }
  }

  /// 批量操作完成后的列表刷新
  @override
  void afterAction() => _load(showLoading: false, useCache: false);

  @override
  List<FileItemModel> get visibleItems => _items;

  @override
  void openItem(FileItemModel obj) => _open(obj);

  @override
  void initState() {
    super.initState();
    // 先确定视图：时间线的每页数量与排序都取决于它
    _loadView().then((_) {
      if (mounted) _load();
    });
  }

  /// 恢复全局文件视图模式 + 分类画廊模式
  Future<void> _loadView() async {
    final values = await Future.wait([
      SpUtils.getBool('gridView'),
      SpUtils.getBool('categoryGallery'),
    ]);
    if (!mounted) return;
    setState(() {
      if (values[0] != _isGridView) _isGridView = values[0];
      if (values[1] != _isGallery) _isGallery = values[1];
    });
  }

  /// 切换视图模式（全局生效并持久化，与存储页一致）
  void _setGridView(bool grid) {
    setState(() => _isGridView = grid);
    SpUtils.setBool('gridView', grid);
  }

  /// 三态循环视图：列表→网格→画廊→列表
  void _cycleView() {
    switch (_currentView) {
      case _CatView.gallery:
        // 画廊 → 列表
        setState(() {
          _isGallery = false;
          _isGridView = false;
        });
        SpUtils.setBool('categoryGallery', false);
        SpUtils.setBool('gridView', false);
        // 恢复服务端顺序
        _load(showLoading: false);
      case _CatView.grid when !_canGallery:
        _setGridView(false);
      case _CatView.grid:
        // 网格 → 画廊
        setState(() {
          _isGallery = true;
          _setItems(_items);
        });
        SpUtils.setBool('categoryGallery', true);
        _load(showLoading: false);
      case _CatView.list:
        // 列表 → 网格
        _setGridView(true);
    }
  }

  /// 设置排序字段并重新加载
  void _setOrder(String field) {
    setState(() {
      _orderBy = field;
      if (field.isEmpty) _orderDirection = '';
    });
    _load(showLoading: false);
  }

  Future<void> _load({bool showLoading = true, bool useCache = true}) async {
    if (showLoading) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final uri = '${FileApi.myRootUri}?category=${widget.category}';
      final data = await FileApi.listFiles(uri,
          pageSize: _pageSize,
          orderBy: _orderBy,
          orderDirection: _orderDirection,
          useCache: useCache);
      if (!mounted) return;
      final page = FileListPage.fromData(data);
      setState(() {
        _setItems(page.items);
        _nextToken = page.nextToken;
        _loading = false;
        _error = null;
      });
      reselect(_items);
      if (_isTimeline) _loadMore();
    } catch (e) {
      if (!mounted) return;
      final message = errorText(e, l10n.requestFailed);
      setState(() {
        _loading = false;
        _error = message;
      });
      // 有旧列表时保留并提示；否则显示错误和重试，不能当成空分类
      if (_items.isNotEmpty) {
        ScaffoldMessenger.of(context)
            .showSnackBar(appSnack(l10n.loadFailed(message)));
      }
    }
  }

  /// 时间线需要全部取齐才能正确排序，每页多取一些
  int get _pageSize => _isTimeline ? 500 : 200;

  /// 加载下一页（滚动到底部时触发；时间线会自动取到末页）
  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore) return;
    _loadingMore = true;
    final items = _items;
    try {
      final uri = '${FileApi.myRootUri}?category=${widget.category}';
      final data = await FileApi.listFiles(uri,
          pageSize: _pageSize,
          orderBy: _orderBy,
          orderDirection: _orderDirection,
          nextPageToken: _nextToken,
          useCache: false);
      if (!mounted) return;
      // 期间列表已刷新或重排：丢弃这一页，避免重复或缺页
      if (identical(items, _items)) {
        final page =
            FileListPage.fromData(data, loadedBefore: _items.length);
        setState(() {
          _setItems([..._items, ...page.items]);
          _nextToken = page.items.isEmpty ? '' : page.nextToken;
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(appSnack(l10n.loadMoreFailedRetry));
      }
      return; // 不自动重试；滚动到底部时再试
    } finally {
      _loadingMore = false;
    }
    if (_isTimeline) _loadMore();
  }

  /// 滚动到底部时自动加载下一页
  bool _onScroll(ScrollNotification n) {
    if (n.metrics.extentAfter < 400) _loadMore();
    return false;
  }

  Future<void> _open(FileItemModel obj) async {
    if (obj.isDir) return;
    if (widget.category == 'audio' && FileType.isAudio(obj.type, obj.name)) {
      // 音乐分类：以全站音频库为播放列表，定位到当前歌曲开始播放
      AudioPlayerService.instance.playFromLibrary(obj);
      openPage(context, const AudioPlayerPage(),
          maxWidth: 560, fullWindow: true);
      return;
    }
    final refreshed = await openPage<bool>(
      context,
      PreviewPage(
        fileUri: obj.path,
        fileName: obj.name,
        siblings: _items,
        initialIndex: _items.indexOf(obj),
      ),
      maxWidth: double.infinity,
      fullWindow: true,
    );
    if (refreshed == true && mounted) afterAction();
  }

  /// 列表标题 + 数量 + 排序
  Widget _buildSectionHeader() => SectionHeader(
      title: l10n.allFiles,
      count: '${_items.length}',
      trailing: SortChip(
        options: [
          SortOption('', l10n.sortDefault),
          SortOption('name', l10n.sortByName),
          SortOption('size', l10n.sortBySize),
          SortOption('updated_at', l10n.sortByModified),
        ],
        value: _orderBy,
        direction: _orderDirection,
        onChanged: _setOrder,
        onToggleDirection: () {
          setState(() {
            _orderDirection =
                _orderDirection == 'desc'
                    ? 'asc'
                    : 'desc';
          });
          _load(showLoading: false);
        },
      ),
    );

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final wide = useToolbar(context);
    return PopScope(
      canPop: !selectionMode,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        // 多选模式下返回键优先退出多选
        exitSelection();
      },
      child: Scaffold(
        backgroundColor: AppColors.bg,
        body: buildFileArea(
          child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: pagePad),
              child: selectionMode && !wide
                  ? PageHeader(
                      leading: IconTile(
                        icon: Icons.close,
                        onTap: exitSelection,
                      ),
                      title: l10n.selectedCount(selected.length),
                      actions: [
                        TextButton(
                          onPressed: () => selectAll(_items),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.primary,
                            textStyle: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                          child: Text(l10n.selectAll),
                        ),
                      ],
                    )
                  : PageHeader(
                      title: widget.title,
                      secondary: true,
                      leading: IconTile(
                        icon: Icons.arrow_back_ios_new,
                        filled: false,
                        compact: true,
                        onTap: () => Navigator.pop(context),
                      ),
                      actions: [
                        if (wide)
                          IconButton(
                            tooltip: l10n.refresh,
                            icon: Icon(Icons.refresh,
                                size: 21, color: AppColors.ink2),
                            onPressed: afterAction,
                          ),
                        if (hasDetailsPanel(context)) buildDetailsToggle(),
                        // 视图切换：图片 / 视频分类三态循环（列表→网格→画廊），其余分类列表 / 网格切换
                        IconTile(
                          tooltip: l10n.changeView,
                  icon: _viewIcon,
                          onTap: _cycleView,
                        ),
                      ],
                    ),
            ),
          if (wide && !_loading && _items.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: pagePad),
              child: Column(
                children: [
                  buildToolbar(idle: Center(child: _buildSectionHeader())),
                  if (_currentView == _CatView.list)
                    FileTableHeader(
                      orderBy: _orderBy,
                      direction: _orderDirection,
                      onSort: (field, direction) {
                        setState(() {
                          _orderBy = field;
                          _orderDirection = direction;
                        });
                        _load(showLoading: false);
                      },
                    ),
                ],
              ),
            ),
          Expanded(
            child: _loading
                ? FileSkeleton(grid: _currentView != _CatView.list)
                : _items.isEmpty && _error != null
                    ? EmptyState(
                        icon: Icons.cloud_off,
                        title: l10n.loadFailed(_error!),
                        actionLabel: l10n.retry,
                        onAction: _load,
                      )
                    : _items.isEmpty
                    ? EmptyState(
                        icon: Icons.folder_off_outlined,
                        title: l10n.noFiles,
                        subtitle: l10n.noFilesInCategory,
                      )
                    : RefreshIndicator(
                        onRefresh: () =>
                            _load(showLoading: false, useCache: false),
                        child: NotificationListener<ScrollNotification>(
                          onNotification: _onScroll,
                          child: LayoutBuilder(
                            builder: (context, box) => CustomScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          slivers: [
                            if (!wide)
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: EdgeInsets.fromLTRB(
                                    pagePad, 16, pagePad, 6),
                                child: _buildSectionHeader(),
                              ),
                            ),
                            // 刚切换排序、尚未分组时先按普通画廊显示
                            if (_isTimeline && _months.isNotEmpty)
                              SliverPadding(
                                padding: EdgeInsets.fromLTRB(
                                    4, 6, 4, MediaQuery.of(context).padding.bottom + 16),
                                sliver: _buildTimeline(box.maxWidth - 8),
                              )
                            else if (_currentView == _CatView.gallery)
                              SliverPadding(
                                padding: EdgeInsets.fromLTRB(
                                    4, 6, 4, MediaQuery.of(context).padding.bottom + 16),
                                sliver: SliverGrid(
                                  gridDelegate: fileGridDelegate(context, gallery: true),
                                  delegate: SliverChildBuilderDelegate(
                                    (context, index) {
                                      final obj = _items[index];
                                      return _buildGalleryItem(obj);
                                    },
                                    childCount: _items.length,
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
                                    (context, index) {
                                      final obj = _items[index];
                                      return _buildGridItem(obj);
                                    },
                                    childCount: _items.length,
                                  ),
                                ),
                              )
                            else
                              SliverPadding(
                                padding: EdgeInsets.fromLTRB(
                                    pagePad,
                                    6,
                                    pagePad,
                                    MediaQuery.of(context).padding.bottom + 16),
                                sliver: SliverList(
                                  delegate: SliverChildBuilderDelegate(
                                    (context, index) {
                                      final obj = _items[index];
                                      if (wide) return buildTableRow(obj);
                                      final isSelected =
                                          selectionMode && selected.contains(obj);
                                      return ItemEnter(
                                        child: FileRow(
                                          type: obj.type,
                                          name: obj.name,
                                          meta: formatBytes(obj.size),
                                          selected: isSelected,
                                          leading: selectionMode
                                              ? Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    GestureDetector(
                                                      onTap: () =>
                                                          toggleSelect(obj),
                                                      child: RoundCheck(
                                                          on: isSelected),
                                                    ),
                                                    const SizedBox(width: 12),
                                                    FileTile(
                                                        type: obj.type,
                                                        name: obj.name),
                                                  ],
                                                )
                                              : null,
                                          trailing: selectionMode
                                              ? null
                                              : Icon(Icons.chevron_right,
                                                  size: 20,
                                                  color: AppColors.ink3),
                                          onTap: () {
                                            if (selectionMode) {
                                              toggleSelect(obj);
                                            } else {
                                              _open(obj);
                                            }
                                          },
                                          onLongPress: (details) {
                                            if (!selectionMode) {
                                              setSelectionMode(true);
                                            }
                                            toggleSelect(obj);
                                          },
                                        ),
                                      );
                                    },
                                    childCount: _items.length,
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
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2),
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
      bottomNavigationBar:
          selectionMode && !wide ? buildActionBar() : null,
      ),
    );
  }

  /// 网格视图项（与存储页网格一致，支持多选）
  Widget _buildGridItem(FileItemModel obj) {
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
                style:
                    TextStyle(fontSize: 12, color: AppColors.ink, height: 1.3),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 按月分组的画廊。逐行构建且行高已知：上万张照片也能直接跳到任意月份
  Widget _buildTimeline(double width) {
    const gap = 4.0;
    const headerHeight = 48.0;
    final columns = isCompact(context) ? 3 : (width / (190 + gap)).ceil();
    final tile = (width - gap * (columns - 1)) / columns;
    final rows = <({MonthGroup group, int? start})>[];
    _monthOffsets.clear();
    var offset = 0.0;
    for (final group in _months) {
      _monthOffsets[group.month] = offset;
      rows.add((group: group, start: null));
      offset += headerHeight;
      for (var i = 0; i < group.files.length; i += columns) {
        rows.add((group: group, start: i));
        offset += tile + gap;
      }
    }
    return SliverVariedExtentList(
      key: _timelineKey,
      itemExtentBuilder: (i, _) => i >= rows.length
          ? null
          : rows[i].start == null
              ? headerHeight
              : tile + gap,
      delegate: _ExactExtentDelegate(offset, childCount: rows.length,
          (context, i) {
        final (:group, :start) = rows[i];
        if (start == null) return _buildMonthHeader(group);
        return Padding(
          padding: const EdgeInsets.only(bottom: gap),
          child: Row(
            spacing: gap,
            children: [
              for (final f in group.files.skip(start).take(columns))
                SizedBox(width: tile, height: tile, child: _buildGalleryItem(f)),
            ],
          ),
        );
      }),
    );
  }

  String _monthLabel(DateTime month) =>
      MaterialLocalizations.of(context).formatMonthYear(month);

  /// 月份标题：点击选择要跳转的月份
  Widget _buildMonthHeader(MonthGroup group) => Builder(
        builder: (ctx) => Tooltip(
          message: l10n.jumpToDate,
          child: InkWell(
            onTap: () => showActionMenu(context, menuAnchor(ctx), [
              for (final m in _months)
                (
                  icon: Icons.calendar_month_outlined,
                  label: '${_monthLabel(m.month)} · ${m.files.length}',
                  danger: false,
                  onTap: () => _jumpToMonth(m.month)
                ),
            ]),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(_monthLabel(group.month),
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.ink)),
                  ),
                  Icon(Icons.calendar_month_outlined,
                      size: 20, color: AppColors.ink3),
                ],
              ),
            ),
          ),
        ),
      );

  void _jumpToMonth(DateTime month) {
    final timeline = _timelineKey.currentContext;
    final offset = _monthOffsets[month];
    if (timeline == null || offset == null) return;
    final sliver = timeline.findRenderObject() as RenderSliver;
    final position = Scrollable.of(timeline).position;
    position.jumpTo((sliver.constraints.precedingScrollExtent + offset)
        .clamp(0.0, position.maxScrollExtent));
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
}

/// 提供准确的总高度：框架默认按已构建的行估算，会使跳转到靠后的月份时落点偏前
class _ExactExtentDelegate extends SliverChildBuilderDelegate {
  final double extent;
  const _ExactExtentDelegate(this.extent, super.builder, {super.childCount});

  @override
  double? estimateMaxScrollOffset(int firstIndex, int lastIndex,
          double leadingScrollOffset, double trailingScrollOffset) =>
      extent;
}
