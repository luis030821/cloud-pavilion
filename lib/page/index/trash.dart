import 'dart:math';

import 'package:flutter/material.dart';
import 'package:cloudpavilion/api/FileApi.dart';
import 'package:cloudpavilion/config/AppTheme.dart';
import 'package:cloudpavilion/config/AppWidgets.dart';
import 'package:cloudpavilion/model/FileItemModel.dart';
import 'package:cloudpavilion/model/FileListPage.dart';
import 'package:cloudpavilion/util/ErrorText.dart';
import 'package:cloudpavilion/util/unlockDelete.dart';
import 'package:cloudpavilion/l10n/l10n.dart';

/// 回收站管理页
class TrashPage extends StatefulWidget {
  const TrashPage({super.key});

  @override
  State<TrashPage> createState() => _TrashPageState();
}

class _TrashPageState extends State<TrashPage> {
  List<FileItemModel> _items = [];
  bool _loading = true;
  String? _error;

  /// 多选中的项目（路径）
  final Set<String> _selected = {};

  List<FileItemModel> get _picked =>
      [for (final f in _items) if (_selected.contains(f.path)) f];

  void _toggle(FileItemModel obj) => setState(() {
        if (!_selected.remove(obj.path)) _selected.add(obj.path);
      });
  // 排序
  String _orderBy = '';
  String _orderDirection = '';
  /// 下一页游标（游标分页；空串表示已到末页）
  String _nextToken = '';
  /// 是否正在加载下一页（防重复触发）
  bool _loadingMore = false;

