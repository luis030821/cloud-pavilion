import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:cloudpavilion/api/FileApi.dart';
import 'package:cloudpavilion/api/SecurityApi.dart';
import 'package:cloudpavilion/config/AppTheme.dart';
import 'package:cloudpavilion/config/AppWidgets.dart';
import 'package:cloudpavilion/util/AppLock.dart';
import 'package:cloudpavilion/util/AudioPlayerService.dart';
import 'package:cloudpavilion/util/AuthState.dart';
import 'package:cloudpavilion/util/ErrorText.dart';
import 'package:cloudpavilion/util/FingerprintService.dart';
import 'package:cloudpavilion/util/SpUtils.dart';
import 'package:cloudpavilion/util/TokenAutoRefresh.dart';
import 'package:cloudpavilion/util/TokenManager.dart';
import 'package:cloudpavilion/l10n/l10n.dart';

/// 隐私和安全页
/// - 密码管理：重设密码
/// - 指纹保护：账户切换时是否需指纹验证
/// - 应用锁：打开应用时是否需验证身份
class SecurityPage extends StatefulWidget {
  const SecurityPage({super.key});

  @override
  State<SecurityPage> createState() => _SecurityPageState();
}

class _SecurityPageState extends State<SecurityPage> {
  // 密码管理
  final _currentPwd = TextEditingController();
  final _newPwd = TextEditingController();
  final _confirmPwd = TextEditingController();
  bool _changingPwd = false;

  // 指纹保护开关
  static const String _guardKey = 'fingerprintGuard';
  bool _fpGuard = true;

  /// 设备支持应用锁（Linux 与网页端没有系统验证）
  bool _canLock = false;

  @override
  void initState() {
    super.initState();
    _loadGuard();
    FingerprintService.isSupported().then((v) {
      if (mounted) setState(() => _canLock = v);
    }, onError: (_) {});
  }

  Future<void> _toggleLock(bool value) async {
    try {
      await AppLock.setEnabled(value);
    } catch (e) {
      _toast(errorText(e, l10n.unknownError));
    }
    if (mounted) setState(() {});
  }

  Future<void> _loadGuard() async {
    final value = await SpUtils.getBool(_guardKey, true);
    if (!mounted) return;
    setState(() => _fpGuard = value);
  }

  void _toggleGuard(bool value) {
    setState(() => _fpGuard = value);
    SpUtils.setBool(_guardKey, value);
  }

  @override
  void dispose() {
    _currentPwd.dispose();
    _newPwd.dispose();
    _confirmPwd.dispose();
    super.dispose();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(appSnack(msg));
  }

