import 'dart:async';
import 'package:cloudpavilion/util/WorkflowTaskManager.dart';
import 'package:cloudpavilion/api/WorkflowApi.dart';
import 'dart:math' show max, min;

import 'package:cloudpavilion/page/tools/notices.dart';
import 'package:flutter/foundation.dart' show kIsWeb, setEquals;
import 'package:flutter/gestures.dart'
    show
        GestureDisposition,
        GestureMultiDragStartCallback,
        MultiDragGestureRecognizer,
        MultiDragPointerState,
        PointerDeviceKind,
        kDoubleTapTimeout,
        kPrimaryButton,
        kTouchSlop;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloudpavilion/config/Responsive.dart';
import 'package:cloudpavilion/api/FileApi.dart';
import 'package:cloudpavilion/api/ShareApi.dart';
import 'package:cloudpavilion/config/AppTheme.dart';
import 'package:cloudpavilion/config/AppWidgets.dart';
import 'package:cloudpavilion/enums/FileType.dart';
import 'package:cloudpavilion/exception/LockConflictException.dart';
import 'package:cloudpavilion/model/FileItemModel.dart';
import 'package:cloudpavilion/config/FileTable.dart';
import 'package:cloudpavilion/page/index/offline.dart';
import 'package:cloudpavilion/page/index/search.dart';
import 'package:cloudpavilion/page/tools/FolderPicker.dart';
import 'package:cloudpavilion/page/tools/ShareSheet.dart';
import 'package:cloudpavilion/util/DownloadManager.dart';
import 'package:cloudpavilion/util/ErrorText.dart';
import 'package:cloudpavilion/util/Pins.dart';
import 'package:cloudpavilion/util/SpUtils.dart';
import 'package:cloudpavilion/l10n/l10n.dart';

/// 右侧详情面板是否展开（全局共用，持久化）
final ValueNotifier<bool> detailsPanelOpen = _loadDetailsPanel();

ValueNotifier<bool> _loadDetailsPanel() {
  final notifier = ValueNotifier(true);
  SpUtils.getBool('detailsPanel', true).then((v) => notifier.value = v);
  return notifier;
}

