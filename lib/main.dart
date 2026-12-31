import 'dart:ui' show AppExitResponse;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloudpavilion/util/PhotoBackup.dart';
import 'package:cloudpavilion/config/Responsive.dart';
import 'package:cloudpavilion/config/AppTheme.dart';
import 'package:cloudpavilion/config/ThemeController.dart';
import 'package:cloudpavilion/page/index/bottomBar.dart';
import 'package:cloudpavilion/util/DownloadManager.dart';
import 'package:cloudpavilion/util/DesktopBackground.dart';
import 'package:cloudpavilion/util/DioUtil.dart';
import 'package:cloudpavilion/util/ExternalOpener.dart';
import 'package:cloudpavilion/util/ReveAudioHandler.dart';
import 'package:cloudpavilion/util/SaveThrottle.dart';
import 'package:cloudpavilion/util/SpUtils.dart';
import 'package:cloudpavilion/util/NautilusExtension.dart';
import 'package:cloudpavilion/util/SyncManager.dart';
import 'package:cloudpavilion/util/TokenAutoRefresh.dart';
import 'package:cloudpavilion/util/TrayIcon.dart';
import 'package:cloudpavilion/util/UploadManager.dart';
import 'package:cloudpavilion/util/WifiOnly.dart';
import 'package:cloudpavilion/util/WorkflowTaskManager.dart';
import 'package:flutter_smart_dialog/src/init_dialog.dart';
import 'package:cloudpavilion/page/tools/customToast.dart';
import 'package:cloudpavilion/util/AppCache.dart';
import 'package:cloudpavilion/util/AppLock.dart';
import 'package:cloudpavilion/util/AuthState.dart';
import 'package:cloudpavilion/page/login/login.dart';
import 'package:cloudpavilion/page/login/users.dart';
import 'package:cloudpavilion/handler/AppExceptionHandle.dart';
import 'package:audio_service/audio_service.dart';
import 'package:just_audio_media_kit/just_audio_media_kit.dart';
import 'package:video_player_media_kit/video_player_media_kit.dart';
import 'package:cloudpavilion/l10n/l10n.dart';
import 'package:cloudpavilion/l10n/generated/app_localizations.dart';

void main() {
  // 首次 ensureInitialized 须与应用根 Widget 的 runApp 处于同一 zone，
  // 由 AppExceptionHandle 在 runZonedGuarded 内统一处理（见其 run()）
  AppExceptionHandle().run(bootstrap);
}

/// 异步启动流程：初始化各插件/本地状态后返回要 runApp 的根 Widget。
Future<Widget> bootstrap() async {
  // 先恢复界面语言：后续初始化（如通知渠道名）会用到文案
  await LocaleController.load();
  // Linux / Windows：video_player 与 just_audio 没有自带实现，改由 libmpv 播放。
  // 须早于任何播放器创建；Linux 未安装 mpv 时仅无法播放，不影响启动
  try {
    VideoPlayerMediaKit.ensureInitialized(linux: true, windows: true);
    JustAudioMediaKit.ensureInitialized();
  } catch (e) {
    debugPrint('libmpv: $e');
  }
  // 音频后台播放：注册系统媒体通知栏（Android 前台服务 / iOS 后台音频），
  // 通知栏按钮由 ReveAudioHandler 自定义（仅上一曲/播放暂停/下一曲）
  ReveAudioHandler.instance = await AudioService.init(
    builder: () => ReveAudioHandler(),
    config: AudioServiceConfig(
      androidNotificationChannelId: 'com.cloudpavilion.app.audio',
      androidNotificationChannelName: l10n.musicPlayback,
      androidNotificationOngoing: true,
    ),
  );
  var isLogin = await SpUtils.getBool("isLogin");
  await AppLock.load();
  // 同步初始登录态到全局守卫（未登录进登录页，已登录进主界面）
  AuthState.isLoggedIn.value = isLogin;
  // 恢复已确认的 ModelScope 网关站点：首个请求即跳过 Authorization，避免冷启动 403
  await DioUtil.bootModelScopeSites();
  // 缓存超阈值自动淘汰最旧文件（后台执行，不阻塞启动）
  AppCache.evictIfOverflow();
  // 恢复本地持久化的上传 / 下载任务记录
  DownloadManager.instance.restore();
  UploadManager.instance.restore();
  WifiOnly.watch();
  PhotoBackup.start();
  // 恢复服务器端后台任务跟踪（压缩 / 解压，App 重启后继续提示结果）
  WorkflowTaskManager.instance.restore();
  // 电脑端：恢复同步文件夹并开始定时同步（移动端不执行）
  SyncManager.instance.start();
  installNautilusExtension();
  if (DesktopBackground.supported) startTrayIcon();
  // 上次在外部应用中修改、尚未传回云端的文件
  uploadEdits();
  // 更新离线文件；登录 / 切换账号后再执行一次
  refreshOffline();
  AuthState.isLoggedIn.addListener(refreshOffline);
  // 已登录时启动 token 定时自动刷新，保证会话长效在线
  if (isLogin) TokenAutoRefresh.instance.start();
  return MyApp(
    isLogin: isLogin,
  );
}

