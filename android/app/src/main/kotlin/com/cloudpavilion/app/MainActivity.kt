package com.cloudpavilion.app

import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.ActivityInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.provider.MediaStore
import android.provider.Settings
import android.view.WindowManager
import android.webkit.MimeTypeMap
import androidx.core.content.FileProvider
import com.ryanheise.audioservice.AudioServiceFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlin.concurrent.thread

/// 注意：必须是 FragmentActivity（local_auth 的 BiometricPrompt 依赖它）。
/// AudioServiceFragmentActivity 同时负责共享 engine 的缓存与生命周期。
class MainActivity : AudioServiceFragmentActivity() {
    private val channelName = "cloudreve/downloads"
    private val uploadFgChannelName = "cloudreve/upload_fg"
    private val downloadFgChannelName = "cloudreve/download_fg"
    private val notificationPermReqCode = 2001
    private val storagePermReqCode = 2002

    /// 等待存储权限授权结果的操作
    private val awaitingStorage = mutableListOf<(Boolean) -> Unit>()

    override fun onCreate(savedInstanceState: Bundle?) {
        // 手机锁定竖屏；平板（最小宽度 ≥ 600dp）跟随系统旋转
        if (resources.configuration.smallestScreenWidthDp < 600) {
            requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_PORTRAIT
        }
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "saveToDownloads" -> {
                        val fileName = call.argument<String>("fileName") ?: ""
                        val sourcePath = call.argument<String>("sourcePath") ?: ""
                        // Android 9 及以下写公共目录需要运行时权限
                        withStoragePermission(Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) { granted ->
                            if (!granted) {
                                result.error("SAVE_FAILED", "没有存储权限", null)
                            } else {
                                // 大文件复制耗时，不能占用界面线程
                                thread {
                                    try {
                                        val saved = saveToDownloads(fileName, sourcePath)
                                        runOnUiThread { result.success(saved) }
                                    } catch (e: Exception) {
                                        runOnUiThread {
                                            result.error("SAVE_FAILED", e.message ?: "保存失败", null)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    "ensureAppDownloadDir" -> {
                        // 未授权时由 ensureAppDownloadDir 返回 needPermission
                        withStoragePermission(Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
                            try {
                                result.success(ensureAppDownloadDir())
                            } catch (e: Exception) {
                                result.error("ENSURE_FAILED", e.message ?: "创建目录失败", null)
                            }
                        }
                    }
                    "openFile" -> {
                        try {
                            openFile(call.argument<String>("path") ?: "")
                            result.success(null)
                        } catch (e: Exception) {
                            // 没有可打开该类型的应用（ActivityNotFoundException）等
                            result.error("OPEN_FAILED", e.message, null)
                        }
                    }
                    "setSecure" -> {
                        val secure = call.arguments as Boolean
                        // Android 13+ permite seguir haciendo capturas de pantalla
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            setRecentsScreenshotEnabled(!secure)
                        } else if (secure) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        }
                        result.success(null)
                    }
                    "openAllFilesAccess" -> {
                        openAllFilesAccess()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        // 后台上传前台服务：由 Dart 侧在任务开始 / 更新 / 结束时分发
        val uploadFg = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, uploadFgChannelName)
        UploadForegroundService.onAction = { uploadFg.invokeMethod(it, null) }
        uploadFg.setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> {
                        ensureNotificationPermission()
                        val count = call.argument<Int>("count") ?: 1
                        val file = call.argument<String>("file") ?: ""
                        UploadForegroundService.start(this, count, file)
                        result.success(null)
                    }
                    "update" -> {
                        val count = call.argument<Int>("count") ?: 1
                        val file = call.argument<String>("file") ?: ""
                        val percent = call.argument<Int>("percent") ?: 0
                        UploadForegroundService.update(this, count, file, percent)
                        result.success(null)
                    }
                    "stop" -> {
                        UploadForegroundService.stop(this)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        // 后台下载前台服务：由 Dart 侧在任务开始 / 更新 / 结束时分发
        val downloadFg = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, downloadFgChannelName)
        DownloadForegroundService.onAction = { downloadFg.invokeMethod(it, null) }
        downloadFg.setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> {
                        ensureNotificationPermission()
                        val count = call.argument<Int>("count") ?: 1
                        val file = call.argument<String>("file") ?: ""
                        DownloadForegroundService.start(this, count, file)
                        result.success(null)
                    }
                    "update" -> {
                        val count = call.argument<Int>("count") ?: 1
                        val file = call.argument<String>("file") ?: ""
                        val percent = call.argument<Int>("percent") ?: 0
                        DownloadForegroundService.update(this, count, file, percent)
                        result.success(null)
                    }
                    "stop" -> {
                        DownloadForegroundService.stop(this)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /// 将已下载的临时文件写入系统公共 Download 目录
    private fun saveToDownloads(fileName: String, sourcePath: String): Map<String, String> {
        val source = File(sourcePath)
        if (!source.exists()) throw Exception("源文件不存在")
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            // Android 10+（分区存储）：通过 MediaStore 写入公共下载目录
            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, fileName)
                put(MediaStore.MediaColumns.MIME_TYPE, mimeTypeOf(fileName))
                put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
            }
            val uri = contentResolver.insert(
                MediaStore.Downloads.EXTERNAL_CONTENT_URI, values
            ) ?: throw Exception("无法在下载目录创建文件")
            try {
                contentResolver.openOutputStream(uri)?.use { out ->
                    source.inputStream().use { it.copyTo(out) }
                } ?: throw Exception("无法写入文件")
            } catch (e: Exception) {
                // 不在下载目录留下残缺文件
                contentResolver.delete(uri, null, null)
                throw e
            }
            source.delete()
            // 同名时 MediaStore 会自动改名，取实际名称
            val name = contentResolver.query(
                uri, arrayOf(MediaStore.MediaColumns.DISPLAY_NAME), null, null, null
            )?.use { if (it.moveToFirst()) it.getString(0) else null } ?: fileName
            mapOf("path" to "${Environment.DIRECTORY_DOWNLOADS}/$name", "uri" to uri.toString())
        } else {
            // Android 9 及以下：直接写入公共下载目录
            val dir = Environment.getExternalStoragePublicDirectory(
                Environment.DIRECTORY_DOWNLOADS
            )
            if (!dir.exists()) dir.mkdirs()
            // 同名时自动编号，不覆盖已有文件；createNewFile 原子占位，并发保存也不撞名
            val safe = fileName.replace('/', '_')
            val dot = safe.lastIndexOf('.')
            val cut = if (dot > 0) dot else safe.length
            var dest = File(dir, safe)
            var i = 1
            while (!dest.createNewFile()) {
                dest = File(dir, "${safe.substring(0, cut)} (${i++})${safe.substring(cut)}")
            }
            try {
                source.copyTo(dest, overwrite = true)
            } catch (e: Exception) {
                dest.delete()
                throw e
            }
            source.delete()
            mapOf("path" to dest.absolutePath)
        }
    }

    /// 需要时先申请存储权限，再执行 [action]（参数为是否已授权）
    private fun withStoragePermission(needed: Boolean, action: (Boolean) -> Unit) {
        val permission = android.Manifest.permission.WRITE_EXTERNAL_STORAGE
        if (!needed || checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED) {
            action(true)
            return
        }
        awaitingStorage.add(action)
        // 已有申请进行中时只排队
        if (awaitingStorage.size == 1) {
            requestPermissions(arrayOf(permission), storagePermReqCode)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != storagePermReqCode) return
        val granted = grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED
        val actions = awaitingStorage.toList()
        awaitingStorage.clear()
        actions.forEach { it(granted) }
    }

    /// 用系统中的其他应用打开文件（可写：修改由 Dart 侧传回云端）
    private fun openFile(path: String) {
        val uri: Uri
        val mime: String
        if (path.startsWith("content://")) {
            uri = Uri.parse(path)
            // 文件已被删除时在此抛出，而不是让外部应用打开空内容
            contentResolver.openFileDescriptor(uri, "r")?.close()
            mime = contentResolver.getType(uri) ?: "application/octet-stream"
        } else {
            val file = File(path)
            if (!file.isFile) throw Exception("文件不存在")
            uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
            mime = mimeTypeOf(file.name)
        }
        startActivity(
            Intent(Intent.ACTION_VIEW)
                // 未知类型用 */*，让用户自行选择应用
                .setDataAndType(uri, if (mime == "application/octet-stream") "*/*" else mime)
                .addFlags(
                    Intent.FLAG_GRANT_READ_URI_PERMISSION or
                        Intent.FLAG_GRANT_WRITE_URI_PERMISSION
                )
        )
    }

    /// 创建应用专属下载目录 /storage/emulated/0/cloudreve
    private fun ensureAppDownloadDir(): Map<String, Any> {
        val root = Environment.getExternalStorageDirectory()
            ?: throw Exception("无法访问外部存储")
        val folder = File(root, "cloudreve")
        // Android 11+ 需「所有文件访问」权限才能写入公共存储根目录
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            if (!Environment.isExternalStorageManager()) {
                return mapOf("ok" to false, "needPermission" to true)
            }
        }
        return try {
            if (!folder.exists() && !folder.mkdirs()) {
                mapOf("ok" to false, "needPermission" to true)
            } else {
                // 验证目录可写
                val probe = File(folder, ".probe")
                probe.createNewFile()
                probe.delete()
                mapOf("ok" to true, "path" to folder.absolutePath)
            }
        } catch (e: Exception) {
            mapOf("ok" to false, "needPermission" to true)
        }
    }

    /// 打开「所有文件访问」授权页（Android 11+）
    private fun openAllFilesAccess() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return
        if (Environment.isExternalStorageManager()) return
        try {
            val intent = Intent(
                Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION,
                Uri.parse("package:$packageName")
            )
            startActivity(intent)
        } catch (e: Exception) {
            try {
                startActivity(Intent(Settings.ACTION_MANAGE_ALL_FILES_ACCESS_PERMISSION))
            } catch (_: Exception) {
                // 设备不支持该设置页，忽略
            }
        }
    }

    /// Android 13+ 请求通知权限（仅上传开始时请求一次；拒绝不影响前台服务运行）
    private fun ensureNotificationPermission() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS)
                != PackageManager.PERMISSION_GRANTED
        ) {
            requestPermissions(
                arrayOf(android.Manifest.permission.POST_NOTIFICATIONS),
                notificationPermReqCode
            )
        }
    }

    private fun mimeTypeOf(name: String): String {
        val ext = name.substringAfterLast('.', "").lowercase()
        return when (ext) {
            "jpg", "jpeg" -> "image/jpeg"
            "png" -> "image/png"
            "gif" -> "image/gif"
            "webp" -> "image/webp"
            "bmp" -> "image/bmp"
            "mp4" -> "video/mp4"
            "mkv" -> "video/x-matroska"
            "mov" -> "video/quicktime"
            "mp3" -> "audio/mpeg"
            "wav" -> "audio/wav"
            "flac" -> "audio/flac"
            "aac" -> "audio/aac"
            "pdf" -> "application/pdf"
            "doc" -> "application/msword"
            "docx" -> "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
            "xls" -> "application/vnd.ms-excel"
            "xlsx" -> "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
            "ppt" -> "application/vnd.ms-powerpoint"
            "pptx" -> "application/vnd.openxmlformats-officedocument.presentationml.presentation"
            "txt" -> "text/plain"
            "md" -> "text/markdown"
            "zip" -> "application/zip"
            "rar" -> "application/vnd.rar"
            "7z" -> "application/x-7z-compressed"
            "apk" -> "application/vnd.android.package-archive"
            else -> MimeTypeMap.getSingleton().getMimeTypeFromExtension(ext)
                ?: "application/octet-stream"
        }
    }
}
