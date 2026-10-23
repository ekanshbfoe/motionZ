package app.motionz.engine

/** JNI entry points that feed device facts and live conditions to the engine's quality policy. */
object PerfBridge {
    init {
        System.loadLibrary("mz_ffi")
    }

    /** A [DeviceProbe] JSON document (see engine `mz-perf::DeviceProfile`). */
    @JvmStatic external fun nativeSetDeviceProfile(json: String)

    /** 0 none, 1 light, 2 moderate, 3 severe, 4 critical (and above). */
    @JvmStatic external fun nativeSetThermal(level: Int)

    /** 0 normal, 1 low, 2 critical. */
    @JvmStatic external fun nativeSetMemoryPressure(level: Int)
}
