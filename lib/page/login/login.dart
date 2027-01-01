import 'dart:typed_data';

import 'package:cloudpavilion/util/ErrorText.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cloudpavilion/api/AuthApi.dart';
import 'package:cloudpavilion/api/BrowserLogin.dart';
import 'package:cloudpavilion/api/FileApi.dart';
import 'package:cloudpavilion/config/AppTheme.dart';
import 'package:cloudpavilion/config/AppWidgets.dart';
import 'package:cloudpavilion/exception/DebugReportException.dart';
import 'package:cloudpavilion/page/login/users.dart';
import 'package:cloudpavilion/util/AuthState.dart';
import 'package:cloudpavilion/util/DownloadManager.dart';
import 'package:cloudpavilion/util/SpUtils.dart';
import 'package:cloudpavilion/util/TokenAutoRefresh.dart';
import 'package:cloudpavilion/util/TokenManager.dart';
import 'package:cloudpavilion/util/SyncManager.dart';
import 'package:cloudpavilion/util/UploadManager.dart';
import 'package:cloudpavilion/util/WorkflowTaskManager.dart';
import 'dart:convert';

import '../../config/SlideUpPageRoute.dart';
import 'native_input.dart';
import 'package:cloudpavilion/l10n/l10n.dart';

/// 登录页（站点绑定 + 账号密码登录合并单页）
/// URL del sitio sin espacios ni barra final, con https:// si no trae esquema;
/// null si no es válida
String? normalizeSiteUrl(String input) {
  var url = input.trim();
  if (!url.contains('://')) url = 'https://$url';
  url = url.replaceFirst(RegExp(r'/+$'), '');
  final uri = Uri.tryParse(url);
  return uri != null && uri.isAbsolute && uri.host.isNotEmpty ? url : null;
}

/// true si la contraseña viajaría sin cifrar fuera de este equipo
bool isInsecureSite(String siteUrl) {
  final uri = Uri.parse(siteUrl);
  return uri.isScheme('http') &&
      !const ['localhost', '127.0.0.1', '::1'].contains(uri.host);
}

class Login extends StatefulWidget {
  const Login({super.key, this.showBack = false});

  /// 是否为「从账户管理 / 绑定新站点等二级入口」打开：
  /// 只有这种情况才在左上角显示返回箭头；首次进入/登出后进入不显示
  final bool showBack;

  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  var _siteName = l10n.logIn;

  TextEditingController _siteAddrController = TextEditingController();
  TextEditingController _emailController = TextEditingController();
  TextEditingController _passwordController = TextEditingController();
  final _captchaController = TextEditingController();
  bool _showPassword = false;
  bool _busy = false;
  bool _fixedSite = false; // dirección impuesta por API_URL: sin campo

  /// 当前验证码及其所属站点；null 表示无需验证码（或尚未查询）
  Future<({String ticket, Uint8List image})>? _captcha;
  String? _captchaSite;

  // 控件被创建的时候，会执行 initState
  @override
  void initState() {
    super.initState();
    getTitle();
    if (kIsWeb) _loadDefaultSite();
  }

