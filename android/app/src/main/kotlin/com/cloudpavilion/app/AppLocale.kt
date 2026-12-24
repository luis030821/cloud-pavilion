package com.cloudpavilion.app

import android.content.Context
import android.content.res.Configuration
import java.util.Locale

/// 让通知文案使用 App 内选择的语言（Dart 侧 LocaleController 写入）；未选择时跟随系统
fun Context.withAppLocale(): Context {
    val language = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        .getString("flutter.appLanguage", "")
    if (language.isNullOrEmpty()) return this
    val config = Configuration(resources.configuration)
    config.setLocale(Locale.forLanguageTag(language))
    return createConfigurationContext(config)
}
