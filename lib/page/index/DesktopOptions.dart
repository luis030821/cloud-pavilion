import 'package:flutter/material.dart';
import 'package:cloudpavilion/config/AppTheme.dart';
import 'package:cloudpavilion/config/AppWidgets.dart';
import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/util/DesktopBackground.dart';
import 'package:cloudpavilion/util/ErrorText.dart';

/// 设置页「高级选项」的内容（仅 Linux）：开机启动 / 隐藏启动 / 后台运行
class DesktopOptions extends StatefulWidget {
  const DesktopOptions({super.key});

  @override
  State<DesktopOptions> createState() => _DesktopOptionsState();
}

class _DesktopOptionsState extends State<DesktopOptions> {
  bool _keepRunning = false;

  @override
  void initState() {
    super.initState();
    DesktopBackground.keepRunning().then((v) {
      if (mounted) setState(() => _keepRunning = v);
    });
  }

  void _setAutostart(bool value, {bool hidden = false}) {
    try {
      DesktopBackground.setAutostart(value, hidden: hidden);
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(appSnack(errorText(e, l10n.unknownError)));
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // 订阅主题：深浅色切换时重建
    Theme.of(context);
    final autostart = DesktopBackground.autostart;
    return Column(
      children: [
        _option(l10n.autostart, l10n.autostartHint, autostart, _setAutostart),
        _option(
            l10n.startHidden,
            l10n.startHiddenHint,
            DesktopBackground.startHidden,
            // 手动打开时总是显示窗口，故仅在开机启动时可选
            autostart ? (v) => _setAutostart(true, hidden: v) : null),
        _option(l10n.keepRunning, l10n.keepRunningHint, _keepRunning, (v) {
          DesktopBackground.setKeepRunning(v);
          setState(() => _keepRunning = v);
        }),
      ],
    );
  }

  Widget _option(String title, String hint, bool value,
          ValueChanged<bool>? onChanged) =>
      SwitchListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14),
        title: Text(title,
            style: TextStyle(
                fontSize: 14.5,
                color: onChanged == null ? AppColors.ink3 : AppColors.ink)),
        subtitle: Text(hint,
            style: TextStyle(fontSize: 12.5, color: AppColors.ink3)),
        value: value,
        onChanged: onChanged,
      );
}
