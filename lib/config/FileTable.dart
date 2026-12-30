import 'package:flutter/material.dart';
import 'package:cloudpavilion/config/AppTheme.dart';
import 'package:cloudpavilion/config/AppWidgets.dart';
import 'package:cloudpavilion/config/Responsive.dart';
import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/model/FileItemModel.dart';

const double _sizeWidth = 92;
const double _dateWidth = 132;

/// 表格列布局（表头与行共用）：空间不足时依次隐藏「修改时间」「大小」
class _Columns extends StatelessWidget {
  final Widget name, size, date, trailing;

  const _Columns({
    required this.name,
    required this.size,
    required this.date,
    required this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) => Row(
        children: [
          Expanded(child: name),
          if (c.maxWidth >= 380) SizedBox(width: _sizeWidth, child: size),
          if (c.maxWidth >= 520) SizedBox(width: _dateWidth, child: date),
          SizedBox(width: 36, child: trailing),
        ],
      ),
    );
  }
}

/// 文件表格表头：点击列名排序，再次点击切换升降序
class FileTableHeader extends StatelessWidget {
  final String orderBy;
  final String direction;
  final void Function(String field, String direction) onSort;

  const FileTableHeader({
    super.key,
    required this.orderBy,
    required this.direction,
    required this.onSort,
  });

  Widget _cell(String field, String label) {
    final active = orderBy == field;
    return InkWell(
      onTap: () =>
          onSort(field, active && direction != 'desc' ? 'desc' : 'asc'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Flexible(
              child: Text(label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: active ? AppColors.primary : AppColors.ink3)),
            ),
            if (active)
              Icon(
                  direction == 'desc'
                      ? Icons.arrow_downward
                      : Icons.arrow_upward,
                  size: 13,
                  color: AppColors.primary),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.line))),
      child: _Columns(
        name: _cell('name', l10n.columnName),
        size: _cell('size', l10n.size),
        date: _cell('updated_at', l10n.modifiedTime),
        trailing: const SizedBox.shrink(),
      ),
    );
  }
}

/// 文件表格行（点击 / 右键等手势由使用方包裹）
class FileTableRow extends StatelessWidget {
  final FileItemModel file;
  final bool selected;

  /// 点击行尾「⋮」，参数为菜单弹出位置
  final ValueChanged<Offset> onMenu;

  const FileTableRow({
    super.key,
    required this.file,
    required this.selected,
    required this.onMenu,
  });

  String get _date {
    final d = DateTime.tryParse(file.updatedAt ?? '')?.toLocal();
    if (d == null) return '';
    String two(int v) => v.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final dim = TextStyle(fontSize: 12.5, color: AppColors.ink3);
    return Ink(
      height: isDesktopOS ? 42 : 52,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: selected ? AppColors.primarySoft : null,
        borderRadius: BorderRadius.circular(8),
      ),
      child: _Columns(
        name: Row(
          children: [
            FileTile(
                type: file.type, name: file.name, size: 28, borderRadius: 8),
            const SizedBox(width: 12),
            Expanded(
              child: Text(file.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, color: AppColors.ink)),
            ),
            const SizedBox(width: 8),
          ],
        ),
        size: Text(file.isDir || file.isShortcut ? '—' : formatBytes(file.size),
            style: dim),
        date: Text(_date, style: dim),
        trailing: Builder(
          builder: (ctx) => IconButton(
            padding: EdgeInsets.zero,
            tooltip: l10n.moreActions,
            icon: Icon(Icons.more_vert, size: 18, color: AppColors.ink3),
            onPressed: () => onMenu(menuAnchor(ctx)),
          ),
        ),
      ),
    );
  }
}
