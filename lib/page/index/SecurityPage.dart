import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cloudpavilion/api/AuthApi.dart';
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
  // 指纹保护开关
  static const String _guardKey = 'fingerprintGuard';
  bool _fpGuard = true;

  /// 设备支持应用锁（Linux 与网页端没有系统验证）
  bool _canLock = false;

  /// Ajustes de la cuenta en el servidor; null hasta que responde
  Map<String, dynamic>? _settings;
  bool _passkeysEnabled = false;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _loadGuard();
    _loadSettings();
    // al volver del navegador puede haber una passkey nueva
    _lifecycle = AppLifecycleListener(onResume: _loadSettings);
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

  Future<void> _loadSettings() async {
    try {
      final settings = await SecurityApi.settings();
      final siteUrl = await SpUtils.getString('CurrentBaseUrl');
      final config = await AuthApi.getConfig(siteUrl, 'login');
      if (!mounted) return;
      setState(() {
        _settings = settings;
        _passkeysEnabled = config['authn'] == true;
      });
    } catch (e) {
      _showError(e);
    }
  }

  void _showError(Object e) {
    final msg = errorText(e, l10n.unknownError);
    // la sesión iniciada con el navegador no puede tocar la seguridad
    _toast(msg.contains('Insufficient scope') ? l10n.needsPasswordLogin : msg);
  }

  Future<void> _toggle2FA(bool enabled) async {
    try {
      final String? code;
      if (enabled) {
        code = await showAppInput(
            context: context,
            title: l10n.disable2FA,
            label: l10n.twoFACode,
            keyboardType: TextInputType.number);
      } else {
        final secret = await SecurityApi.init2FA();
        final title = await SpUtils.getString('CurrentTitle');
        final user = await SpUtils.getString('currentUserName');
        if (!mounted) return;
        code = await showDialog<String>(
          context: context,
          builder: (_) => _Enable2FADialog(
            secret: secret,
            uri: Uri(
              scheme: 'otpauth',
              host: 'totp',
              path: '$title:$user',
              queryParameters: {'secret': secret, 'issuer': title},
            ).toString(),
          ),
        );
      }
      if (code == null || code.isEmpty) return;
      await SecurityApi.set2FA(!enabled, code);
      await _loadSettings();
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _deletePasskey(Map passkey) async {
    final ok = await showAppConfirm(
        context: context,
        title: l10n.deletePasskey,
        content: '${passkey['name']}',
        danger: true);
    if (!ok) return;
    try {
      await SecurityApi.deletePasskey(passkey['id'] as String);
      await _loadSettings();
    } catch (e) {
      _showError(e);
    }
  }

  /// El registro de passkeys va ligado al dominio: solo se puede en la web
  Future<void> _addPasskey() async {
    try {
      final siteUrl = await SpUtils.getString('CurrentBaseUrl');
      await launchUrl(Uri.parse('$siteUrl/settings?tab=security'),
          mode: LaunchMode.externalApplication);
    } catch (e) {
      _showError(e);
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(appSnack(msg));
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
                _sectionTitle(l10n.passwordSection),
                GhostButton(
                  label: l10n.changePassword,
                  icon: Icons.lock_outline,
                  onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) => const _PasswordDialog()),
                ),
                const SizedBox(height: 24),
                if (_settings != null) ...[
                  _build2FASection(),
                  const SizedBox(height: 24),
                  if (_passkeysEnabled) ...[
                    _buildPasskeySection(),
                    const SizedBox(height: 24),
                  ],
                ],
                _buildGuardSection(),
                if (_canLock) ...[
                  const SizedBox(height: 16),
                  GroupCard(children: [
                    _switchRow(Icons.lock_outline, l10n.appLock,
                        AppLock.enabled, _toggleLock),
                  ]),
                  const SizedBox(height: 8),
                  Text(l10n.appLockDescription,
                      style: TextStyle(fontSize: 11.5, color: AppColors.ink3)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text,
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.ink2)),
      );

  Widget _build2FASection() {
    final enabled = _settings!['two_fa_enabled'] == true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(l10n.twoFASection),
        _switchRow(
            Icons.shield_outlined,
            enabled ? l10n.enabled2FA : l10n.disabled2FA,
            enabled,
            (_) => _toggle2FA(enabled)),
      ],
    );
  }

  Widget _buildPasskeySection() {
    final passkeys = (_settings!['passkeys'] as List?) ?? const [];
    final dates = MaterialLocalizations.of(context);
    String date(String iso) =>
        dates.formatMediumDate(DateTime.parse(iso).toLocal());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(l10n.passkeySection),
        if (passkeys.isNotEmpty) ...[
          GroupCard(
            children: [
              for (final Map k in passkeys)
                ListTile(
                  leading: Icon(Icons.fingerprint, color: AppColors.primary),
                  title: Text('${k['name']}',
                      style: TextStyle(fontSize: 14.5, color: AppColors.ink)),
                  subtitle: Text(
                      '${l10n.passkeyCreated(date(k['created_at']))} · '
                      '${k['used_at'] == null ? l10n.passkeyNeverUsed : l10n.passkeyUsed(date(k['used_at']))}',
                      style: TextStyle(fontSize: 11.5, color: AppColors.ink3)),
                  trailing: IconButton(
                    icon: Icon(Icons.close, color: AppColors.ink2),
                    tooltip: l10n.deletePasskey,
                    onPressed: () => _deletePasskey(k),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
        ],
        GhostButton(
          label: l10n.addPasskey,
          icon: Icons.add_moderator_outlined,
          onPressed: _addPasskey,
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
              child: Icon(icon, size: 18, color: AppColors.primary),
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

/// 重设密码弹窗
class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog();

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _currentPwd = TextEditingController();
  final _newPwd = TextEditingController();
  final _confirmPwd = TextEditingController();
  bool _changingPwd = false;
  String? _error;

  @override
  void dispose() {
    _currentPwd.dispose();
    _newPwd.dispose();
    _confirmPwd.dispose();
    super.dispose();
  }

  /// 重设密码
  Future<void> _changePassword() async {
    if (_newPwd.text.length < 6) {
      setState(() => _error = l10n.passwordTooShort);
      return;
    }
    if (_newPwd.text != _confirmPwd.text) {
      setState(() => _error = l10n.passwordMismatch);
      return;
    }
    setState(() {
      _error = null;
      _changingPwd = true;
    });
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
      ScaffoldMessenger.of(context)
          .showSnackBar(appSnack(l10n.passwordChanged));
      Navigator.of(context, rootNavigator: true)
          .pushNamedAndRemoveUntil('/home', (route) => false);
    } catch (e) {
      final msg = e.toString().replaceAll('Exception: ', '');
      if (mounted) setState(() => _error = l10n.passwordChangeFailed(msg));
    } finally {
      if (mounted) setState(() => _changingPwd = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppDialogCard(
      header: Text(l10n.changePassword,
          style: TextStyle(
              fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.ink)),
      content: Flexible(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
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
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!,
                    style: const TextStyle(
                        fontSize: 12.5, color: AppColors.danger)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        AppDialogButton(
            label: l10n.cancel, onPressed: () => Navigator.pop(context)),
        AppDialogButton(
          label: _changingPwd ? l10n.saving : l10n.saveNewPassword,
          primary: true,
          onPressed: _changingPwd ? null : _changePassword,
        ),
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

/// QR y clave para la app de autenticación; devuelve el código escrito
class _Enable2FADialog extends StatefulWidget {
  final String secret;
  final String uri;

  const _Enable2FADialog({required this.secret, required this.uri});

  @override
  State<_Enable2FADialog> createState() => _Enable2FADialogState();
}

class _Enable2FADialogState extends State<_Enable2FADialog> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _submit() => Navigator.pop(context, _code.text.trim());

  @override
  Widget build(BuildContext context) {
    return AppDialogCard(
      header: Text(l10n.enable2FA,
          style: TextStyle(
              fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.ink)),
      content: Flexible(
        child: SingleChildScrollView(
          child: Column(
            children: [
              Text(l10n.scan2FA,
                  style: TextStyle(fontSize: 13, color: AppColors.ink2)),
              const SizedBox(height: 12),
              // fondo blanco para que se lea también en tema oscuro
              SizedBox.square(
                dimension: 180,
                child: QrImageView(
                    data: widget.uri, backgroundColor: Colors.white),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                icon: const Icon(Icons.copy, size: 14),
                label:
                    Text(widget.secret, style: const TextStyle(fontSize: 11.5)),
                onPressed: () =>
                    Clipboard.setData(ClipboardData(text: widget.secret)),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _code,
                keyboardType: TextInputType.number,
                decoration: appFieldDecoration(l10n.twoFACode),
                onSubmitted: (_) => _submit(),
              ),
            ],
          ),
        ),
      ),
      actions: [
        AppDialogButton(
            label: l10n.cancel, onPressed: () => Navigator.pop(context)),
        AppDialogButton(label: l10n.ok, primary: true, onPressed: _submit),
      ],
    );
  }
}