class MyApp extends StatefulWidget {
  final bool isLogin;

  const MyApp({super.key, required this.isLogin});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  late ThemeMode _mode = ThemeMode.light;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // 首帧后设置 Android 多任务卡片显示应用正式名称「云阁」（非阻塞，
    // 不放在 main() 中 await，避免平台通道未就绪导致启动卡在首帧；
    // 个别机型/系统不实现该方法会返回平台错误，属非关键装饰性调用，静默忽略，
    // 否则未捕获异常会被 AppExceptionHandle 兜底成「系统错误」toast）
    WidgetsBinding.instance.addPostFrameCallback((_) {
      SystemChrome.setApplicationSwitcherDescription(
              ApplicationSwitcherDescription(label: l10n.appName))
          .catchError((Object _) {
        // 平台错误忽略，不影响使用
      });
    });
    // 恢复本地主题模式
    ThemeController.load().then((_) {
      _mode = ThemeController.mode.value;
      if (mounted) setState(() {});
    });
    ThemeController.mode.addListener(_onThemeChanged);
    LocaleController.messages.addListener(_onLanguageChanged);
  }

  void _onThemeChanged() {
    if (mounted) setState(() => _mode = ThemeController.mode.value);
  }

  /// 文案取自全局 l10n，不经 InheritedWidget，故需主动重建整棵树（保留页面状态）
  void _onLanguageChanged() {
    void rebuild(Element e) {
      e.markNeedsBuild();
      e.visitChildren(rebuild);
    }

    if (mounted) rebuild(context as Element);
  }

  @override
  void didChangeLocales(List<Locale>? locales) => LocaleController.refresh();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 离开前台后进程可能随时被杀：写出尚未落盘的传输记录
    if (state != AppLifecycleState.resumed) SaveThrottle.flushAll();
    // 回到前台时立即检查 token 状态，弥补后台暂停定时器导致的过期
    if (state == AppLifecycleState.resumed) {
      TokenAutoRefresh.instance.refreshIfNeeded();
      // 后台期间的网络变化可能没有收到
      WifiOnly.apply();
      // 从外部应用返回：把保存的修改传回云端
      uploadEdits();
      refreshOffline();
    }
  }

  /// 关闭窗口：开启后台运行时只隐藏，同步继续
  @override
  Future<AppExitResponse> didRequestAppExit() async {
    if (!await DesktopBackground.keepRunning()) {
      await SaveThrottle.flushAll();
      return AppExitResponse.exit;
    }
    await DesktopBackground.hideWindow();
    return AppExitResponse.cancel;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ThemeController.mode.removeListener(_onThemeChanged);
    LocaleController.messages.removeListener(_onLanguageChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final smartBuilder = FlutterSmartDialog.init(
      toastBuilder: (String msg) => CustomToast(msg),
    );
    return MaterialApp(
      title: l10n.appName,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: _mode,
      locale: Locale(l10n.localeName),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      initialRoute: widget.isLogin ? "/" : "/home",
      routes: {
        // 根路由走登录态守卫：未登录时强制显示登录页
        "/": (context) => const AuthGate(),
        "/login": (context) => PageWidth(maxWidth: 460, child: Login()),
        "/home": (context) => PageWidth(maxWidth: 460, child: Login()),
        "/users": (context) => PageWidth(maxWidth: 560, child: Users()),
      },
      navigatorObservers: [FlutterSmartDialog.observer],
      // 同步深浅色标志到静态调色板
      builder: (context, child) {
        AppColors.dark = Theme.of(context).brightness == Brightness.dark;
        // 状态栏透明化，随深浅主题切换图标亮度（移除系统默认黑色遮罩）
        final overlay = SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness:
              AppColors.dark ? Brightness.light : Brightness.dark,
          statusBarBrightness:
              AppColors.dark ? Brightness.dark : Brightness.light,
        );
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlay,
          // 置于最外层：同时盖住弹窗与 toast
          child: AppLock(child: smartBuilder(context, child)),
        );
      },
    );
  }
}

/// 根路由登录态守卫：登录时显示主界面（底部导航），未登录时显示登录页。
///
/// 监听 [AuthState.isLoggedIn]：token 刷新失败 / 登出 / 改密等任何导致
/// 登录态丢失的路径，都会立即把主界面替换为登录页，
/// 避免未登录仍停留在存储/分类等内部页面。
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AuthState.isLoggedIn,
      builder: (context, _) {
        return AuthState.isLoggedIn.value
            ? Bottom()
            : PageWidth(maxWidth: 460, child: Login());
      },
    );
  }
}
