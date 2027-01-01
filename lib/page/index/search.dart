import 'dart:async';

import 'package:flutter/material.dart';
import 'package:cloudpavilion/page/index/FileSelectionMixin.dart';
import 'package:cloudpavilion/config/Responsive.dart';
import 'package:cloudpavilion/api/FileApi.dart';
import 'package:cloudpavilion/config/AppTheme.dart';
import 'package:cloudpavilion/config/AppWidgets.dart';
import 'package:cloudpavilion/enums/FileType.dart';
import 'package:cloudpavilion/model/FileItemModel.dart';
import 'package:cloudpavilion/model/FileListPage.dart';
import 'package:cloudpavilion/page/preview/AudioPlayerPage.dart';
import 'package:cloudpavilion/page/preview/PreviewPage.dart';
import 'package:cloudpavilion/util/AudioPlayerService.dart';
import 'package:cloudpavilion/util/ErrorText.dart';
import 'package:cloudpavilion/util/SpUtils.dart';
import 'package:cloudpavilion/l10n/l10n.dart';

/// 文件搜索页（V4 list files 支持 name 查询条件）
class SearchPage extends StatefulWidget {
  /// 打开搜索时所在的文件夹；非空且不是根目录时可限定在其中搜索
  final String? folderUri;

  const SearchPage({super.key, this.folderUri});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage>
    with FileSelectionMixin<SearchPage> {
  final _fieldFocus = FocusNode();

  @override
  List<FileItemModel> get visibleItems => _visible;

  @override
  void afterAction() => _search(_keyword);

  @override
  bool canOpen(FileItemModel obj) => !obj.isDir;

  @override
  void openSearch() => _fieldFocus.requestFocus();

  @override
  String? get currentFolderUri => widget.folderUri;

  // 手机上长按进入多选时收起键盘
  @override
  ValueChanged<bool>? get onSelectionChanged => isDesktopOS
      ? null
      : (selecting) {
          if (selecting) _fieldFocus.unfocus();
        };

  @override
  Future<void> openItem(FileItemModel obj) async {
    if (obj.isDir) return;
    // 打开结果说明这个关键词有用，记入最近搜索
    if (_keyword.isNotEmpty) _syncRecents(_keyword);
    if (FileType.isAudio(obj.type, obj.name)) {
      // 音频：以全站音频库为播放列表，定位到当前歌曲开始播放
      AudioPlayerService.instance.playFromLibrary(obj);
      openPage(context, const AudioPlayerPage(),
          maxWidth: 560, fullWindow: true);
      return;
    }
    final changed = await openPage<bool>(
      context,
      PreviewPage(
        fileUri: obj.path,
        fileName: obj.name,
        siblings: _visible,
        initialIndex: _visible.indexOf(obj),
      ),
      maxWidth: double.infinity,
      fullWindow: true,
    );
    if (changed == true && mounted) afterAction();
  }
  final TextEditingController _controller = TextEditingController();
  List<FileItemModel> _results = [];
  List<String> _recents = [];
  /// 上次搜索的错误文案；非空时显示错误而不是「无结果」
  String? _error;

  /// 类型过滤；null 表示全部
  // 客户端过滤：服务端的 category 参数会覆盖整个查询（丢掉关键词）
  _Filter? _filter;
  bool _inFolder = false;

  /// 站点是否启用全文搜索（文档内容检索）
  bool _ftsEnabled = false;

  /// 内容搜索模式：结果来自 /file/search 而非按文件名过滤
  bool _inContent = false;

  /// 内容搜索的匹配片段（按文件 URI）
  Map<String, String> _snippets = {};

  /// 内容搜索的总命中数（offset 翻页判断用）
  int _ftsTotal = 0;

  /// 搜索序号：丢弃旧请求的结果
  int _seq = 0;

  List<FileItemModel> get _visible => _filter == null
      ? _results
      : _results.where(_filter!.matches).toList();

  bool get _canScope =>
      widget.folderUri != null && widget.folderUri != FileApi.myRootUri;

  String _uriFor(String keyword) =>
      '${_inFolder ? widget.folderUri : FileApi.myRootUri}'
      '?name=${Uri.encodeQueryComponent(keyword)}';
  bool _searched = false;
  bool _loading = false;
  /// 当前搜索关键词（加载更多时复用，避免用户改动输入框导致翻页错乱）
  String _keyword = '';
  /// 下一页游标（搜索走游标分页，翻页必须回传 next_token）
  String _nextToken = '';
  /// 是否正在加载下一页（防重复触发）
  bool _loadingMore = false;

  /// 是否还有更多结果可加载（内容搜索按总数判断，名字搜索按游标）
  bool get _hasMore =>
      _inContent ? _results.length < _ftsTotal : _nextToken.isNotEmpty;

  /// 行副标题：内容搜索显示匹配片段，其余按文件夹 / 大小
  String _metaFor(FileItemModel obj) {
    if (_inContent) {
      final snippet =
          _snippets[obj.path]?.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (snippet != null && snippet.isNotEmpty) {
        return snippet.length > 90
            ? '${snippet.substring(0, 90)}…'
            : snippet;
      }
    }
    return obj.isDir ? l10n.folder : formatBytes(obj.size);
  }

  /// 停止输入后自动搜索
  Timer? _typing;

  @override
  void initState() {
    super.initState();
    _syncRecents();
    FileApi.isFtsEnabled().then((v) {
      if (mounted) setState(() => _ftsEnabled = v);
    });
  }

  /// 读取最近搜索（按站点 + 账号隔离）；传入 [keyword] 时一并记录
  Future<void> _syncRecents([String? keyword]) async {
    final key = 'search_recents|'
        '${await SpUtils.getString('CurrentBaseUrl')}|'
        '${await SpUtils.getString('currentUserName')}';
    final recents = [...await SpUtils.getStringList(key)];
    if (keyword != null && !recents.contains(keyword)) {
      recents.insert(0, keyword);
      if (recents.length > 5) recents.removeLast();
      await SpUtils.setStringList(key, recents);
    }
    if (mounted) setState(() => _recents = recents);
  }

  @override
  void dispose() {
    _typing?.cancel();
    _controller.dispose();
    _fieldFocus.dispose();
    super.dispose();
  }

  void _onTyping(String text) {
    _typing?.cancel();
    final kw = text.trim();
    if (kw.isEmpty) {
      // 清空输入框：回到最近搜索，并丢弃进行中的请求
      if (selectionMode) exitSelection();
      _seq++;
      _loadingMore = false;
      setState(() {
        _searched = false;
        _loading = false;
        _keyword = '';
        _results = [];
        _nextToken = '';
        _snippets = {};
        _ftsTotal = 0;
        _error = null;
      });
      return;
    }
    if (kw == _keyword) return;
    _typing = Timer(const Duration(milliseconds: 500),
        () => _search(kw, remember: false));
  }

  /// [remember] 为 false（边输边搜）时不记入最近搜索
  Future<void> _search(String keyword, {bool remember = true}) async {
    _typing?.cancel();
    final kw = keyword.trim();
    if (kw.isEmpty) return;
    if (selectionMode) exitSelection();
    final seq = ++_seq;
    _loadingMore = false;
    setState(() {
      _loading = true;
      _searched = true;
      _keyword = kw;
      _error = null;
    });
    if (remember) _syncRecents(kw);
    try {
      if (_inContent) {
        final data = await FileApi.searchFullText(kw);
        if (!mounted || seq != _seq) return;
        final hits = (data['hits'] as List?) ?? const [];
        setState(() {
          _results = hits
              .whereType<Map>()
              .where((h) => h['file'] is Map)
              .map((h) =>
                  FileItemModel.fromJson(Map<String, dynamic>.from(h['file'])))
              .toList();
          _snippets = {
            for (final h in hits.whereType<Map>())
              if (h['file'] is Map)
                (h['file'] as Map)['path']?.toString() ?? '':
                    (h['content'] ?? '').toString(),
          };
          _ftsTotal = (data['total'] as num?)?.toInt() ?? 0;
          _nextToken = '';
          _loading = false;
        });
      } else {
        final data = await FileApi.listFiles(_uriFor(kw), useCache: false);
        if (!mounted || seq != _seq) return;
        final page = FileListPage.fromData(data);
        setState(() {
          _results = page.items;
          _nextToken = page.nextToken;
          _snippets = {};
          _ftsTotal = 0;
          _loading = false;
        });
      }
      _fill();
    } catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() {
        _error = errorText(e, l10n.requestFailed);
        _results = [];
        _nextToken = '';
        _loading = false;
      });
    }
  }

  /// 加载下一页搜索结果（滚动到底部时触发）；返回是否成功
  Future<bool> _loadMore() async {
    if (_loadingMore || !_hasMore || _keyword.isEmpty) return false;
    final seq = _seq;
    _loadingMore = true;
    try {
      if (_inContent) {
        final data =
            await FileApi.searchFullText(_keyword, offset: _results.length);
        if (!mounted || seq != _seq) return false;
        final hits = (data['hits'] as List?) ?? const [];
        final more = hits
            .whereType<Map>()
            .where((h) => h['file'] is Map)
            .map((h) =>
                FileItemModel.fromJson(Map<String, dynamic>.from(h['file'])))
            .toList();
        setState(() {
          _results = [..._results, ...more];
          _snippets = {
            ..._snippets,
            for (final h in hits.whereType<Map>())
              if (h['file'] is Map)
                (h['file'] as Map)['path']?.toString() ?? '':
                    (h['content'] ?? '').toString(),
          };
          _ftsTotal = (data['total'] as num?)?.toInt() ?? _ftsTotal;
        });
        return true;
      }
      final data = await FileApi.listFiles(_uriFor(_keyword),
          nextPageToken: _nextToken, useCache: false);
      if (!mounted || seq != _seq) return false;
      final page =
          FileListPage.fromData(data, loadedBefore: _results.length);
      setState(() {
        _results = [..._results, ...page.items];
        // 空页但仍有 token：防止无限续拉
        _nextToken = page.items.isEmpty ? '' : page.nextToken;
      });
      return true;
    } catch (_) {
      // 保留已有结果，只提示失败；滚动到底部时再试
      if (mounted && seq == _seq) {
        ScaffoldMessenger.of(context)
            .showSnackBar(appSnack(l10n.loadMoreFailedRetry));
      }
      return false;
    } finally {
      if (seq == _seq) _loadingMore = false;
    }
  }

  /// 过滤后结果太少、滚动不起来时自动续页
  Future<void> _fill() async {
    while (mounted && _filter != null && _visible.length < 20) {
      if (!await _loadMore()) return;
    }
  }

  Widget _buildFilters() => SizedBox(
        height: 52,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: pagePad, vertical: 8),
          children: [
            if (_canScope) ...[
              FilterChip(
                label: Text(l10n.searchInFolder),
                selected: _inFolder,
                onSelected: (v) {
                  setState(() => _inFolder = v);
                  _search(_keyword.isEmpty ? _controller.text : _keyword);
                },
              ),
              const SizedBox(width: 8),
            ],
            if (_ftsEnabled) ...[
              FilterChip(
                label: Text(l10n.searchContent),
                selected: _inContent,
                onSelected: (v) {
                  setState(() => _inContent = v);
                  _search(_keyword.isEmpty ? _controller.text : _keyword);
                },
              ),
              const SizedBox(width: 8),
            ],
            for (final f in [null, ..._Filter.values]) ...[
              ChoiceChip(
                label: Text(f?.label ?? l10n.filterAll),
                selected: _filter == f,
                onSelected: (_) {
                  if (selectionMode) exitSelection();
                  setState(() => _filter = f);
                  _fill();
                },
              ),
              const SizedBox(width: 8),
            ],
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    // 订阅主题：深浅色切换时重建页面
    Theme.of(context);
    final wide = useToolbar(context);
    return PopScope(
      canPop: !selectionMode,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) exitSelection();
      },
      child: Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          if (selectionMode && !wide)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: pagePad),
              child: PageHeader(
                leading: IconTile(icon: Icons.close, onTap: exitSelection),
                title: l10n.selectedCount(selected.length),
                actions: [
                  TextButton(
                    onPressed: () => selectAll(_visible),
                    child: Text(l10n.selectAll),
                  ),
                ],
              ),
            ),
          // 保留在树中：退出多选后输入框状态不变
          Offstage(
            offstage: selectionMode && !wide,
            child: Padding(
            padding: EdgeInsets.fromLTRB(
                pagePad, MediaQuery.of(context).padding.top + 8, pagePad, 0),
            child: Row(
              children: [
                IconTile(
                  icon: Icons.arrow_back_ios_new,
                  filled: false,
                  onTap: () => Navigator.pop(context),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      border: Border.all(color: AppColors.line),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: const [
                        BoxShadow(
                          color: AppColors.shadow,
                          blurRadius: 12,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: TextField(
                      controller: _controller,
                      focusNode: _fieldFocus,
                      autofocus: true,
                      textInputAction: TextInputAction.search,
                      onSubmitted: _search,
                      onChanged: _onTyping,
                      style: TextStyle(
                          fontSize: 14.5, color: AppColors.ink),
                      decoration: InputDecoration(
                        hintText: l10n.searchFiles,
                        hintStyle: TextStyle(color: AppColors.ink3),
                        border: InputBorder.none,
                        prefixIcon: Icon(Icons.search,
                            size: 22, color: AppColors.ink3),
                        contentPadding: EdgeInsets.symmetric(vertical: 13),
                      ),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    textStyle: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  child: Text(l10n.cancel),
                ),
              ],
            ),
          )),
          if (!selectionMode)
            _buildFilters()
          else if (wide)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: pagePad),
              child: buildToolbar(idle: const SizedBox.shrink()),
            ),
          Expanded(
            // 快捷键只包住结果区，避免抢走输入框的退格 / 全选
            child: buildFileArea(active: false, child: _buildBody()),
          ),
        ],
      ),
      bottomNavigationBar:
          selectionMode && !wide ? buildActionBar() : null,
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const FileSkeleton();
    }
    if (!_searched) {
      if (_recents.isEmpty) {
        return EmptyState(
          icon: Icons.search,
          title: l10n.searchPrompt,
          subtitle: l10n.searchPromptHint,
        );
      }
      return ListView(
        padding: EdgeInsets.fromLTRB(pagePad, 16, pagePad,
            MediaQuery.of(context).padding.bottom + 16),
        children: [
          SectionHeader(title: l10n.recentSearches),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _recents
                .map((kw) => GestureDetector(
                      onTap: () {
                        _controller.text = kw;
                        _search(kw);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          border: Border.all(color: AppColors.line),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          kw,
                          style: TextStyle(
                              fontSize: 12.5, color: AppColors.ink2),
                        ),
                      ),
                    ))
                .toList(),
          ),
        ],
      );
    }
    if (_error != null) {
      return EmptyState(
        icon: Icons.cloud_off,
        title: l10n.loadFailed(_error!),
        actionLabel: l10n.retry,
        onAction: () => _search(_keyword),
      );
    }
    final visible = _visible;
    if (visible.isEmpty && !_hasMore) {
      return EmptyState(
        icon: Icons.search_off,
        title: l10n.noSearchResults,
        subtitle: l10n.noSearchResultsHint,
      );
    }
    return NotificationListener<ScrollNotification>(
      // 滚动到底部自动续拉下一页（搜索走游标分页）
      onNotification: (n) {
        if (n.metrics.extentAfter < 400) _loadMore();
        return false;
      },
      child: ListView.builder(
      padding: EdgeInsets.fromLTRB(pagePad, 6, pagePad,
          MediaQuery.of(context).padding.bottom + 16),
      // 末尾多一项：还有下一页时显示加载指示
      itemCount: visible.length + (_hasMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= visible.length) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }
        final obj = visible[index];
        final isSelected = selectionMode && selected.contains(obj);
        return itemGestures(
          obj,
          FileRow(
            type: obj.type,
            name: obj.name,
            meta: _metaFor(obj),
            selected: isSelected,
            leading: selectionMode
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      RoundCheck(on: isSelected),
                      const SizedBox(width: 12),
                      FileTile(type: obj.type, name: obj.name),
                    ],
                  )
                : null,
            onTap: () => tapItem(obj),
          ),
        );
      },
      ),
    );
  }
}

enum _Filter {
  folder,
  image,
  video,
  audio,
  doc;

  String get label => switch (this) {
        folder => l10n.folder,
        image => l10n.images,
        video => l10n.videos,
        audio => l10n.music,
        doc => l10n.documents,
      };

  bool matches(FileItemModel f) => switch (this) {
        folder => f.isDir,
        image => FileType.isImage(f.type, f.name),
        video => FileType.isVideo(f.type, f.name),
        audio => FileType.isAudio(f.type, f.name),
        doc => FileType.isDoc(f.type, f.name),
      };
}
