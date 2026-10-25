package app.motionz.engine

import android.app.Activity
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.media.MediaCodecInfo
import android.media.MediaCodecList
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.core.content.FileProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Export support for Dart (ADR-0017).
 *
 * Channel `motionz/export`:
 * - `encoders` → `[{mime, name, hardware, maxWidth, maxHeight, maxFps1080, tenBit}]`
 * - `startService {title}` / `progress {done, total, text}` / `stopService {text?}`: the
 *   foreground service that keeps a long export alive with a progress notification
 * - `save {path, mime, name}` → content URI string: into the shared Movies, Pictures or Music
 *   collection (Android 10+), or through the system "save as" picker on older versions
 * - `share {path, mime}`: the system share sheet
 * Calls Dart `cancel` when the notification's Cancel is tapped.
 */
class ExportPlugin(private val activity: Activity, messenger: BinaryMessenger) :
    MethodChannel.MethodCallHandler {

    private val channel = MethodChannel(messenger, "motionz/export").also { it.setMethodCallHandler(this) }
    private var pendingSave: Pair<File, MethodChannel.Result>? = null

    init {
        instance = this
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "encoders" -> result.success(encoders())
                "startService" -> {
                    if (Build.VERSION.SDK_INT >= 33 && activity.checkSelfPermission(
                            android.Manifest.permission.POST_NOTIFICATIONS
                        ) != android.content.pm.PackageManager.PERMISSION_GRANTED
                    ) {
                        activity.requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), 4712)
                    }
                    ExportService.start(activity, call.argument<String>("title") ?: "Exporting")
                    result.success(null)
                }
                "progress" -> {
                    ExportService.progress(
                        activity,
                        call.argument<Int>("done") ?: 0,
                        call.argument<Int>("total") ?: 0,
                        call.argument<String>("text") ?: "",
                    )
                    result.success(null)
                }
                "stopService" -> {
                    ExportService.stop(activity, call.argument<String>("text"))
                    result.success(null)
                }
                "save" -> save(
                    File(call.argument<String>("path")!!),
                    call.argument<String>("mime")!!,
                    call.argument<String>("name")!!,
                    result,
                )
                "share" -> {
                    share(File(call.argument<String>("path")!!), call.argument<String>("mime")!!)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("export", e.message, null)
        }
    }

    private fun encoders(): List<Map<String, Any>> {
        val wanted = setOf(
            "video/avc", "video/hevc", "video/x-vnd.on2.vp9", "video/av01",
            "audio/mp4a-latm", "audio/opus",
        )
        val out = mutableListOf<Map<String, Any>>()
        for (info in MediaCodecList(MediaCodecList.REGULAR_CODECS).codecInfos) {
            if (!info.isEncoder) continue
            for (mime in info.supportedTypes) {
                if (mime.lowercase() !in wanted) continue
                // Some vendors' codecs throw here; skip that one rather than lose the list.
                val caps = runCatching { info.getCapabilitiesForType(mime) }.getOrNull() ?: continue
                val video = caps.videoCapabilities
                val tenBit = mime.equals("video/hevc", true) && caps.profileLevels.any {
                    it.profile == MediaCodecInfo.CodecProfileLevel.HEVCProfileMain10
                }
                val fps1080 = video?.let {
                    if (it.isSizeSupported(1920, 1080)) it.getSupportedFrameRatesFor(1920, 1080).upper else 0.0
                } ?: 0.0
                out += mapOf(
                    "mime" to mime.lowercase(),
                    "name" to info.name,
                    "hardware" to isHardware(info),
                    "maxWidth" to (video?.supportedWidths?.upper ?: 0),
                    "maxHeight" to (video?.supportedHeights?.upper ?: 0),
                    "maxFps1080" to fps1080,
                    "tenBit" to tenBit,
                )
            }
        }
        return out
    }

    private fun isHardware(info: MediaCodecInfo): Boolean =
        if (Build.VERSION.SDK_INT >= 29) info.isHardwareAccelerated
        else !(info.name.startsWith("OMX.google.") || info.name.startsWith("c2.android."))

    private fun save(file: File, mime: String, name: String, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= 29) {
            val (collection, dir) = when {
                mime.startsWith("video/") -> MediaStore.Video.Media.EXTERNAL_CONTENT_URI to Environment.DIRECTORY_MOVIES
                mime.startsWith("image/") -> MediaStore.Images.Media.EXTERNAL_CONTENT_URI to Environment.DIRECTORY_PICTURES
                mime.startsWith("audio/") -> MediaStore.Audio.Media.EXTERNAL_CONTENT_URI to Environment.DIRECTORY_MUSIC
                else -> MediaStore.Downloads.EXTERNAL_CONTENT_URI to Environment.DIRECTORY_DOWNLOADS
            }
            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, name)
                put(MediaStore.MediaColumns.MIME_TYPE, mime)
                put(MediaStore.MediaColumns.RELATIVE_PATH, "$dir/motionZ")
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
            val resolver = activity.contentResolver
            val uri = resolver.insert(collection, values) ?: throw IllegalStateException("MediaStore refused the file")
            // A 4K export is hundreds of MB: copy off the UI thread, and never leave a hidden
            // pending entry behind when the copy fails.
            Thread {
                try {
                    resolver.openOutputStream(uri)!!.use { out -> file.inputStream().use { it.copyTo(out) } }
                    values.clear()
                    values.put(MediaStore.MediaColumns.IS_PENDING, 0)
                    resolver.update(uri, values, null, null)
                    activity.runOnUiThread { result.success(uri.toString()) }
                } catch (e: Exception) {
                    runCatching { resolver.delete(uri, null, null) }
                    activity.runOnUiThread { result.error("save", e.message, null) }
                }
            }.start()
        } else {
            // No shared-storage write without a permission before Android 10: let the user pick.
            // One picker at a time: a second save would orphan the first one's answer.
            if (pendingSave != null) {
                result.error("busy", "a save is already waiting for its location", null)
                return
            }
            pendingSave = file to result
            val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = mime
                putExtra(Intent.EXTRA_TITLE, name)
            }
            activity.startActivityForResult(intent, SAVE_REQUEST)
        }
    }

    /** Forwarded from the activity. */
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != SAVE_REQUEST) return false
        val (file, result) = pendingSave ?: return true
        pendingSave = null
        val uri: Uri? = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(null)
            return true
        }
        Thread {
            try {
                activity.contentResolver.openOutputStream(uri)!!.use { out -> file.inputStream().use { it.copyTo(out) } }
                activity.runOnUiThread { result.success(uri.toString()) }
            } catch (e: Exception) {
                activity.runOnUiThread { result.error("save", e.message, null) }
            }
        }.start()
        return true
    }

    private fun share(file: File, mime: String) {
        val uri = FileProvider.getUriForFile(activity, "${activity.packageName}.files", file)
        val send = Intent(Intent.ACTION_SEND).apply {
            type = mime
            putExtra(Intent.EXTRA_STREAM, uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        activity.startActivity(Intent.createChooser(send, null))
    }

    fun requestCancel() {
        activity.runOnUiThread { channel.invokeMethod("cancel", null) }
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        if (instance === this) instance = null
    }

    companion object {
        private const val SAVE_REQUEST = 4711

        @Volatile
        var instance: ExportPlugin? = null

        fun cancelFromNotification(@Suppress("UNUSED_PARAMETER") context: Context) {
            // Straight to the engine: the Flutter side may be gone.
            ExportBridge.nativeCancel()
            instance?.requestCancel()
        }
    }
}