  /// La imagen Docker publica API_URL en config.json: si viene, se usa esa
  /// dirección y se oculta el campo; sin él, campo vacío
  void _loadDefaultSite() async {
    try {
      final res = await Dio().get('${Uri.base.resolve('config.json')}');
      final url = res.data['apiUrl'] as String;
      if (mounted && url.trim().isNotEmpty) {
        setState(() {
          _siteAddrController.text = url;
          _fixedSite = true;
        });
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    // 订阅主题：深浅色切换时重建登录页配色
    Theme.of(context);
    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final padTop = MediaQuery.of(context).padding.top;
                return SingleChildScrollView(
                  // 上边距含状态栏；整体垂直居中，避免顶部过挤、底部空太多
                  padding: EdgeInsets.fromLTRB(
                      pagePad, padTop + 16, pagePad, 24),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                        minHeight: constraints.maxHeight - padTop - 40),
                    child: IntrinsicHeight(
                      child: AutofillGroup(
                          child: Column(
                        children: [
                          if (widget.showBack)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: IconTile(
                                icon: Icons.arrow_back_ios_new,
                                filled: false,
                                compact: true,
                                onTap: () => Navigator.pop(context),
                              ),
                            ),
                          const Spacer(),
                          _LogoMark(size: 58),
                          const SizedBox(height: 16),
                          Text(
                            _siteName,
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.3,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 26),
                          if (!_fixedSite) ...[
                            // 站点地址
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                l10n.serverAddress,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.ink2,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            _LoginField(
                              icon: Icons.public,
                              hintText: 'https://your-site.com',
                              controller: _siteAddrController,
                              keyboardType: TextInputType.url,
                            ),
                            const SizedBox(height: 16),
                          ],
                          // 邮箱
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              l10n.email,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.ink2,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          _LoginField(
                            icon: Icons.email_outlined,
                            hintText: l10n.emailHint,
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [
                              AutofillHints.username,
                              AutofillHints.email,
                            ],
                          ),
                          const SizedBox(height: 16),
                          // 密码
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              l10n.password,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.ink2,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          _LoginField(
                            icon: Icons.lock_outline,
                            hintText: l10n.passwordHint,
                            controller: _passwordController,
                            obscure: !_showPassword,
                            suffixIcon: IconButton(
                              tooltip: _showPassword
                                  ? l10n.hidePassword
                                  : l10n.showPassword,
                              icon: Icon(
                                  _showPassword
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  color: AppColors.ink3,
                                  size: 22),
                              onPressed: () => setState(
                                  () => _showPassword = !_showPassword),
                            ),
                            onSubmitted: (_) => login(context),
                            keyboardType: TextInputType.visiblePassword,
                            autofillHints: const [AutofillHints.password],
                          ),
                          if (_captcha != null) ..._captchaSection(context),
                          const SizedBox(height: 18),
                          PillButton(
                            label: l10n.logIn,
                            loading: _busy,
                            onPressed: () => login(context),
                          ),
                          // la web no puede escuchar en 127.0.0.1
                          if (!kIsWeb) ...[
                            const SizedBox(height: 10),
                            GhostButton(
                              label: l10n.logInWithBrowser,
                              icon: Icons.key_rounded,
                              onPressed: () => loginWithBrowser(context),
                            ),
                          ],
                          const SizedBox(height: 14),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              GhostButton(
                                label: l10n.manageAccounts,
                                icon: Icons.switch_account_rounded,
                                onPressed: () {
                                  Navigator.push(
                                      context, SlideUpPageRoute(Users()));
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            alignment: WrapAlignment.center,
                            children: [
                              TextButton(
                                onPressed: _sendResetEmail,
                                child: Text(l10n.forgotPassword),
                              ),
                              TextButton(
                                onPressed: _register,
                                child: Text(l10n.createAccount),
                              ),
                            ],
                          ),
                          const Spacer(),
                        ],
                      )),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _captchaSection(BuildContext context) {
    final retry = TextButton.icon(
      onPressed: _loadCaptcha,
      icon: const Icon(Icons.refresh),
      label: Text('${l10n.captchaLoadFailed} ${l10n.retry}'),
    );
    return [
      const SizedBox(height: 16),
      SizedBox(
        height: 60,
        child: FutureBuilder(
          future: _captcha,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (!snapshot.hasData) return Center(child: retry);
            return Center(
              child: InkWell(
                onTap: _loadCaptcha,
                child: Image.memory(
                  snapshot.data!.image,
                  width: double.infinity,
                  height: 60,
                  semanticLabel: l10n.captchaImageLabel,
                  errorBuilder: (_, __, ___) => retry,
                ),
              ),
            );
          },
        ),
      ),
      const SizedBox(height: 10),
      _LoginField(
        icon: Icons.verified_user_outlined,
        hintText: l10n.captchaHint,
        controller: _captchaController,
        onSubmitted: (_) => login(context),
      ),
    ];
  }

  /// 为 [_captchaSite] 换一张验证码（首次加载、点图刷新、重试、登录失败后）
  void _loadCaptcha() {
    _captchaController.clear();
    setState(() {
      // ignore()：错误交给 FutureBuilder / await 处理，避免订阅前报未捕获异常
      _captcha = AuthApi.getCaptcha(_captchaSite!)..ignore();
    });
  }

  /// 站点换了（或首次提交）时查询是否需要登录验证码，需要则显示
  Future<void> _checkCaptcha(String siteUrl, dynamic type) async {
    if (_captchaSite == siteUrl) return;
    setState(() {
      _captcha = null;
      _captchaSite = null;
    });
    try {
      final config = await AuthApi.getConfig(siteUrl, 'login');
      if (config['login_captcha'] != true) return;
    } catch (_) {
      return; // 查询失败不阻塞登录，按无验证码尝试
    }
    // tcaptcha 在服务端与 normal 走同一套图形校验；其余类型需要浏览器组件
    if (![null, 'normal', 'tcaptcha'].contains(type)) {
      throw DebugReportException(l10n.captchaUnsupported);
    }
    if (!mounted) return;
    _captchaSite = siteUrl;
    _loadCaptcha();
  }

  void getTitle() async {
    var result = await SpUtils.getString('CurrentTitle');
    if (mounted && result.isNotEmpty) {
      setState(() {
        _siteName = result;
      });
    }
  }

  /// 登录（先配置站点，再账号密码登录）
  void login(BuildContext context) async {
    // Enter en la contraseña no pasa por el botón deshabilitado
    if (_busy) return;
    setState(() => _busy = true);
    try {
      // 1. 校验站点地址并读取站点配置
      final site = await _prepareSite();
      if (site == null) return;
      final (siteUrl, config) = site;

      // 2. 校验邮箱和密码
      if (_emailController.text.isEmpty) {
        throw FormatException(l10n.emailRequired);
      }
      if (_passwordController.text.isEmpty) {
        throw FormatException(l10n.passwordRequired);
      }
      // 3. 站点要求时先完成图形验证码
      if (!mounted) return;
      await _checkCaptcha(siteUrl, config['captcha_type']);
      String? ticket;
      if (_captcha != null) {
        if (_captchaController.text.trim().isEmpty) {
          throw FormatException(l10n.captchaRequired);
        }
        ticket = (await _captcha!).ticket;
      }
      // 4. 登录（V4 JWT）；站点配置在成功后才保存
      dynamic result;
      try {
        result = await AuthApi.login(
            siteUrl, _emailController.text, _passwordController.text,
            captcha: _captchaController.text.trim(), ticket: ticket);
      } finally {
        // ticket 一次性：无论结果如何都换新图（含 2FA 取消后重新登录）
        if (ticket != null && mounted) _loadCaptcha();
      }
      if (result['code'] == 203) {
        final sessionId = result['data'].toString();
        var label = l10n.twoFactorHint;
        do {
          if (!mounted || !context.mounted) return;
          // mientras se escribe el código no hay nada cargando
          setState(() => _busy = false);
          final otp = await showAppInput(
            context: context,
            title: l10n.twoFactorTitle,
            label: label,
            keyboardType: TextInputType.number,
            autocomplete: 'one-time-code',
          );
          if (otp == null || !mounted) return; // 用户取消
          setState(() => _busy = true);
          // 验证器常以「123 456」形式复制
          result = await AuthApi.login2FA(
              siteUrl, otp.replaceAll(RegExp(r'\s'), ''), sessionId);
          label = l10n.twoFactorWrongCode;
        } while (result['code'] == 40022); // 验证码错误：会话仍有效，可重试
      }
      if (result['code'] != 0) {
        throw DebugReportException(
            result['msg']?.toString() ?? l10n.wrongCredentials);
      }

      if (!mounted || !context.mounted) return;
      await _finalizeLogin(context, result, siteUrl, _emailController.text);
    } catch (e) {
      // 登录失败：显式提示（不依赖全局异常处理器）
      if (mounted && context.mounted) _showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Login en el navegador del sistema, donde se puede usar una passkey
  void loginWithBrowser(BuildContext context) async {
    try {
      final site = await _prepareSite();
      if (site == null) return;
      final (siteUrl, config) = site;
      // iOS suspende la app al salir a Safari: allí la vista va dentro de la app
      final ios = defaultTargetPlatform == TargetPlatform.iOS;
      final result = await BrowserLogin.run(siteUrl,
          doneMessage: l10n.browserLoginDone,
          open: (url) => launchUrl(url,
              mode: ios
                  ? LaunchMode.inAppBrowserView
                  : LaunchMode.externalApplication));
      if (result == null) return;
      if (ios) await closeInAppWebView();
      if (result['code'] != 0) {
        throw DebugReportException(
            result['msg']?.toString() ?? l10n.wrongCredentials);
      }
      if (!mounted || !context.mounted) return;
      await _finalizeLogin(
          context, result, siteUrl, result['data']['user']['email'] as String);
    } catch (e) {
      if (mounted && context.mounted) _showError(context, e);
    }
  }

  /// 注册 / 重置邮件使用的界面语言（用户选择优先，其次系统语言）
  String get _lang => LocaleController.selected.isNotEmpty
      ? LocaleController.selected
      : WidgetsBinding.instance.platformDispatcher.locale.languageCode;

  /// 找回密码：校验站点，询问邮箱（站点要求时带验证码），发送重设邮件
  Future<void> _sendResetEmail() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final site = await _prepareSite();
      if (site == null) return;
      final (siteUrl, _) = site;
      final config = await AuthApi.getConfig(siteUrl, 'login');
      if (!mounted) return;
      // 对话框交互期间不再占用忙碌状态
      setState(() => _busy = false);
      final email = await showAppInput(
        context: context,
        title: l10n.forgotPassword,
        label: l10n.email,
        initial: _emailController.text,
        keyboardType: TextInputType.emailAddress,
      );
      if (email == null || email.trim().isEmpty || !mounted) return;
      String? captcha, ticket;
      if (config['forget_captcha'] == true) {
        final c = await _askCaptcha(siteUrl);
        if (c == null || !mounted) return;
        (captcha, ticket) = c;
      }
      final result = await AuthApi.sendResetEmail(siteUrl, email.trim(),
          captcha: captcha, ticket: ticket, language: _lang);
      if (!mounted) return;
      if (result['code'] != 0) {
        throw DebugReportException(
            result['msg']?.toString() ?? l10n.unknownError);
      }
      ScaffoldMessenger.of(context)
          .showSnackBar(appSnack(l10n.resetEmailSent));
    } catch (e) {
      if (mounted && context.mounted) _showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 注册新账号（站点开启注册时）：表单提交，成功后预填邮箱方便登录
  Future<void> _register() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final site = await _prepareSite();
      if (site == null) return;
      final (siteUrl, _) = site;
      final config = await AuthApi.getConfig(siteUrl, 'login');
      if (config['register_enabled'] != true) {
        throw DebugReportException(l10n.registerDisabled);
      }
      if (!mounted) return;
      // 对话框交互期间不再占用忙碌状态（其自带表单与提示）
      setState(() => _busy = false);
      final form =
          await _showRegisterDialog(siteUrl, config['reg_captcha'] == true);
      if (form == null || !mounted) return;
      final result = await AuthApi.register(siteUrl, form.email, form.password,
          captcha: form.captcha.isEmpty ? null : form.captcha,
          ticket: form.ticket.isEmpty ? null : form.ticket,
          language: _lang);
      if (!mounted) return;
      final code = result['code'];
      if (code == 40032) throw DebugReportException(l10n.emailInUse);
      if (code != 0 && code != 203) {
        throw DebugReportException(
            result['msg']?.toString() ?? l10n.unknownError);
      }
      ScaffoldMessenger.of(context).showSnackBar(appSnack(
          code == 203 ? l10n.activationEmailSent : l10n.accountCreated));
      _emailController.text = form.email;
    } catch (e) {
      if (mounted && context.mounted) _showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 图形验证码弹窗（找回密码用）：点图换新，返回输入码与 ticket；取消为 null
  Future<(String, String)?> _askCaptcha(String siteUrl) =>
      showDialog<(String, String)>(
        context: context,
        builder: (_) => _CaptchaAsk(siteUrl: siteUrl),
      );

  /// 注册表单弹窗：邮箱 + 密码 + 确认（站点要求时含图形验证码）；
  /// 取消返回 null
  Future<
      ({String email, String password, String captcha, String ticket})?> _showRegisterDialog(
      String siteUrl, bool needCaptcha) async {
    final result = await showDialog<(String, String, String, String)>(
      context: context,
      builder: (_) =>
          _RegisterForm(siteUrl: siteUrl, needCaptcha: needCaptcha),
    );
    if (result == null) return null;
    return (
      email: result.$1,
      password: result.$2,
      captcha: result.$3,
      ticket: result.$4
    );
  }

  /// 登录失败统一提示：解析常见异常为中文文案并用 SnackBar 显示
  void _showError(BuildContext context, Object e) {
    String msg;
    if (e is DebugReportException) {
      msg = e.message;
    } else if (e is FormatException) {
      final m = e.message.toString();
      msg = m.isEmpty ? l10n.invalidInput : m;
    } else if (e is DioException) {
      final resp = e.response;
      if (resp != null) {
        final body = resp.data;
        if (body is Map &&
            body['msg'] != null &&
            body['msg'].toString().isNotEmpty) {
          msg = body['msg'].toString();
        } else {
          msg = l10n.requestFailedStatus('${resp.statusCode}');
        }
      } else {
        switch (e.type) {
          case DioExceptionType.connectionTimeout:
            msg = l10n.connectTimeout;
          case DioExceptionType.receiveTimeout:
            msg = l10n.responseTimeout;
          case DioExceptionType.unknown:
            msg = l10n.connectionFailedCheckServer;
          default:
            msg = l10n.networkRequestFailed;
        }
      }
    } else {
      msg = l10n.operationFailed(errorText(e, l10n.unknownError));
    }
    ScaffoldMessenger.of(context)
        .showSnackBar(appSnack(msg));
  }

  /// 校验站点地址，返回去掉末尾斜杠的站点 URL 及其基础配置
  /// null: el usuario no quiso seguir por una conexión sin cifrar
  Future<(String, dynamic)?> _prepareSite() async {
    final siteUrl = normalizeSiteUrl(_siteAddrController.text);
    if (siteUrl == null) {
      throw DebugReportException(l10n.serverConfigError);
    }
    if (isInsecureSite(siteUrl) &&
        (!mounted ||
            !await showAppConfirm(
              context: context,
              title: l10n.insecureSiteTitle,
              content: l10n.insecureSiteWarning,
              confirmText: l10n.logIn,
              danger: true,
            ))) {
      return null;
    }
    final config = await AuthApi.getConfig(siteUrl);
    final siteTitle = config['title']?.toString() ?? '';
    if (mounted) setState(() => _siteName = siteTitle);
    return (siteUrl, config);
  }

  /// 登录成功后的统一收尾：保存 token 对、本地账号并跳转根目录
  Future<void> _finalizeLogin(BuildContext context,
      Map<String, dynamic> result, String siteUrl, String userName) async {
    // 登录新账号：清空文件列表 / 元数据缓存，避免串用上一个账号的数据
    FileApi.clearAllCache();
    // 保存 token 对
    final token = result['data']['token'];
    await TokenManager.saveTokens(
      siteUrl: siteUrl,
      accessToken: token['access_token'],
      refreshToken: token['refresh_token'],
      accessExpires: DateTime.parse(token['access_expires']),
      refreshExpires: DateTime.parse(token['refresh_expires']),
    );

    await SpUtils.setString('CurrentBaseUrl', siteUrl);
    await SpUtils.setString('CurrentTitle', _siteName);

    // 加载本地账号
    Map<String, dynamic> userInfo = {
      'data': result['data']['user'],
      'userName': userName,
      'siteName': _siteName,
      'siteUrl': siteUrl
    };
    convertAvatar(siteUrl, userInfo['data']);

    // token 单独存入安全存储（accounts 中不再保留明文副本）
    await TokenManager.saveSnapshot(
      siteUrl: siteUrl,
      userName: userName,
      token: Map<String, dynamic>.from(token as Map),
    );

    final accountList = <String>[];
    accountList.add(json.encode(userInfo));

    List<String> localList = await SpUtils.getStringList('accounts');

    if (localList.isNotEmpty) {
      for (var value in localList) {
        Map<String, dynamic> jsonData = json.decode(value);
        if (jsonData['siteUrl'] != siteUrl ||
            jsonData['userName'] != userInfo['userName']) {
          accountList.add(value);
        }
      }
    }
    SpUtils.setString('currentUserName', userName);
    SpUtils.setStringList('accounts', accountList);
    SpUtils.setString('userInfo', json.encode(userInfo));
    SpUtils.setBool("isLogin", true);
    AuthState.isLoggedIn.value = true;
    SpUtils.setString('currentMenu', 'cloudreve://my');
    SpUtils.setString('folderStack', '');
    SpUtils.setString('computerMenu', '');
    SpUtils.setString('computerStack', '');
    // 加载该账号的任务记录（下载/上传/后台任务按账号隔离）
    await DownloadManager.instance.switchAccount();
    await UploadManager.instance.switchAccount();
    await WorkflowTaskManager.instance.switchAccount();
    await SyncManager.instance.switchAccount();
    // 登录成功后启动 token 定时自动刷新
    TokenAutoRefresh.instance.start();

    // 跳转根目录（前面多个 await，页面可能已销毁）
    if (!context.mounted) return;
    Navigator.pushReplacementNamed(context, "/");
  }

  convertAvatar(String siteUrl, Map<String, dynamic> jsonData) {
    String avatar = siteUrl + '/api/v4/user/avatar/' + jsonData['id'];
    jsonData['avatar'] = avatar;
  }
}

/// 图形验证码弹窗：图片 + 输入框；返回输入码与 ticket
class _CaptchaAsk extends StatefulWidget {
  final String siteUrl;
  const _CaptchaAsk({required this.siteUrl});

  @override
  State<_CaptchaAsk> createState() => _CaptchaAskState();
}

class _CaptchaAskState extends State<_CaptchaAsk> {
  final _controller = TextEditingController();
  Future<({String ticket, Uint8List image})>? _image;

  @override
  void initState() {
    super.initState();
    _image = AuthApi.getCaptcha(widget.siteUrl);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _reload() =>
      setState(() => _image = AuthApi.getCaptcha(widget.siteUrl));

  Future<void> _submit() async {
    final c = await _image;
    final code = _controller.text.trim();
    if (c == null || code.isEmpty || !mounted) return;
    Navigator.pop(context, (code, c.ticket));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(l10n.captchaRequired),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 60,
            child: FutureBuilder(
              future: _image,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!snap.hasData) {
                  return Center(
                    child: TextButton(
                      onPressed: _reload,
                      child: Text('${l10n.captchaLoadFailed} ${l10n.retry}'),
                    ),
                  );
                }
                return InkWell(
                  onTap: _reload,
                  child: Image.memory(snap.data!.image,
                      width: 240, height: 60,
                      semanticLabel: l10n.captchaImageLabel),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _controller,
            autofocus: true,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(hintText: l10n.captchaHint),
          ),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: Text(l10n.cancel)),
        TextButton(onPressed: _submit, child: Text(l10n.ok)),
      ],
    );
  }
}

/// 注册表单：邮箱 + 密码 + 确认（站点要求时含图形验证码）
class _RegisterForm extends StatefulWidget {
  final String siteUrl;
  final bool needCaptcha;
  const _RegisterForm({required this.siteUrl, required this.needCaptcha});

  @override
  State<_RegisterForm> createState() => _RegisterFormState();
}

class _RegisterFormState extends State<_RegisterForm> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _captcha = TextEditingController();
  Future<({String ticket, Uint8List image})>? _captchaImage;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.needCaptcha) {
      _captchaImage = AuthApi.getCaptcha(widget.siteUrl);
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    _captcha.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    void fail(String msg) => setState(() => _error = msg);
    if (_email.text.trim().isEmpty) return fail(l10n.emailRequired);
    if (_password.text.length < 6) return fail(l10n.passwordTooShort);
    if (_password.text != _confirm.text) return fail(l10n.passwordMismatch);
    String? ticket;
    if (widget.needCaptcha) {
      if (_captcha.text.trim().isEmpty) return fail(l10n.captchaRequired);
      final c = await _captchaImage;
      if (c == null) return fail(l10n.captchaRequired);
      ticket = c.ticket;
    }
    if (mounted) {
      Navigator.pop(context, (
        _email.text.trim(),
        _password.text,
        _captcha.text.trim(),
        ticket ?? ''
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(l10n.createAccount),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [
                AutofillHints.email,
                AutofillHints.username
              ],
              decoration: InputDecoration(hintText: l10n.email),
            ),
            TextField(
              controller: _password,
              obscureText: true,
              autofillHints: const [AutofillHints.newPassword],
              decoration: InputDecoration(hintText: l10n.password),
            ),
            TextField(
              controller: _confirm,
              obscureText: true,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(hintText: l10n.passwordConfirm),
            ),
            if (widget.needCaptcha) ...[
              const SizedBox(height: 14),
              SizedBox(
                height: 60,
                child: FutureBuilder(
                  future: _captchaImage,
                  builder: (context, snap) {
                    if (snap.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (!snap.hasData) {
                      return Center(
                        child: TextButton(
                          onPressed: () => setState(() =>
                              _captchaImage = AuthApi.getCaptcha(widget.siteUrl)),
                          child:
                              Text('${l10n.captchaLoadFailed} ${l10n.retry}'),
                        ),
                      );
                    }
                    return InkWell(
                      onTap: () => setState(() =>
                          _captchaImage = AuthApi.getCaptcha(widget.siteUrl)),
                      child: Image.memory(snap.data!.image,
                          width: 240, height: 60,
                          semanticLabel: l10n.captchaImageLabel),
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _captcha,
                decoration: InputDecoration(hintText: l10n.captchaHint),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: TextStyle(color: AppColors.danger)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: Text(l10n.cancel)),
        TextButton(onPressed: _submit, child: Text(l10n.ok)),
      ],
    );
  }
}

/// 登录输入框（白底圆角 + 前缀图标）
class _LoginField extends StatelessWidget {
  final IconData icon;
  final String hintText;
  final TextEditingController controller;
  final bool obscure;
  final Widget? suffixIcon;
  final TextInputType keyboardType;
  final Iterable<String>? autofillHints; // null: campo fuera del autofill
  final ValueChanged<String>? onSubmitted;

  const _LoginField({
    required this.icon,
    required this.hintText,
    required this.controller,
    this.obscure = false,
    this.suffixIcon,
    this.keyboardType = TextInputType.text,
    this.autofillHints,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.line, width: 1.5),
        borderRadius: BorderRadius.circular(16),
      ),
      child: kIsWeb && autofillHints != null
          ? InputDecorator(
              decoration: _decoration(null),
              child: SizedBox(
                height: 22,
                child: NativeInput(
                  controller: controller,
                  autocomplete: obscure || suffixIcon != null
                      ? 'current-password'
                      : 'username',
                  obscure: obscure,
                  placeholder: hintText,
                  style: _textStyle,
                  onSubmitted: onSubmitted,
                ),
              ),
            )
          : TextField(
              controller: controller,
              obscureText: obscure,
              keyboardType: keyboardType,
              autofillHints: autofillHints,
              onSubmitted: onSubmitted,
              style: _textStyle,
              decoration: _decoration(hintText),
            ),
    );
  }

  TextStyle get _textStyle => TextStyle(fontSize: 15, color: AppColors.ink);

  InputDecoration _decoration(String? hint) => InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: AppColors.ink3),
        border: InputBorder.none,
        prefixIcon: Icon(icon, color: AppColors.ink3, size: 22),
        suffixIcon: suffixIcon,
        contentPadding:
            const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
      );
}

/// 品牌 Logo 标记（渐变圆角方块 + 云图标）
class _LogoMark extends StatelessWidget {
  final double size;

  const _LogoMark({required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: AppColors.brandGradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(size * 0.32),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: .3),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Icon(
        Icons.cloud,
        size: size * 0.52,
        color: Colors.white,
      ),
    );
  }
}