  /// 是否还有更多文件可加载
  bool get _hasMore => _nextToken.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool showLoading = true, bool useCache = true}) async {
    if (showLoading) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final data = await FileApi.listFiles(FileApi.trashUri,
          orderBy: _orderBy, orderDirection: _orderDirection, useCache: useCache);
      if (!mounted) return;
      final page = FileListPage.fromData(data);
      setState(() {
        _items = page.items;
        _selected.retainAll({for (final f in page.items) f.path});
        _nextToken = page.nextToken;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      final message = errorText(e, l10n.requestFailed);
      setState(() {
        _loading = false;
        _error = message;
      });
      if (_items.isNotEmpty) {
        ScaffoldMessenger.of(context)
            .showSnackBar(appSnack(l10n.loadFailed(message)));
      }
    }
  }

  /// 加载下一页（滚动到底部时触发）
  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore) return;
    _loadingMore = true;
    try {
      final data = await FileApi.listFiles(FileApi.trashUri,
          orderBy: _orderBy,
          orderDirection: _orderDirection,
          nextPageToken: _nextToken,
          useCache: false);
      if (!mounted) return;
      final page =
          FileListPage.fromData(data, loadedBefore: _items.length);
      setState(() {
        _items = [..._items, ...page.items];
        _nextToken = page.nextToken;
      });
      if (page.items.isEmpty) setState(() => _nextToken = '');
    } catch (_) {
      // 加载更多失败不打断已有列表
    } finally {
      _loadingMore = false;
    }
  }

  /// 设置排序字段并刷新
  void _setOrder(String field) {
    setState(() {
      _orderBy = field;
      if (field.isEmpty) _orderDirection = '';
    });
    _load(showLoading: false);
  }

  /// 恢复文件
  Future<void> _restore(List<FileItemModel> items) async {
    final paths = items.map((e) => e.path).toList();
    try {
      for (var i = 0; i < paths.length; i += 500) {
        await FileApi.restoreFiles(
            paths.sublist(i, min(i + 500, paths.length)));
      }
    } catch (e) {
      // 网络 / 业务失败：明确提示，避免「已恢复」但实际未恢复
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(appSnack(l10n.restoreFailed(errorText(e, l10n.unknownError))));
      // 可能已恢复一部分
      _load(showLoading: false, useCache: false);
      return;
    }
    if (!mounted) return;
    setState(_selected.clear);
    _load(showLoading: false, useCache: false);
    ScaffoldMessenger.of(context).showSnackBar(appSnack(items.length == 1
        ? l10n.itemRestored(items.first.name)
        : l10n.itemsRestored(items.length)));
  }

  /// 彻底删除
  Future<void> _deleteForever(List<FileItemModel> items) async {
    final confirmed = await _confirm(
        l10n.deleteForever,
        items.length == 1
            ? l10n.deleteForeverConfirm(items.first.name)
            : l10n.deleteForeverManyConfirm(items.length));
    if (confirmed != true) return;
    final paths = items.map((e) => e.path).toList();
    var ok = true;
    for (var i = 0; ok && i < paths.length; i += 500) {
      if (!mounted) return;
      ok = await deleteWithUnlock(
          context, paths.sublist(i, min(i + 500, paths.length)),
          skipSoftDelete: true);
    }
    if (!mounted) return;
    if (ok) setState(_selected.clear);
    _load(showLoading: false, useCache: false);
    if (!ok) return;
    ScaffoldMessenger.of(context).showSnackBar(appSnack(items.length == 1
        ? l10n.itemDeletedForever(items.first.name)
        : l10n.itemsDeletedForever(items.length)));
  }

  /// 一键清空
  Future<void> _emptyTrash() async {
    if (_items.isEmpty) return;
    // 先取完所有页：确认框中的数量与实际删除的一致，不会漏掉未加载的文件
    while (_hasMore) {
      final before = _items.length;
      await _loadMore();
      if (!mounted) return;
      if (_items.length == before) break;
    }
    final confirmed = await _confirm(l10n.emptyTrash,
        l10n.emptyTrashConfirm(_items.length));
    if (confirmed != true) return;
    final paths = _items.map((e) => e.path).toList();
    var ok = true;
    // 服务端限制单次操作的文件数，分批删除
    for (var i = 0; ok && i < paths.length; i += 500) {
      if (!mounted) return;
      ok = await deleteWithUnlock(
          context, paths.sublist(i, min(i + 500, paths.length)),
          skipSoftDelete: true);
    }
    if (!mounted) return;
    _load(showLoading: false, useCache: false);
    if (!ok) return;
    ScaffoldMessenger.of(context).showSnackBar(appSnack(l10n.trashEmptied));
  }

  Future<bool?> _confirm(String title, String content) {
    return showAppConfirm(
      context: context,
      title: title,
      content: content,
      danger: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    // 订阅主题：深浅色切换时重建页面
    Theme.of(context);
    final selecting = _selected.isNotEmpty;
    return PopScope(
      canPop: !selecting,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) setState(_selected.clear);
      },
      child: Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: pagePad),
            child: selecting
                ? PageHeader(
                    leading: IconTile(
                        icon: Icons.close,
                        onTap: () => setState(_selected.clear)),
                    title: l10n.selectedCount(_selected.length),
                    actions: [
                      IconButton(
                        tooltip: l10n.selectAll,
                        icon: const Icon(Icons.select_all),
                        onPressed: () => setState(() => _selected
                            .addAll(_items.map((e) => e.path))),
                      ),
                      IconButton(
                        tooltip: l10n.restore,
                        icon: Icon(Icons.restore, color: AppColors.primary),
                        onPressed: () => _restore(_picked),
                      ),
                      IconButton(
                        tooltip: l10n.deleteForever,
                        icon: const Icon(Icons.delete_forever,
                            color: AppColors.danger),
                        onPressed: () => _deleteForever(_picked),
                      ),
                    ],
                  )
                : PageHeader(
              title: l10n.trash,
              secondary: true,
              // 宽屏由侧边栏直接打开时没有上一页
              leading: !Navigator.canPop(context)
                  ? null
                  : IconTile(
                      icon: Icons.arrow_back_ios_new,
                      filled: false,
                      compact: true,
                      onTap: () => Navigator.pop(context),
                    ),
              actions: [
                TextButton(
                  onPressed: _items.isEmpty ? null : _emptyTrash,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    disabledForegroundColor: AppColors.ink3,
                    textStyle: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  child: Text(l10n.emptyAction),
                ),
              ],
            ),
          ),
          // 第二行：列表头 + 排序（顶栏保持标题 + 清空，信息下沉）
          if (!_loading && (_error == null || _items.isNotEmpty))
            Padding(
              padding: EdgeInsets.fromLTRB(pagePad, 0, pagePad, 6),
              child: SectionHeader(
                title: l10n.allFiles,
                count: '${_items.length}',
                trailing: SortChip(
                  options: [
                    SortOption('', l10n.sortDefault),
                    SortOption('name', l10n.sortByName),
                    SortOption('size', l10n.sortBySize),
                    SortOption('updated_at', l10n.sortByDeleted),
                  ],
                  value: _orderBy,
                  direction: _orderDirection,
                  onChanged: _setOrder,
                  onToggleDirection: () {
                    setState(() {
                      _orderDirection = _orderDirection == 'desc'
                          ? 'asc'
                          : 'desc';
                    });
                    _load(showLoading: false);
                  },
                ),
              ),
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _items.isEmpty && _error != null
                    ? EmptyState(
                        icon: Icons.cloud_off,
                        title: l10n.loadFailed(_error!),
                        actionLabel: l10n.retry,
                        onAction: () => _load(useCache: false),
                      )
                    : _items.isEmpty
                    ? EmptyState(
                        icon: Icons.delete_outline,
                        title: l10n.trashIsEmpty,
                        subtitle: l10n.trashIsEmptyHint,
                      )
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: NotificationListener<ScrollNotification>(
                          // 滚动到底部自动续拉下一页（游标分页）
                          onNotification: (n) {
                            if (n.metrics.extentAfter < 400) _loadMore();
                            return false;
                          },
                          child: ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(pagePad, 6, pagePad,
                              MediaQuery.of(context).padding.bottom + 16),
                          // 末尾多一项：还有下一页时显示加载指示
                          itemCount: _items.length + (_hasMore ? 1 : 0),
                          itemBuilder: (context, index) {
                            if (index >= _items.length) {
                              return const Padding(
                                padding: EdgeInsets.symmetric(vertical: 16),
                                child: Center(
                                  child: SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2),
                                  ),
                                ),
                              );
                            }
                            final obj = _items[index];
                            return FileRow(
                              type: obj.type,
                              name: obj.name,
                              meta: '${formatBytes(obj.size)} · ${formatDate(obj.updatedAt ?? obj.createdAt)}',
                              selected: _selected.contains(obj.path),
                              // 点击选中，便于批量恢复 / 删除
                              onTap: () => _toggle(obj),
                              leading: selecting
                                  ? RoundCheck(
                                      on: _selected.contains(obj.path))
                                  : Opacity(
                                      opacity: 0.55,
                                      child: FileTile(
                                          type: obj.type, name: obj.name),
                                    ),
                              trailing: selecting ? null : Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: l10n.restore,
                                    icon: Icon(Icons.restore,
                                        size: 20, color: AppColors.primary),
                                    onPressed: () => _restore([obj]),
                                  ),
                                  IconButton(
                                    tooltip: l10n.deleteForever,
                                    icon: const Icon(Icons.delete_forever,
                                        size: 20, color: AppColors.danger),
                                    onPressed: () => _deleteForever([obj]),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                        ),
                      ),
          ),
        ],
      ),
      ),
    );
  }
}
