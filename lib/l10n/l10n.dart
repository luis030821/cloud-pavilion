import 'package:flutter/widgets.dart';
import 'package:cloudpavilion/l10n/generated/app_localizations.dart';
import 'package:cloudpavilion/util/SpUtils.dart';

/// 当前语言的文案。用全局入口而非 AppLocalizations.of(context)：
/// 上传 / 下载管理器与错误处理没有 context，异步回调里 context 也可能已卸载。
AppLocalizations get l10n => LocaleController.messages.value;

/// 界面语言控制器（全局单例，持久化到本地）
class LocaleController {
  /// 与 Android 端 AppLocale.kt 读取的 key 保持一致
  static const _key = 'appLanguage';

  /// 用户选择的语言代码；空串表示跟随系统
  static String selected = '';

  static final ValueNotifier<AppLocalizations> messages =
      ValueNotifier(_resolve());

  static Future<void> load() async {
    selected = await SpUtils.getString(_key);
    refresh();
  }

  static Future<void> set(String languageCode) async {
    selected = languageCode;
    await SpUtils.setString(_key, languageCode);
    refresh();
  }

  /// 重新解析语言（用户切换或系统语言变化时）
  static void refresh() {
    final next = _resolve();
    if (next.localeName != messages.value.localeName) messages.value = next;
  }

  /// 不支持的语言回退到 supportedLocales 的第一个（西班牙语）
  static AppLocalizations _resolve() =>
      lookupAppLocalizations(basicLocaleListResolution(
        selected.isEmpty
            ? WidgetsBinding.instance.platformDispatcher.locales
            : [Locale(selected)],
        AppLocalizations.supportedLocales,
      ));
}
