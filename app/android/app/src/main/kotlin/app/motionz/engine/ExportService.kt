package app.motionz.engine

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat

/**
 * Keeps the process in the foreground while an export runs (the export itself is a Rust thread
 * in this process), with a progress notification and a Cancel action.
 */
class ExportService : Service() {

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_CANCEL -> ExportPlugin.cancelFromNotification(this)
            else -> {
                val title = intent?.getStringExtra(EXTRA_TITLE) ?: "Exporting"
                val type = if (Build.VERSION.SDK_INT >= 29) ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC else 0
                ServiceCompat.startForeground(this, NOTIFICATION, build(this, title, 0, 0, ""), type)
                watch()
            }
        }
        return START_NOT_STICKY
    }

    private val handler = android.os.Handler(android.os.Looper.getMainLooper())

    /**
     * The app normally stops this service when the export ends. If its Flutter engine is gone
     * (the task was swiped away while the process lived on), nobody would: the service checks
     * the engine itself and stops once the job is over.
     */
    private fun watch() {
        handler.removeCallbacksAndMessages(null)
        handler.postDelayed(object : Runnable {
            override fun run() {
                if (ExportBridge.nativeExportRunning()) {
                    handler.postDelayed(this, 2000)
                } else {
                    stop(this@ExportService, null)
                }
            }
        }, 2000)
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        super.onDestroy()
    }

    companion object {
        private const val CHANNEL = "export"
        private const val NOTIFICATION = 1
        private const val ACTION_CANCEL = "app.motionz.export.CANCEL"
        private const val EXTRA_TITLE = "title"
        private var title = "Exporting"

        private fun channel(context: Context) {
            if (Build.VERSION.SDK_INT >= 26) {
                val nm = context.getSystemService(NotificationManager::class.java)
                nm.createNotificationChannel(
                    NotificationChannel(CHANNEL, "Exports", NotificationManager.IMPORTANCE_LOW)
                )
            }
        }

        private fun build(context: Context, title: String, done: Int, total: Int, text: String): Notification {
            channel(context)
            val cancel = PendingIntent.getService(
                context,
                0,
                Intent(context, ExportService::class.java).setAction(ACTION_CANCEL),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
            val open = context.packageManager.getLaunchIntentForPackage(context.packageName)?.let {
                PendingIntent.getActivity(context, 1, it, PendingIntent.FLAG_IMMUTABLE)
            }
            return NotificationCompat.Builder(context, CHANNEL)
                .setSmallIcon(android.R.drawable.stat_sys_upload)
                .setContentTitle(title)
                .setContentText(text)
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                .setProgress(total, done, total == 0)
                .setContentIntent(open)
                .addAction(0, "Cancel", cancel)
                .build()
        }

        fun start(context: Context, title: String) {
            this.title = title
            val i = Intent(context, ExportService::class.java).putExtra(EXTRA_TITLE, title)
            ContextCompat.startForegroundService(context, i)
        }

        fun progress(context: Context, done: Int, total: Int, text: String) {
            if (Build.VERSION.SDK_INT >= 33 &&
                ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) !=
                PackageManager.PERMISSION_GRANTED
            ) return
            NotificationManagerCompat.from(context).notify(NOTIFICATION, build(context, title, done, total, text))
        }

        /** Ends the foreground service; with `text`, leaves a finished notification behind. */
        fun stop(context: Context, text: String?) {
            context.stopService(Intent(context, ExportService::class.java))
            val nm = NotificationManagerCompat.from(context)
            nm.cancel(NOTIFICATION)
            if (text != null && (Build.VERSION.SDK_INT < 33 ||
                    ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) ==
                    PackageManager.PERMISSION_GRANTED)
            ) {
                channel(context)
                val done = NotificationCompat.Builder(context, CHANNEL)
                    .setSmallIcon(android.R.drawable.stat_sys_upload_done)
                    .setContentTitle(text)
                    .setAutoCancel(true)
                    .build()
                nm.notify(NOTIFICATION + 1, done)
            }
        }
    }
}
