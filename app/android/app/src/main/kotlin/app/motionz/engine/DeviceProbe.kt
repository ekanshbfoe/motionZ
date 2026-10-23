package app.motionz.engine

import android.app.ActivityManager
import android.content.ComponentCallbacks2
import android.content.Context
import android.media.MediaCodecInfo
import android.media.MediaCodecList
import android.os.Build
import android.os.PowerManager
import android.view.WindowManager
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

/**
 * Collects static device facts for the quality policy (PLAN.md §2.1) and forwards thermal and
 * memory-pressure changes. GPU facts are added by the engine once its GL context exists.
 */
object DeviceProbe {
    fun profileJson(context: Context): String {
        val am = context.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        val mem = ActivityManager.MemoryInfo().also { am.getMemoryInfo(it) }
        val freqs = cpuMaxFrequenciesMhz()
        val maxMhz = freqs.maxOrNull() ?: 0
        val bigCores = if (maxMhz == 0) Runtime.getRuntime().availableProcessors() else freqs.count { it >= maxMhz * 0.9 }
        @Suppress("DEPRECATION")
        val display = (context.getSystemService(Context.WINDOW_SERVICE) as WindowManager).defaultDisplay
        val perfClass = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) Build.VERSION.MEDIA_PERFORMANCE_CLASS else 0
        return JSONObject()
            .put("sdk", Build.VERSION.SDK_INT)
            .put("total_ram_mb", (mem.totalMem / (1024 * 1024)).toInt())
            .put("low_ram", am.isLowRamDevice)
            .put("memory_class_mb", am.largeMemoryClass)
            .put(
                "cpu",
                JSONObject()
                    .put("cores", Runtime.getRuntime().availableProcessors())
                    .put("big_cores", bigCores)
                    .put("max_mhz", maxMhz),
            )
            .put("gpu", JSONObject().put("renderer", "").put("max_texture_size", 0).put("half_float_targets", false).put("max_samples", 0))
            .put("codecs", codecs())
            .put("media_performance_class", perfClass)
            .put("display_hz", display.refreshRate.toDouble())
            .put("benchmark", JSONObject())
            .toString()
    }

    private fun cpuMaxFrequenciesMhz(): List<Int> =
        (File("/sys/devices/system/cpu").listFiles { f -> f.name.matches(Regex("cpu[0-9]+")) } ?: emptyArray())
            .mapNotNull { cpu ->
                runCatching { File(cpu, "cpufreq/cpuinfo_max_freq").readText().trim().toInt() / 1000 }.getOrNull()
            }

    private fun codecs(): JSONArray {
        val out = JSONArray()
        for (info in MediaCodecList(MediaCodecList.REGULAR_CODECS).codecInfos) {
            for (type in info.supportedTypes) {
                if (!type.startsWith("video/")) continue
                val caps = runCatching { info.getCapabilitiesForType(type) }.getOrNull() ?: continue
                val video = caps.videoCapabilities ?: continue
                out.put(
                    JSONObject()
                        .put("mime", type)
                        .put("encoder", info.isEncoder)
                        .put("hardware", isHardware(info))
                        .put("max_width", video.supportedWidths.upper)
                        .put("max_height", video.supportedHeights.upper)
                        .put("max_instances", caps.maxSupportedInstances),
                )
            }
        }
        return out
    }

    private fun isHardware(info: MediaCodecInfo): Boolean =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            info.isHardwareAccelerated
        } else {
            val n = info.name.lowercase()
            !(n.startsWith("omx.google.") || n.startsWith("c2.android.") || n.contains(".sw."))
        }

    /** Sends the profile now and forwards thermal status changes (API 29+). */
    fun start(context: Context) {
        PerfBridge.nativeSetDeviceProfile(profileJson(context))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val pm = context.getSystemService(Context.POWER_SERVICE) as PowerManager
            PerfBridge.nativeSetThermal(pm.currentThermalStatus)
            pm.addThermalStatusListener { PerfBridge.nativeSetThermal(it) }
        }
    }

    /** Maps `onTrimMemory` levels onto the engine's memory pressure. */
    fun onTrimMemory(level: Int) {
        @Suppress("DEPRECATION")
        val pressure = when {
            level >= ComponentCallbacks2.TRIM_MEMORY_RUNNING_CRITICAL && level < ComponentCallbacks2.TRIM_MEMORY_UI_HIDDEN -> 2
            level >= ComponentCallbacks2.TRIM_MEMORY_COMPLETE -> 2
            level >= ComponentCallbacks2.TRIM_MEMORY_RUNNING_LOW -> 1
            else -> 0
        }
        PerfBridge.nativeSetMemoryPressure(pressure)
    }
}
