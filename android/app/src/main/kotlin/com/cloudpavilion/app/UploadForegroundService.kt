package com.cloudpavilion.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat

/**
 * 后台上传前台服务：有上传任务进行时启动，常驻通知栏并持有部分 Wakelock，
 * 防止系统在 App 退到后台 / Doze 时杀掉进程导致上传中断。
 * 所有上传结束后由 Dart 侧通知停止（stop 命令）。
 */
class UploadForegroundService : Service() {

    companion object {
        const val CHANNEL_ID = "cloudreve_upload"
        const val NOTIFICATION_ID = 1001
        const val ACTION_START = "ACTION_START"
        const val ACTION_UPDATE = "ACTION_UPDATE"
        const val ACTION_STOP = "ACTION_STOP"
        const val ACTION_PAUSE = "ACTION_PAUSE"
        const val ACTION_CANCEL = "ACTION_CANCEL"

        /// 通知按钮回调（"pause" / "cancel"），由 MainActivity 转给 Dart 侧
        var onAction: ((String) -> Unit)? = null
        const val EXTRA_COUNT = "count"
        const val EXTRA_FILE = "file"
        const val EXTRA_PERCENT = "percent"

        /// 记录服务是否已进入前台运行（跨多次 channel 调用协调 start/update）
        @Volatile
        private var running = false

        fun start(context: Context, count: Int, file: String) {
            val i = Intent(context, UploadForegroundService::class.java)
                .setAction(ACTION_START)
                .putExtra(EXTRA_COUNT, count)
                .putExtra(EXTRA_FILE, file)
            ContextCompat.startForegroundService(context, i)
        }

        fun update(context: Context, count: Int, file: String, percent: Int) {
            if (!running) return
            val i = Intent(context, UploadForegroundService::class.java)
                .setAction(ACTION_UPDATE)
                .putExtra(EXTRA_COUNT, count)
                .putExtra(EXTRA_FILE, file)
                .putExtra(EXTRA_PERCENT, percent)
            ContextCompat.startForegroundService(context, i)
        }

        fun stop(context: Context) {
            if (!running) return
            val i = Intent(context, UploadForegroundService::class.java)
                .setAction(ACTION_STOP)
            ContextCompat.startForegroundService(context, i)
        }
    }

    private var wakeLock: PowerManager.WakeLock? = null

    override fun onCreate() {
        super.onCreate()
        createChannel()
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        wakeLock = pm.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "cloudpavilion:upload"
        ).apply { setReferenceCounted(false) }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_START -> {
                if (!running) {
                    running = true
                    wakeLock?.acquire(6 * 60 * 60 * 1000L) // 最长 6h，防误持锁
                    try {
                        startForeground(NOTIFICATION_ID, buildNotification(intent))
                    } catch (e: IllegalStateException) {
                        // Android 15：当天的 dataSync 时长已用完，放弃保活而不是崩溃
                        shutdown()
                    }
                } else {
                    updateNotification(intent)
                }
            }
            ACTION_UPDATE -> if (running) {
                updateNotification(intent)
            }
            ACTION_STOP -> shutdown()
            ACTION_PAUSE -> onAction?.invoke("pause")
            ACTION_CANCEL -> onAction?.invoke("cancel")
        }
        return Service.START_NOT_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null

    /// Android 15+：dataSync 前台服务 24h 内累计满 6h 时回调，不立即停止会崩溃
    override fun onTimeout(startId: Int, fgsType: Int) = shutdown()

    private fun shutdown() {
        running = false
        wakeLock?.let { if (it.isHeld) it.release() }
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    override fun attachBaseContext(newBase: Context) {
        super.attachBaseContext(newBase.withAppLocale())
    }

    override fun onDestroy() {
        wakeLock?.let { if (it.isHeld) it.release() }
        running = false
        super.onDestroy()
    }

    private fun createChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java)
        val channel = NotificationChannel(
            CHANNEL_ID,
            getString(R.string.upload_channel),
            NotificationManager.IMPORTANCE_LOW // 低优先级：常驻通知不打扰
        ).apply { setShowBadge(false) }
        manager.createNotificationChannel(channel)
    }

    private fun updateNotification(intent: Intent) {
        val manager = getSystemService(NotificationManager::class.java)
        manager.notify(NOTIFICATION_ID, buildNotification(intent))
    }

    private fun actionIntent(action: String): PendingIntent = PendingIntent.getService(
        this, 0,
        Intent(this, UploadForegroundService::class.java).setAction(action),
        PendingIntent.FLAG_IMMUTABLE
    )

    private fun buildNotification(intent: Intent): Notification {
        val count = intent.getIntExtra(EXTRA_COUNT, 1)
        val file = intent.getStringExtra(EXTRA_FILE) ?: ""
        val percent = intent.getIntExtra(EXTRA_PERCENT, 0)

        val contentIntent = PendingIntent.getActivity(
            this, 0,
            Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE
        )
        val text = if (file.isEmpty()) getString(R.string.upload_running, count)
            else getString(R.string.transfer_progress, count, percent, file)
        // 未授予通知权限（Android 13+）时不显示进度，但前台服务仍保持进程
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.stat_sys_upload)
            .setContentTitle(getString(R.string.upload_title))
            .setContentText(text)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(contentIntent)
            .addAction(0, getString(R.string.transfer_pause), actionIntent(ACTION_PAUSE))
            .addAction(0, getString(R.string.transfer_cancel), actionIntent(ACTION_CANCEL))
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .build()
    }
}