  /// 重设密码
  Future<void> _changePassword() async {
    if (_newPwd.text.length < 6) {
      _toast(l10n.passwordTooShort);
      return;
    }
    if (_newPwd.text != _confirmPwd.text) {
      _toast(l10n.passwordMismatch);
      return;
    }
    setState(() => _changingPwd = true);
    try {
      await SecurityApi.changePassword(_currentPwd.text, _newPwd.text);
      // 修改成功：旧 token 已失效，清除本机凭据与缓存，跳回登录页重新登录
      AudioPlayerService.instance.stop();
      TokenAutoRefresh.instance.stop();
      TokenManager.clear();
      SpUtils.setBool('isLogin', false);
      AuthState.isLoggedIn.value = false;
      FileApi.clearAllCache();
      final siteUrl = await SpUtils.getString('CurrentBaseUrl');
      final userName = await SpUtils.getString('currentUserName');
      // token 已随改密失效：同步删除安全存储中的该账号快照
      await TokenManager.deleteSnapshot(siteUrl, userName);
      // 移除多账号快照中的该账号：token 已随改密失效，
      // 不应再出现在账户管理页且可被旧 token 登录
      final accounts = await SpUtils.getStringList('accounts');
      if (accounts.isNotEmpty) {
        final kept = accounts.where((raw) {
          try {
            final jsonData = json.decode(raw) as Map<String, dynamic>;
            return !(jsonData['siteUrl'] == siteUrl &&
                jsonData['userName'] == userName);
          } catch (_) {
            return true;
          }
        }).toList();
        await SpUtils.setStringList('accounts', kept);
      }
      if (!mounted) return;
      _currentPwd.clear();
      _newPwd.clear();
      _confirmPwd.clear();
      _toast(l10n.passwordChanged);
      Navigator.of(context, rootNavigator: true)
        .pushNamedAndRemoveUntil('/home', (route) => false);
    } catch (e) {
      final msg = e.toString().replaceAll('Exception: ', '');
      _toast(l10n.passwordChangeFailed(msg));
    } finally {
      if (mounted) setState(() => _changingPwd = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // 订阅主题：深浅色切换时重建页面
    Theme.of(context);
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: pagePad),
            child: PageHeader(
              title: l10n.privacySecurity,
              secondary: true,
              leading: IconTile(
                icon: Icons.arrow_back_ios_new,
                filled: false,
                compact: true,
                onTap: () => Navigator.pop(context),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(pagePad, 4, pagePad, 32),
              children: [
                _buildPasswordSection(),
                const SizedBox(height: 24),
                _buildGuardSection(),
                if (_canLock) ...[
                  const SizedBox(height: 16),
                  GroupCard(children: [
                    _switchRow(Icons.lock_outline, l10n.appLock,
                        AppLock.enabled, _toggleLock),
                  ]),
                  const SizedBox(height: 8),
                  Text(l10n.appLockDescription,
                      style:
                          TextStyle(fontSize: 11.5, color: AppColors.ink3)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 密码管理
  Widget _buildPasswordSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.passwordSection,
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.ink2)),
        const SizedBox(height: 8),
        GroupCard(
          children: [
            _PasswordField(
              controller: _currentPwd,
              hint: l10n.currentPassword,
              icon: Icons.lock_outline,
            ),
            _PasswordField(
              controller: _newPwd,
              hint: l10n.newPasswordHint,
              icon: Icons.password_rounded,
            ),
            _PasswordField(
              controller: _confirmPwd,
              hint: l10n.confirmNewPassword,
              icon: Icons.verified_user_outlined,
            ),
            // 按钮区与输入区用分隔线隔开，留白更舒适
            Container(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: AppColors.line)),
              ),
              padding: const EdgeInsets.all(14),
              child: SizedBox(
                width: double.infinity,
                child: PillButton(
                  label: _changingPwd ? l10n.saving : l10n.saveNewPassword,
                  onPressed: _changingPwd ? null : _changePassword,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _switchRow(IconData icon, String label, bool value,
          ValueChanged<bool> onChanged) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon,
                  size: 18, color: AppColors.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(label,
                  style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.ink)),
            ),
            Switch(
              value: value,
              onChanged: onChanged,
              // 选中态品牌蓝底白点，未选中浅灰底白点，与整体配色统一
              activeThumbColor: Colors.white,
              activeTrackColor: AppColors.primary,
              inactiveThumbColor: Colors.white,
              inactiveTrackColor: AppColors.line,
            ),
          ],
        ),
      );

  /// 指纹保护（账户切换需指纹验证）
  Widget _buildGuardSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.fingerprintProtection,
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.ink2)),
        const SizedBox(height: 8),
        GroupCard(
          children: [
            _switchRow(Icons.fingerprint, l10n.fingerprintForSwitch, _fpGuard,
                _toggleGuard),
          ],
        ),
        const SizedBox(height: 8),
        Text(l10n.fingerprintDescription,
            style: TextStyle(fontSize: 11.5, color: AppColors.ink3)),
      ],
    );
  }
}

/// 密码输入行
class _PasswordField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final IconData icon;

  const _PasswordField({
    required this.controller,
    required this.hint,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.ink3),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: controller,
              obscureText: true,
              style: TextStyle(fontSize: 14, color: AppColors.ink),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: TextStyle(fontSize: 14, color: AppColors.ink3),
                border: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
