package app.motionz.engine

import android.app.Activity
import android.content.ActivityNotFoundException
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
 * with a path for files that arrive while the app runs. `pickPackage` opens the system document
 * picker limited to the types a `.mzp` arrives as and returns the copied file's path, or null
 * when the user backs out (ADR-0022).
 */
class IncomingFiles(
    private val activity: Activity,
    messenger: BinaryMessenger,
    launchFileHandled: Boolean = false,
) :
    MethodChannel.MethodCallHandler {

    private val channel = MethodChannel(messenger, "motionz/incoming").also { it.setMethodCallHandler(this) }
    /** The launch file, copied off the UI thread: a package with video can be hundreds of MB. */
    private val initial = java.util.concurrent.FutureTask {
        if (launchFileHandled) null else copy(activity.intent)
    }.also { Thread(it).start() }
    private var initialTaken = false
    private var picking: MethodChannel.Result? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "initial" -> {
                val first = !initialTaken
                initialTaken = true
                Thread {
                    val path = if (first) initial.get() else null
                    activity.runOnUiThread { result.success(path) }
                }.start()
            }
            "pickPackage" -> pick(result)
            else -> result.notImplemented()
        }
    }

    fun onNewIntent(intent: Intent) {
        Thread {
            copy(intent)?.let { path -> activity.runOnUiThread { channel.invokeMethod("file", path) } }
        }.start()
    }

    private fun pick(result: MethodChannel.Result) {
        if (picking != null) {
            result.error("busy", "the file picker is already open", null)
            return
        }
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
            putExtra(Intent.EXTRA_MIME_TYPES, PACKAGE_TYPES)
        }
        try {
            picking = result
            @Suppress("DEPRECATION")
            activity.startActivityForResult(intent, PICK_REQUEST)
        } catch (e: ActivityNotFoundException) {
            picking = null
            result.error("no_picker", e.message, null)
        }
    }

    /** Takes the picker's answer; false for results that belong to someone else. */
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != PICK_REQUEST) return false
        val result = picking ?: return true
        picking = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(null)
            return true
        }
        // Copying a large package must not block the UI thread. A failed copy is an error, not
        // the user backing out.
        Thread {
            val path = copy(uri)
            activity.runOnUiThread {
                if (path != null) result.success(path)
                else result.error("copy", "the file could not be read", null)
            }
        }.start()
        return true
    }

    private fun copy(intent: Intent?): String? {
        val uri: Uri = when (intent?.action) {
            Intent.ACTION_VIEW -> intent.data
            Intent.ACTION_SEND -> @Suppress("DEPRECATION") intent.getParcelableExtra(Intent.EXTRA_STREAM)
            else -> null
        } ?: return null
        return copy(uri)
    }

    private fun copy(uri: Uri): String? {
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

    private companion object {
        const val PICK_REQUEST = 0x6d7a

        /** What a `.mzp` is labelled as by files apps, downloads and messengers. */
        val PACKAGE_TYPES = arrayOf("application/x-motionz", "application/octet-stream", "application/zip")
    }
}
