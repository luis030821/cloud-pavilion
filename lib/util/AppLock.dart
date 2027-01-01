import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloudpavilion/config/AppTheme.dart';
import 'package:cloudpavilion/l10n/l10n.dart';
import 'FingerprintService.dart';
import 'SpUtils.dart';

/// 应用锁：启动时、离开超过 [grace] 后返回时，须通过指纹或设备锁屏密码
class AppLock extends StatefulWidget {
  static const _key = 'appLock';
  static const grace = Duration(minutes: 2);

  static bool enabled = false;

  /// 须在 runApp 之前调用，避免启动时闪现内容
  static Future<void> load() async => enabled = await SpUtils.getBool(_key);

  /// 开启和关闭都须先验证身份；返回是否已更改
  static Future<bool> setEnabled(bool value) async {
    if (!await FingerprintService.verify(l10n.appLockPrompt,
        biometricOnly: false)) {
      return false;
    }
    enabled = value;
    unawaited(_hideFromRecents());
    return SpUtils.setBool(_key, value);
  }

  /// Android: con el bloqueo activo, la vista de apps recientes no muestra nada
  static Future<void> _hideFromRecents() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await const MethodChannel('cloudreve/downloads')
          .invokeMethod('setSecure', enabled);
    } catch (_) {} // sin implementación nativa
  }

  final Widget child;
  const AppLock({super.key, required this.child});

  @override
  State<AppLock> createState() => _AppLockState();
}

class _AppLockState extends State<AppLock> with WidgetsBindingObserver {
  bool _locked = AppLock.enabled;
  bool _asking = false;
  DateTime? _leftAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AppLock._hideFromRecents();
    if (_locked) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      _leftAt ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      AppLock._hideFromRecents(); // la Activity puede haberse recreado
      final left = _leftAt;
      _leftAt = null;
      if (_locked || !AppLock.enabled || left == null) return;
      final away = DateTime.now().difference(left);
      // 为负说明系统时间被调回，同样锁定
      if (!away.isNegative && away < AppLock.grace) return;
      setState(() => _locked = true);
      _unlock();
    }
  }

  Future<void> _unlock() async {
    if (_asking) return;
    _asking = true;
    try {
      // 设备已取消锁屏（取消时系统已验证过身份）：无从验证，放行以免永久锁死
      final ok = !await FingerprintService.isSupported() ||
          await FingerprintService.verify(l10n.appLockPrompt,
              biometricOnly: false);
      if (ok && mounted) setState(() => _locked = false);
    } catch (_) {
      // 验证出错：保持锁定，可点按钮重试
    } finally {
      _asking = false;
    }
  }

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.expand,
        children: [
          ExcludeFocus(
            excluding: _locked,
            child: ExcludeSemantics(excluding: _locked, child: widget.child),
          ),
          if (_locked)
            Material(
              color: AppColors.bg,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.lock_outline,
                        size: 56, color: AppColors.primary),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      onPressed: _unlock,
                      icon: const Icon(Icons.fingerprint),
                      label: Text(l10n.unlock),
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
}