bool hasDetailsPanel(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= 1200;

// 比选中延迟长，慢一点的双击也能打开（GNOME 默认 400ms，Windows 500ms）
const _doubleClickWindow = Duration(milliseconds: 400);

/// 文件多选与批量操作（存储页 / 分类页共用）
///
/// 提供：多选状态、底部操作条（下载 / 分享 / 删除 / 更多）、
/// 删除 / 移动 / 复制 / 重命名 / 分享 / 下载等批量操作与配套对话框。
/// 批量操作完成后调用 [afterAction] 刷新列表；文件夹下载通过
/// [onFolderDownload] 由使用方提供（不支持时提示）。
///
/// 注意：mixin 成员均为公开名（跨库复用，无法使用库级私有标识符），
/// 使用方混入后可直接调用 selectionMode / selected 等。
mixin FileSelectionMixin<T extends StatefulWidget> on State<T> {
  /// 是否处于多选模式
  bool selectionMode = false;

  /// 当前选中的文件
  final Set<FileItemModel> selected = {};

  /// 当前浏览目录的持久化 key
  String get menuKey => 'currentMenu';

  /// 多选状态变化回调（用于隐藏底部主导航栏）
  ValueChanged<bool>? get onSelectionChanged => null;

  /// 文件夹打包下载（可选；未提供时选中文件夹会提示不支持）
  Future<void> Function(FileItemModel dir)? onFolderDownload;

  /// 批量操作完成后的列表刷新（由使用方提供）
  void afterAction();

  /// 当前列表中的文件（用于 Shift 连选、全选）
  List<FileItemModel> get visibleItems;

  /// 打开文件 / 进入文件夹
  void openItem(FileItemModel obj);

  /// 是否提供「打开」（搜索结果里的文件夹无法打开）
  bool canOpen(FileItemModel obj) => true;

  /// Ctrl+F
  void openSearch() =>
      openPage(context, SearchPage(folderUri: currentFolderUri));

  /// 返回上级（无上级的页面忽略）
  void goUp() {}

  /// 页面焦点：仅当焦点在文件区时响应快捷键，不影响输入框
  final FocusNode pageFocus = FocusNode();
  FileItemModel? _anchor;
  /// 方向键当前所在项（Shift 扩选时锚点不动、它移动）
  FileItemModel? _cursor;
  final _areaKey = GlobalKey();
  String? _lastTapPath;
  DateTime _lastTapAt = DateTime(0);
  Timer? _selectTimer; // 单击选中延后执行，给双击留时间

  @override
  void dispose() {
    _selectTimer?.cancel();
    pageFocus.dispose();
    super.dispose();
  }

  void _select(Iterable<FileItemModel> items) {
    _selectTimer?.cancel();
    final next = items.toSet();
    setState(() {
      selected
        ..clear()
        ..addAll(next);
      selectionMode = next.isNotEmpty;
    });
    onSelectionChanged?.call(selectionMode);
  }

  /// 列表刷新后按路径恢复选中项（刷新会产生新的对象）
  void reselect(List<FileItemModel> items) {
    if (selected.isEmpty) return;
    final paths = selected.map((e) => e.path).toSet();
    _select(items.where((e) => paths.contains(e.path)));
  }

  /// 点击文件。触屏：打开，多选模式下切换选中；
  /// 桌面：单击选中、双击打开、Ctrl 加选、Shift 连选
  void tapItem(FileItemModel obj) {
    if (!isDesktopOS) {
      selectionMode ? toggleSelect(obj) : openItem(obj);
      return;
    }
    pageFocus.requestFocus();
    final pending = _selectTimer?.isActive ?? false;
    _selectTimer?.cancel();
    final keys = HardwareKeyboard.instance;
    final ctrl = keys.isControlPressed || keys.isMetaPressed;
    final now = DateTime.now();
    final isDouble = _lastTapPath == obj.path &&
        now.difference(_lastTapAt) < _doubleClickWindow;
    _lastTapPath = obj.path;
    _lastTapAt = now;
    final items = visibleItems;
    final from = _anchor == null
        ? -1
        : items.indexWhere((e) => e.path == _anchor!.path);
    if (keys.isShiftPressed && from >= 0) {
      final to = items.indexOf(obj);
      _select(items.sublist(from < to ? from : to, (from < to ? to : from) + 1));
      return;
    }
    // Ctrl 加选时，上一个尚未生效的单击先生效
    if (ctrl && pending) _select([_anchor!]);
    _anchor = obj;
    _cursor = obj;
    if (ctrl) {
      _select(selected.contains(obj)
          ? selected.where((e) => e != obj)
          : [...selected, obj]);
    } else if (isDouble) {
      _lastTapPath = null;
      exitSelection();
      openItem(obj);
    } else {
      // 延后选中，双击打开时不会先闪一下选中状态
      _selectTimer = Timer(kDoubleTapTimeout, () {
        if (visibleItems.contains(obj)) _select([obj]);
      });
    }
  }

  /// 弹出 [obj] 的操作菜单；若它已在选中项内，则作用于全部选中项
  /// Enter 与方向键：仅当焦点在列表本身时处理，
  /// 否则让聚焦中的面包屑 / 按钮自己响应
  KeyEventResult _onListKey(FocusNode node, KeyEvent event) {
    if (!node.hasPrimaryFocus || event is KeyUpEvent) {
      return KeyEventResult.ignored;
    }
    final keys = HardwareKeyboard.instance;
    if (keys.isControlPressed || keys.isMetaPressed || keys.isAltPressed) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.enter && selected.length == 1) {
      final obj = selected.first;
      exitSelection();
      openItem(obj);
    } else if (key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.arrowRight) {
      _moveSelection(key, extend: keys.isShiftPressed);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  /// 按屏幕上已构建的项目移动选中：上下取相邻行中水平最近的一项
  /// （列表、网格、按月分组的画廊通用），左右按顺序移动
  void _moveSelection(LogicalKeyboardKey key, {required bool extend}) {
    final items = visibleItems;
    if (items.isEmpty) return;
    final built = <String, (Element, Rect)>{};
    void visit(Element el) {
      final w = el.widget;
      if (w is MetaData && w.metaData is FileItemModel) {
        final box = el.findRenderObject() as RenderBox;
        built[(w.metaData as FileItemModel).path] =
            (el, box.localToGlobal(Offset.zero) & box.size);
        return;
      }
      el.visitChildren(visit);
    }

    _areaKey.currentContext?.visitChildElements(visit);

    int indexOf(FileItemModel? item) =>
        item == null ? -1 : items.indexWhere((e) => e.path == item.path);
    var from = -1;
    if (selected.isNotEmpty) {
      from = indexOf(selected.contains(_cursor) ? _cursor : selected.last);
    }
    final forward = key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.arrowRight;
    var to = 0;
    if (from >= 0) {
      if (key == LogicalKeyboardKey.arrowLeft ||
          key == LogicalKeyboardKey.arrowRight) {
        to = (from + (forward ? 1 : -1)).clamp(0, items.length - 1);
      } else {
        final here = built[items[from].path]?.$2;
        if (here == null) return;
        double gap(Rect r) => (r.top - here.top).abs();
        double side(Rect r) => (r.center.dx - here.center.dx).abs();
        Rect? best;
        to = from;
        for (var i = 0; i < items.length; i++) {
          final r = built[items[i].path]?.$2;
          if (r == null || (forward ? r.top <= here.top : r.top >= here.top)) {
            continue;
          }
          if (best == null ||
              gap(r) < gap(best) ||
              (gap(r) == gap(best) && side(r) < side(best))) {
            best = r;
            to = i;
          }
        }
      }
    }

    final next = items[to];
    final anchor = indexOf(_anchor);
    _cursor = next;
    if (extend && from >= 0 && anchor >= 0) {
      _select(items.sublist(min(anchor, to), max(anchor, to) + 1));
    } else {
      _anchor = next;
      _select([next]);
    }
    final target = built[next.path]?.$1;
    if (target != null) {
      Scrollable.ensureVisible(target,
          alignmentPolicy: forward
              ? ScrollPositionAlignmentPolicy.keepVisibleAtEnd
              : ScrollPositionAlignmentPolicy.keepVisibleAtStart);
    }
  }

  void showItemMenu(FileItemModel obj, Offset position) {
    _selectTimer?.cancel();
    if (!selected.contains(obj)) _select([obj]);
    showActionMenu(context, position, fileActions());
  }

  /// 文件项的统一手势（列表 / 表格 / 网格 / 画廊共用）
  Widget itemGestures(FileItemModel obj, Widget child) => MetaData(
        metaData: obj, // 供框选识别
        child: _dragToMove(
            obj,
            GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => tapItem(obj),
          onSecondaryTapUp: (d) => showItemMenu(obj, d.globalPosition),
          onLongPressStart: isDesktopOS
              ? null
              : (_) {
                  if (!selectionMode) setSelectionMode(true);
                  toggleSelect(obj);
                },
          child: child,
        )),
      );

  /// 桌面端：拖动已选中的项目到文件夹即移动（未选中的项目上拖动仍是框选）
  Widget _dragToMove(FileItemModel obj, Widget child) {
    if (!isDesktopOS) return child;
    final source = _MoveDraggable(
      data: obj,
      maxSimultaneousDrags: selected.contains(obj) ? 1 : 0,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: Material(
        elevation: 4,
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Text(l10n.selectedCount(selected.length),
              style: TextStyle(fontSize: 13, color: AppColors.ink)),
        ),
      ),
      child: child,
    );
    if (!obj.isDir || obj.isShortcut) return source;
    return DragTarget<FileItemModel>(
      onWillAcceptWithDetails: (_) => !selected.contains(obj),
      onAcceptWithDetails: (_) => _moveInto(selected.toList(), obj.path),
      builder: (context, incoming, _) => DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: incoming.isEmpty
              ? null
              : Border.all(color: AppColors.primary, width: 2),
        ),
        child: source,
      ),
    );
  }

  Widget buildTableRow(FileItemModel obj) => itemGestures(
        obj,
        Material(
          type: MaterialType.transparency,
          child: InkWell(
            // 手势由外层处理，这里只提供悬停高亮
            onTap: isDesktopOS ? () => tapItem(obj) : null,
            canRequestFocus: false,
            borderRadius: BorderRadius.circular(8),
            child: FileTableRow(
              file: obj,
              selected: selected.contains(obj),
              onMenu: (p) => showItemMenu(obj, p),
            ),
          ),
        ),
      );

  /// 对当前选中项可用的操作（工具栏与右键菜单共用）
  /// 除打开 / 下载 / 分享 / 删除外的操作（右键菜单、工具栏与「更多」共用）
  List<MenuAction> _extraActions(List<FileItemModel> items) {
    MenuAction action(IconData icon, String label, VoidCallback onTap) =>
        (icon: icon, label: label, onTap: onTap, danger: false);
    final single = items.length == 1;
    return [
      if (single)
        action(Icons.drive_file_rename_outline, l10n.rename,
            () => batchRename(items)),
      action(Icons.drive_file_move_outline, l10n.moveOrCopy,
          () => batchMove(items)),
      if (!kIsWeb && items.any((e) => !e.isDir))
        offlineAction(items, exitSelection),
      if (single && items.first.isDir) pinAction(items.first),
      action(Icons.archive_outlined, l10n.compressToZip, _batchCompress),
      if (items.any((e) => _isArchiveFile(e.name)))
        action(Icons.unarchive_outlined, l10n.extract, _batchExtract),
      if (single)
        action(Icons.info_outline, l10n.details,
            () => showFileDetailSheet(
                context, items.first.path, items.first.name)),
    ];
  }

  List<MenuAction> fileActions() {
    final items = selected.toList();
    MenuAction action(IconData icon, String label, VoidCallback onTap,
            {bool danger = false}) =>
        (icon: icon, label: label, onTap: onTap, danger: danger);
    return [
      if (items.length == 1 && canOpen(items.first))
        action(Icons.open_in_new, l10n.open, () {
          exitSelection();
          openItem(items.first);
        }),
      action(Icons.download, l10n.download, () => batchDownload(items)),
      action(Icons.share, l10n.share, () => batchShare(items)),
      ..._extraActions(items),
      action(Icons.delete_outline, l10n.delete, () => batchDelete(items),
          danger: true),
    ];
  }

  /// 文件夹菜单里的「添加到收藏 / 取消收藏」
  MenuAction pinAction(FileItemModel dir) {
    final pin = Pins.of(dir);
    return (
      icon: pin == null ? Icons.star_outline : Icons.star,
      label: pin == null ? l10n.pinFolder : l10n.unpinFolder,
      danger: false,
      onTap: () async {
        exitSelection();
        String message;
        try {
          await (pin == null ? Pins.add(dir) : Pins.remove(pin));
          message = pin == null ? l10n.folderPinned : l10n.folderUnpinned;
        } catch (e) {
          message = errorText(e, l10n.requestFailed);
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(appSnack(message));
      },
    );
  }

  /// 宽屏工具栏：高度固定，选中前后列表不会跳动
  Widget buildToolbar({required Widget idle}) {
    return SizedBox(
      height: 44,
      child: !selectionMode
          ? idle
          : Row(
              children: [
                IconButton(
                  tooltip: l10n.cancel,
                  icon: Icon(Icons.close, size: 20, color: AppColors.ink2),
                  onPressed: exitSelection,
                ),
                Text(l10n.selectedCount(selected.length),
                    style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink)),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          if (selected.isNotEmpty)
                            for (final a in fileActions())
                              IconButton(
                                tooltip: a.label,
                                icon: Icon(a.icon,
                                    size: 20,
                                    color: a.danger
                                        ? AppColors.danger
                                        : AppColors.ink2),
                                onPressed: a.onTap,
                              ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  /// 当前浏览的文件夹（搜索限定范围用）；不按目录浏览的页面为 null
  String? get currentFolderUri => null;

  /// 页面专属快捷键
  Map<ShortcutActivator, VoidCallback> get pageShortcuts => const {};

  /// 快捷键 + 详情面板（文件页主体的统一外壳）
  Widget buildFileArea({required Widget child, bool active = true}) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.delete): () {
          if (selected.isNotEmpty) batchDelete(selected.toList());
        },
        const SingleActivator(LogicalKeyboardKey.f2): () {
          if (selected.isNotEmpty) batchRename(selected.toList());
        },
        const SingleActivator(LogicalKeyboardKey.escape): exitSelection,
        const SingleActivator(LogicalKeyboardKey.backspace): goUp,
        const SingleActivator(LogicalKeyboardKey.f5): afterAction,
        const SingleActivator(LogicalKeyboardKey.keyA, control: true): () =>
            _select(visibleItems),
        const SingleActivator(LogicalKeyboardKey.keyA, meta: true): () =>
            _select(visibleItems),
        const SingleActivator(LogicalKeyboardKey.keyF, control: true):
            openSearch,
        const SingleActivator(LogicalKeyboardKey.keyF, meta: true): openSearch,
        const SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true): goUp,
        ...pageShortcuts,
      },
      child: Focus(
        focusNode: pageFocus,
        autofocus: active,
        onKeyEvent: _onListKey,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              key: const ValueKey('files'),
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                // 点击空白处取消选中
                onTap: isDesktopOS
                    ? () {
                        pageFocus.requestFocus();
                        _selectTimer?.cancel();
                        if (selectionMode) exitSelection();
                      }
                    : null,
                child: _DragSelect(
                  key: _areaKey,
                  selected: selected,
                  onSelect: (items) {
                    pageFocus.requestFocus();
                    _select(items);
                  },
                  child: child,
                ),
              ),
            ),
            if (hasDetailsPanel(context))
              ValueListenableBuilder(
                valueListenable: detailsPanelOpen,
                builder: (context, open, _) => open
                    ? Container(
                        width: 290,
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          border:
                              Border(left: BorderSide(color: AppColors.line)),
                        ),
                        child: selected.length == 1
                            ? FileDetails(
                                key: ValueKey(selected.first.path),
                                uri: selected.first.path,
                                name: selected.first.name,
                                file: selected.first)
                            : Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Text(
                                      selected.isEmpty
                                          ? l10n.detailsHint
                                          : l10n.selectedCount(selected.length),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                          fontSize: 13,
                                          color: AppColors.ink3)),
                                ),
                              ),
                      )
                    : const SizedBox.shrink(),
              ),
          ],
        ),
      ),
    );
  }

  /// 详情面板开关（空间不足时不显示）
  Widget buildDetailsToggle() => ValueListenableBuilder(
        valueListenable: detailsPanelOpen,
        builder: (context, open, _) => IconButton(
          tooltip: l10n.details,
          icon: Icon(open ? Icons.info : Icons.info_outline,
              size: 21, color: open ? AppColors.primary : AppColors.ink2),
          onPressed: () {
            detailsPanelOpen.value = !open;
            SpUtils.setBool('detailsPanel', !open);
          },
        ),
      );

  void setSelectionMode(bool value) {
    _selectTimer?.cancel();
    setState(() {
      selectionMode = value;
      if (!value) selected.clear();
    });
    onSelectionChanged?.call(value);
  }

  void exitSelection() => setSelectionMode(false);

  void toggleSelect(FileItemModel obj) {
    setState(() {
      if (!selected.add(obj)) {
        selected.remove(obj);
      }
    });
  }

  /// 全选 / 取消全选
  void selectAll(List<FileItemModel> items) {
    setState(() {
      if (selected.length == items.length) {
        selected.clear();
      } else {
        selected.clear();
        selected.addAll(items);
      }
    });
  }

  /// 多选底部操作条（通栏铺满，四个按钮均分整行）
  Widget buildActionBar() {
    return Container(
      color: AppColors.surface,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            children: [
              Expanded(
                child: ActionItem(
                  icon: Icons.download,
                  label: l10n.download,
                  onTap: selected.isEmpty
                      ? null
                      : () => batchDownload(selected.toList()),
                ),
              ),
              Expanded(
                child: ActionItem(
                  icon: Icons.share,
                  label: l10n.share,
                  onTap: selected.isEmpty
                      ? null
                      : () => batchShare(selected.toList()),
                ),
              ),
              Expanded(
                child: ActionItem(
                  icon: Icons.delete,
                  label: l10n.delete,
                  danger: true,
                  onTap: selected.isEmpty
                      ? null
                      : () => batchDelete(selected.toList()),
                ),
              ),
              Expanded(
                child: ActionItem(
                  icon: Icons.more_horiz,
                  label: l10n.more,
                  onTap: selected.isEmpty ? null : showMoreActions,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 低频操作弹窗：重命名 / 移动复制（使用方可覆盖以扩展更多操作）
  void showMoreActions() {
    final actions = _extraActions(selected.toList());
    final colors = [
      (AppColors.primary, AppColors.primarySoft),
      (FileType.IMAGE.fg, FileType.IMAGE.bg),
      (FileType.AUDIO.fg, FileType.AUDIO.bg),
      (FileType.DOC.fg, FileType.DOC.bg),
    ];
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
              for (final (i, a) in actions.indexed)
                QuickAction(
                  icon: a.icon,
                  color: colors[i % colors.length].$1,
                  bg: colors[i % colors.length].$2,
                  label: a.label,
                  onTap: () {
                    Navigator.pop(ctx);
                    a.onTap();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// 批量压缩为 ZIP
  Future<void> _batchCompress() async {
    final items = selected.toList();
    exitSelection();
    await onCompress(items);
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
      startUri: dir.isEmpty ? FileApi.myRootUri : dir,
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
    afterAction();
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

  /// 压缩为 ZIP（单个或批量，可选输出目录）
  Future<void> onCompress(List<FileItemModel> items) async {
    if (rejectShortcuts(items)) return;
    final dir = await SpUtils.getString(menuKey);
    if (!mounted) return;
    final pick = await FolderPicker.pick(
      context,
      startUri: dir.isEmpty ? FileApi.myRootUri : dir,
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
    afterAction();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(appSnack(l10n.compressStarted));
  }

  /// 批量下载（文件直下；文件夹走 onFolderDownload，未提供时提示不支持）
  Future<void> batchDownload(List<FileItemModel> items) async {
    final files = items.where((e) => !e.isDir).toList();
    // 快捷方式文件夹打包会得到空包，需进入后下载
    if (rejectShortcuts(items.where((e) => e.isDir).toList())) {
      items = files;
    }
    final dirs = items.where((e) => e.isDir).toList();
    // 单个文件取直链失败不中断：记录失败数，继续处理其余文件，最后统一提示，
    // 避免断网/DNS 失败时抛未处理异常（Unhandled Exception）
    var failed = 0;
    // 记录首个失败原因：仅报「N 个失败」时用户无法判断是权限、网络还是
    // 服务端拒绝，附上具体原因才能自助排查
    String? firstError;
    for (final obj in files) {
      try {
        final url = await FileApi.getDownloadUrl(obj.contentPath);
        DownloadManager.instance.startDownload(obj.name, url,
          sourceUri: obj.contentPath, entity: obj.primaryEntity);
      } catch (e) {
        failed++;
        firstError ??= errorText(e, l10n.unknownError);
      }
    }
    for (final obj in dirs) {
      final downloader = onFolderDownload;
      if (downloader == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(appSnack(l10n.folderDownloadUnsupported));
        return;
      }
      try {
        await downloader(obj);
      } catch (e) {
        failed++;
        firstError ??= errorText(e, l10n.unknownError);
      }
    }
    exitSelection();
    // 只选了文件夹时，打包下载已各自提示过
    if (!mounted || files.isEmpty) return;
    ScaffoldMessenger.of(context).showSnackBar(transferSnack(
        context,
        failed > 0
            ? l10n.downloadsAddedPartial(files.length - failed, failed,
                firstError ?? l10n.unknownError)
            : l10n.downloadsAdded(files.length)));
  }

  /// 批量删除（进回收站）
  Future<void> batchDelete(List<FileItemModel> items) async {
    final confirmed = await showConfirmDialog(
        l10n.deleteSelected, l10n.trashItemsConfirm(items.length));
    if (confirmed != true) return;
    final uris = items.map((e) => e.path).toList();
    try {
      await FileApi.deleteFiles(uris);
    } on LockConflictException catch (e) {
      // 文件被占用：像网页版一样提供「强制解锁」入口，解锁后重试删除
      if (!mounted) return;
      final unlock = await showConfirmDialog(
          l10n.fileInUse,
          l10n.fileInUseMessage);
      if (unlock != true) return;
      try {
        await FileApi.unlockFiles(e.tokens);
        await FileApi.deleteFiles(uris);
      } catch (err) {
        if (!mounted) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(appSnack(l10n.deleteFailed(errorText(err, l10n.unknownError))));
        return;
      }
      _finishDelete(uris.length);
      return;
    } catch (e) {
      // 网络错误 / 服务端业务失败：明确提示，避免「静默成功」（提示已删除但实际未删）
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(appSnack(l10n.deleteFailed(errorText(e, l10n.unknownError))));
      return;
    }
    _finishDelete(uris.length);
  }

  void _finishDelete(int count) {
    if (!mounted) return;
    exitSelection();
    afterAction();
    ScaffoldMessenger.of(context).showSnackBar(trashedSnack(context, count));
  }

  /// 批量分享（配置项与单个分享一致）
  /// 快捷方式本身没有内容：分享 / 压缩无意义，给出提示
  bool rejectShortcuts(List<FileItemModel> items) {
    if (!items.any((e) => e.isShortcut)) return false;
    ScaffoldMessenger.of(context)
        .showSnackBar(appSnack(l10n.shortcutUnsupported));
    return true;
  }

  Future<void> batchShare(List<FileItemModel> items) async {
    if (rejectShortcuts(items)) return;
    final share = await showShareDialog(context,
        items.length == 1 ? items.first.name : l10n.fileCount(items.length));
    if (share == null) return;
    final siteUrl = await SpUtils.getString('CurrentBaseUrl');
    final links = <String>[];
    var failed = 0;
    String? firstError;
    for (final obj in items) {
      try {
        final path = await ShareApi.createShare(
          obj.path,
          isPrivate: share.password.isNotEmpty,
          expireSeconds: share.expireSeconds,
          password: share.password.isEmpty ? null : share.password,
          remainDownloads: share.remainDownloads,
        );
        links.add(ShareApi.buildFullUrl(siteUrl, path));
      } catch (e) {
        failed++;
        firstError ??= errorText(e, l10n.unknownError);
      }
    }
    exitSelection();
    if (links.isNotEmpty) {
      await Clipboard.setData(ClipboardData(text: links.join('\n')));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(appSnack(failed > 0
          ? l10n.sharesCreatedPartial(links.length, failed, firstError ?? l10n.unknownError)
          : l10n.sharesCreated(links.length)));
    } else {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(appSnack(l10n.createShareFailed(firstError ?? l10n.unknownError)));
    }
  }

  /// 批量移动 / 复制
  Future<void> batchMove(List<FileItemModel> items) async {
    final dir = await SpUtils.getString(menuKey);
    if (!mounted) return;
    final result = await FolderPicker.pick(
      context,
      startUri: dir.isEmpty ? FileApi.myRootUri : dir,
    );
    if (result == null) return;
    await _moveInto(items, result.uri, copy: result.copy);
  }

  Future<void> _moveInto(List<FileItemModel> items, String dst,
      {bool copy = false}) async {
    final error = validateMove(items, dst, copy: copy);
    if (error != null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(appSnack(error));
      return;
    }
    try {
      await FileApi.moveOrCopyFiles(
          items.map((e) => e.path).toList(), dst,
          copy: copy);
    } catch (e) {
      // 网络 / 业务失败：明确提示，避免「已移动/复制」但实际未执行
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(appSnack(copy ? l10n.copyFailed(errorText(e, l10n.unknownError)) : l10n.moveFailed(errorText(e, l10n.unknownError))));
      return;
    }
    exitSelection();
    afterAction();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(appSnack(copy ? l10n.itemsCopied(items.length) : l10n.itemsMoved(items.length)));
  }

  /// 重命名（仅支持单选）
  Future<void> batchRename(List<FileItemModel> items) async {
    if (items.length != 1) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(appSnack(l10n.renameSingleOnly));
      return;
    }
    final obj = items.first;
    final name = await showInputDialog(l10n.rename, l10n.newName, initial: obj.name);
    if (name == null || name.isEmpty || name == obj.name) return;
    try {
      await FileApi.renameFile(obj.path, name);
    } catch (e) {
      // 网络 / 业务失败：明确提示，避免「已重命名」但实际未执行
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(appSnack(l10n.renameFailed(errorText(e, l10n.unknownError))));
      return;
    }
    exitSelection();
    afterAction();
  }

  /// 校验移动 / 复制目标是否合法，返回错误文案（null 表示合法）
  String? validateMove(List<FileItemModel> items, String dst,
      {required bool copy}) {
    for (final item in items) {
      if (dst == item.path || dst.startsWith('${item.path}/')) {
        return l10n.moveIntoSelfError;
      }
      if (!copy && dst == uriParent(item.path)) {
        return l10n.sameFolderError;
      }
    }
    return null;
  }

  /// 取 URI 的父目录（去末尾最后一段）
  String uriParent(String uri) {
    final idx = uri.lastIndexOf('/');
    return idx <= 0 ? uri : uri.substring(0, idx);
  }

  /// 输入弹窗，返回输入内容（取消返回 null）
  Future<String?> showInputDialog(String title, String hint,
      {String? initial}) {
    return showAppInput(
      context: context,
      title: title,
      label: hint,
      initial: initial,
    );
  }

  /// 确认弹窗
  Future<bool?> showConfirmDialog(String title, String content) {
    return showAppConfirm(
      context: context,
      title: title,
      content: content,
    );
  }
}

/// 底部操作按钮（下载 / 分享 / 删除 / 更多）
class ActionItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool danger;
  final VoidCallback? onTap;

  const ActionItem({
    super.key,
    required this.icon,
    required this.label,
    this.danger = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = danger
        ? AppColors.danger
        : (onTap == null ? AppColors.ink3 : AppColors.ink2);
    return InkWell(
      onTap: onTap,
      child: SizedBox.expand(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 21, color: color),
            const SizedBox(height: 4),
            Text(label,
                style: TextStyle(
                    fontSize: 11.5,
                    color: danger ? AppColors.danger : AppColors.ink2)),
          ],
        ),
      ),
    );
  }
}

/// 鼠标按住左键拖动框选（按住 Ctrl 时追加到已选项）。
/// 不移动则仍是普通单击。
/// 拖到列表上下边缘时自动滚动。
class _DragSelect extends StatefulWidget {
  final Set<FileItemModel> selected;
  final ValueChanged<Iterable<FileItemModel>> onSelect;
  final Widget child;

  const _DragSelect({
    super.key,
    required this.selected,
    required this.onSelect,
    required this.child,
  });

  @override
  State<_DragSelect> createState() => _DragSelectState();
}

class _DragSelectState extends State<_DragSelect> {
  static const _edge = 40.0;

  Offset? _start;
  Offset _pointer = Offset.zero;
  Rect? _rect;
  Set<FileItemModel> _base = {};
  /// 框内的项目；滚出缓存区（未构建）的保持原状态
  final Set<FileItemModel> _hits = {};
  ScrollPosition? _scroll;
  double _startPixels = 0;
  Timer? _timer;

  void _down(PointerDownEvent e) {
    if (e.kind != PointerDeviceKind.mouse || e.buttons != kPrimaryButton) {
      return;
    }
    // 在滚动条上按下是拖动滚动条，不是框选
    final list = _findScroll()?.context.notificationContext;
    if (list != null && _bounds(list).right - e.position.dx < 12) return;
    if (isDesktopOS && _onSelected(e.position)) return;
    final keys = HardwareKeyboard.instance;
    _base = keys.isControlPressed || keys.isMetaPressed
        ? widget.selected.toSet()
        : {};
    _start = e.localPosition;
  }

  void _move(PointerMoveEvent e) {
    final start = _start;
    if (start == null) return;
    _pointer = e.localPosition;
    if (_timer == null) {
      // 与点击手势的容差一致：超过后单击手势已取消
      if ((_pointer - start).distance <= kTouchSlop) return;
      _hits.clear();
      _scroll = _findScroll();
      _startPixels = _scroll?.pixels ?? 0;
      _timer = Timer.periodic(const Duration(milliseconds: 16), (_) {
        _autoScroll();
        _update();
      });
    }
    _update();
  }

  /// 文件列表的纵向滚动位置（忽略收藏栏等横向滚动）
  ScrollPosition? _findScroll() {
    ScrollPosition? found;
    void visit(Element el) {
      if (found != null) return;
      if (el is StatefulElement && el.state is ScrollableState) {
        final position = (el.state as ScrollableState).position;
        if (position.axis == Axis.vertical) {
          found = position;
          return;
        }
      }
      el.visitChildren(visit);
    }

    context.visitChildElements(visit);
    return found;
  }

  Rect _bounds(BuildContext c) {
    final box = c.findRenderObject() as RenderBox;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  /// 列表视口（本组件坐标）
  Rect get _viewport {
    final own = _bounds(context);
    final scroll = _scroll?.context.notificationContext;
    return (scroll == null ? own : _bounds(scroll)).shift(-own.topLeft);
  }

  /// 指针靠近或超出上下边缘时滚动，越靠外越快
  void _autoScroll() {
    final scroll = _scroll;
    if (scroll == null) return;
    final view = _viewport;
    final over = _pointer.dy < view.top + _edge
        ? _pointer.dy - view.top - _edge
        : _pointer.dy > view.bottom - _edge
            ? _pointer.dy - view.bottom + _edge
            : 0.0;
    if (over == 0) return;
    final to = (scroll.pixels + (over / 3).clamp(-24.0, 24.0))
        .clamp(scroll.minScrollExtent, scroll.maxScrollExtent);
    if (to != scroll.pixels) scroll.jumpTo(to);
  }

  void _update() {
    final view = _viewport;
    Offset clamp(Offset p) => Offset(p.dx.clamp(view.left, view.right),
        p.dy.clamp(view.top, view.bottom));
    // 起点随内容一起滚动
    final scrolled = (_scroll?.pixels ?? 0) - _startPixels;
    final area =
        Rect.fromPoints(clamp(_start!).translate(0, -scrolled), clamp(_pointer));
    _collect(area.shift(_bounds(context).topLeft));
    final visible = area.intersect(view);
    if (visible != _rect) setState(() => _rect = visible);
    final next = {..._base, ..._hits};
    if (!setEquals(next, widget.selected)) widget.onSelect(next);
  }

  /// 按下处是否为已选中的项目
  bool _onSelected(Offset position) {
    var found = false;
    void visit(Element el) {
      if (found) return;
      final w = el.widget;
      if (w is MetaData && w.metaData is FileItemModel) {
        found = widget.selected.contains(w.metaData) &&
            _bounds(el).contains(position);
        return;
      }
      el.visitChildren(visit);
    }

    context.visitChildElements(visit);
    return found;
  }

  void _collect(Rect area) {
    void visit(Element el) {
      final w = el.widget;
      if (w is MetaData && w.metaData is FileItemModel) {
        final item = w.metaData as FileItemModel;
        _bounds(el).overlaps(area) ? _hits.add(item) : _hits.remove(item);
        return;
      }
      el.visitChildren(visit);
    }

    context.visitChildElements(visit);
  }

  void _end(PointerEvent e) {
    _timer?.cancel();
    _timer = null;
    _start = null;
    if (_rect != null) setState(() => _rect = null);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: _down,
      onPointerMove: _move,
      onPointerUp: _end,
      onPointerCancel: _end,
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          if (_rect != null)
            Positioned.fromRect(
              rect: _rect!,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    border: Border.all(color: AppColors.primary),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 与框选、单击一致的拖动容差：默认的鼠标容差只有 1px，手抖就会吞掉单击
class _MoveDraggable extends Draggable<FileItemModel> {
  const _MoveDraggable({
    required super.data,
    required super.child,
    required super.feedback,
    super.maxSimultaneousDrags,
    super.dragAnchorStrategy,
  });

  @override
  MultiDragGestureRecognizer createRecognizer(
          GestureMultiDragStartCallback onStart) =>
      _SlopDragRecognizer()..onStart = onStart;
}

class _SlopDragRecognizer extends MultiDragGestureRecognizer {
  _SlopDragRecognizer()
      : super(
            debugOwner: null,
            allowedButtonsFilter: (buttons) => buttons == kPrimaryButton);

  @override
  MultiDragPointerState createNewPointerState(PointerDownEvent event) =>
      _SlopDragState(event.position, event.kind, gestureSettings);

  @override
  String get debugDescription => 'move drag';
}

class _SlopDragState extends MultiDragPointerState {
  _SlopDragState(super.initialPosition, super.kind, super.gestureSettings);

  @override
  void checkForResolutionAfterMove() {
    if (pendingDelta!.distance > kTouchSlop) {
      resolve(GestureDisposition.accepted);
    }
  }

  @override
  void accepted(GestureMultiDragStartCallback starter) =>
      starter(initialPosition);
}
