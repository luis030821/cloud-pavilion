package com.cloudpavilion.app

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.provider.OpenableColumns
import android.widget.Toast
import java.io.File
import java.util.UUID
import kotlin.concurrent.thread

/// 接收其他应用「分享」的文件：复制到 files/shared/<id>/<文件名> 后打开主界面，
/// 由 Dart 侧选择目标目录并上传（见 SharedFiles.dart）
class ShareActivity : Activity() {
    override fun attachBaseContext(newBase: Context) {
        super.attachBaseContext(newBase.withAppLocale())
    }

    @Suppress("DEPRECATION")
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val uris: List<Uri> = if (intent.action == Intent.ACTION_SEND_MULTIPLE) {
            intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM).orEmpty()
        } else {
            listOfNotNull(intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM))
        }
        Toast.makeText(this, R.string.share_preparing, Toast.LENGTH_SHORT).show()
        // 复制期间本页不能关闭：URI 读取授权随它一起失效
        thread {
            val failed = uris.count { !copy(it) } + if (uris.isEmpty()) 1 else 0
            runOnUiThread {
                if (failed > 0) {
                    Toast.makeText(
                        this, getString(R.string.share_failed, failed), Toast.LENGTH_LONG
                    ).show()
                }
                if (failed < uris.size) {
                    startActivity(packageManager.getLaunchIntentForPackage(packageName))
                }
                finish()
            }
        }
    }

    private fun copy(uri: Uri): Boolean {
        // 只接受其他应用的 content URI：file:// 或本应用的 provider 会读到私有文件
        if (uri.scheme != "content" || uri.authority?.substringAfterLast('@')?.startsWith(packageName) != false) {
            return false
        }
        val id = UUID.randomUUID().toString()
        val temp = File(filesDir, "shared_tmp/$id")
        return try {
            temp.mkdirs()
            contentResolver.openInputStream(uri)!!.use { input ->
                File(temp, nameOf(uri)).outputStream().use { input.copyTo(it) }
            }
            // 复制完整后才移入 shared/，Dart 侧不会看到半截文件
            File(filesDir, "shared").mkdirs()
            temp.renameTo(File(filesDir, "shared/$id"))
        } catch (e: Exception) {
            false
        } finally {
            temp.deleteRecursively()
        }
    }

    private fun nameOf(uri: Uri): String {
        val name = contentResolver.query(
            uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null
        )?.use { if (it.moveToFirst()) it.getString(0) else null } ?: uri.lastPathSegment
        // 名称来自外部应用：去除路径分隔符，避免写到目录之外
        val safe = name?.substringAfterLast('/')?.trim()
        return if (safe.isNullOrEmpty() || safe == "." || safe == "..") "file" else safe
    }
}
