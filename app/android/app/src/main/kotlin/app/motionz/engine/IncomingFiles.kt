package app.motionz.engine

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.provider.OpenableColumns
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Files other apps hand over ("Open with", "Share to"), copied into `cache/incoming/` so the
 * engine can read them.
 *
 * Channel `motionz/incoming`: `initial` → the launch file's path (once); calls Dart `file`
 * with a path for files that arrive while the app runs.
 */
class IncomingFiles(private val activity: Activity, messenger: BinaryMessenger) :
    MethodChannel.MethodCallHandler {

    private val channel = MethodChannel(messenger, "motionz/incoming").also { it.setMethodCallHandler(this) }
    private var initial: String? = copy(activity.intent)

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "initial" -> {
                result.success(initial)
                initial = null
            }
            else -> result.notImplemented()
        }
    }

    fun onNewIntent(intent: Intent) {
        copy(intent)?.let { channel.invokeMethod("file", it) }
    }

    private fun copy(intent: Intent?): String? {
        val uri: Uri = when (intent?.action) {
            Intent.ACTION_VIEW -> intent.data
            Intent.ACTION_SEND -> @Suppress("DEPRECATION") intent.getParcelableExtra(Intent.EXTRA_STREAM)
            else -> null
        } ?: return null
        return try {
            val dir = File(activity.cacheDir, "incoming").apply { mkdirs() }
            val out = File(dir, "${System.currentTimeMillis()}-${name(uri)}")
            activity.contentResolver.openInputStream(uri)!!.use { input ->
                out.outputStream().use { input.copyTo(it) }
            }
            out.absolutePath
        } catch (e: Exception) {
            null
        }
    }

    private fun name(uri: Uri): String {
        activity.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use {
            if (it.moveToFirst()) {
                val n = it.getString(0)
                if (!n.isNullOrBlank()) return n.replace(Regex("[^A-Za-z0-9._-]"), "_")
            }
        }
        return "package.mzp"
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
    }
}
