import 'dart:convert';

import 'package:cloudpavilion/page/tools/notices.dart';
import 'package:flutter/material.dart';
import 'package:cloudpavilion/api/UserApi.dart';
import 'package:cloudpavilion/config/AppTheme.dart';
import 'package:cloudpavilion/config/AppWidgets.dart';
import 'package:cloudpavilion/config/Responsive.dart';
import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/page/index/account.dart';
import 'package:cloudpavilion/util/ErrorText.dart';
import 'package:cloudpavilion/util/Pins.dart';
import 'package:cloudpavilion/util/SpUtils.dart';
import 'package:cloudpavilion/util/UploadManager.dart';

typedef SideBarItem = ({IconData icon, String label, int page});

/// 收藏项的右键 / 长按菜单（侧边栏与手机收藏栏共用）
class PinMenu extends StatelessWidget {
  final Pin pin;
  final Widget child;
  const PinMenu({super.key, required this.pin, required this.child});

  void _show(BuildContext context, Offset position) =>
      showActionMenu(context, position, [
        (
          icon: Icons.star,
          label: l10n.unpinFolder,
          danger: false,
          onTap: () async {
            final messenger = ScaffoldMessenger.of(context);
            try {
              await Pins.remove(pin);
            } catch (e) {
              messenger.showSnackBar(
                  appSnack(errorText(e, l10n.requestFailed)));
            }
          }
        ),
      ]);

  @override
  Widget build(BuildContext context) => GestureDetector(
        onSecondaryTapUp: (d) => _show(context, d.globalPosition),
        onLongPressStart: (d) => _show(context, d.globalPosition),
        child: child,
      );
}

/// 宽屏侧边导航：平板仅图标，桌面带文字与容量；底部为账号入口
class SideBar extends StatefulWidget {
  final List<SideBarItem> items;
  final int selected;
  final int accountPage;
  final ValueChanged<int> onSelect;

  const SideBar({
    super.key,
    required this.items,
    required this.selected,
    required this.accountPage,
    required this.onSelect,
  });

  @override
  State<SideBar> createState() => _SideBarState();
}

class _SideBarState extends State<SideBar> {
  int _used = 0;
  int _total = 0;
  String _nickname = '';
  String _userName = '';
  String _avatar = '';

  @override
  void initState() {
    super.initState();
    _loadUser();
    _loadCapacity();
    UploadManager.instance.listChanged.addListener(_loadCapacity);
  }

  @override
  void dispose() {
    UploadManager.instance.listChanged.removeListener(_loadCapacity);
    super.dispose();
  }

  Future<void> _loadUser() async {
    final raw = await SpUtils.getString('userInfo');
    if (!mounted || raw.isEmpty) return;
    final info = jsonDecode(raw);
    setState(() {
      _nickname = info['data']?['nickname']?.toString() ?? '';
      _avatar = info['data']?['avatar']?.toString() ?? '';
      _userName = info['userName']?.toString() ?? '';
    });
  }

  Future<void> _loadCapacity() async {
    try {
      final data = await UserApi.getCapacity();
      if (!mounted) return;
      setState(() {
        _used = data['used'];
        _total = data['total'];
      });
    } catch (_) {
      // 容量仅作展示，获取失败时不显示
    }
  }

  @override
  Widget build(BuildContext context) {
    final expanded = isExpanded(context);
    return Container(
      width: expanded ? 220 : 72,
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(right: BorderSide(color: AppColors.line)),
      ),
      child: SafeArea(
        right: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(expanded ? 20 : 0, 18, 0, 14),
              child: Row(
                mainAxisAlignment: expanded
                    ? MainAxisAlignment.start
                    : MainAxisAlignment.center,
                children: [
                  Icon(Icons.cloud, color: AppColors.primary, size: 26),
                  if (expanded) ...[
                    const SizedBox(width: 10),
                    Text(l10n.appName,
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink)),
                  ],
                ],
              ),
            ),
            Expanded(
              child: ValueListenableBuilder(
                valueListenable: Pins.list,
                builder: (context, pins, _) => ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  children: [
                    for (final i in widget.items)
                      _item(i.icon, i.label, expanded,
                          active: i.page == widget.selected,
                          onTap: () => widget.onSelect(i.page)),
                    if (pins.isNotEmpty) ...[
                      if (expanded)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 16, 12, 4),
                          child: Text(l10n.pinnedFolders,
                              style: TextStyle(
                                  fontSize: 12, color: AppColors.ink3)),
                        )
                      else
                        const Divider(),
                      for (final pin in pins)
                        PinMenu(
                          pin: pin,
                          child: _item(Icons.star_outline, pin.name, expanded,
                              onTap: () {
                            widget.onSelect(0);
                            Pins.open.value = pin;
                          }),
                        ),
                    ],
                  ],
                ),
              ),
            ),
            if (expanded && _total > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: (_used / _total).clamp(0.0, 1.0),
                        minHeight: 5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                        l10n.storageUsage(
                            formatBytes(_used), formatBytes(_total)),
                        style:
                            TextStyle(fontSize: 12, color: AppColors.ink3)),
                  ],
                ),
              ),
            const Divider(height: 1),
            _account(expanded),
          ],
        ),
      ),
    );
  }

  Widget _account(bool expanded) {
    final active = widget.selected == widget.accountPage;
    final name = _nickname.isEmpty ? l10n.tabAccount : _nickname;
    final avatar = UserAvatar(nickname: _nickname, avatar: _avatar, size: 36);
    final tile = Padding(
      padding: const EdgeInsets.all(10),
      child: Material(
        color: active ? AppColors.primarySoft : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => widget.onSelect(widget.accountPage),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: expanded
                ? Row(
                    children: [
                      avatar,
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: active
                                        ? AppColors.primary
                                        : AppColors.ink)),
                            if (_userName.isNotEmpty)
                              Text(_userName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 12, color: AppColors.ink3)),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right,
                          size: 18, color: AppColors.ink3),
                    ],
                  )
                : Center(child: Semantics(label: name, child: avatar)),
          ),
        ),
      ),
    );
    return expanded ? tile : Tooltip(message: name, child: tile);
  }

  Widget _item(IconData icon, String label, bool expanded,
      {bool active = false, required VoidCallback onTap}) {
    final color = active ? AppColors.primary : AppColors.ink2;
    Widget badged(Widget child) =>
        icon == Icons.import_export ? TransferBadge(child: child) : child;
    final tile = Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: active ? AppColors.primarySoft : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: SizedBox(
            height: isDesktopOS ? 40 : 48,
            child: expanded
                ? Row(
                    children: [
                      const SizedBox(width: 12),
                      badged(Icon(icon, size: 20, color: color)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(label,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight:
                                    active ? FontWeight.w600 : FontWeight.w500,
                                color: active
                                    ? AppColors.primary
                                    : AppColors.ink)),
                      ),
                    ],
                  )
                : Center(
                    child: badged(Icon(icon,
                        size: 22, color: color, semanticLabel: label))),
          ),
        ),
      ),
    );
    return expanded ? tile : Tooltip(message: label, child: tile);
  }
}
