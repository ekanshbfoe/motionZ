package app.motionz.engine

/** JNI entry points the export service uses when no Flutter engine is around to ask. */
object ExportBridge {
    init {
        System.loadLibrary("mz_ffi")
    }

    /** Whether the engine's export job is still running. */
    @JvmStatic external fun nativeExportRunning(): Boolean

    /** Asks the running export to stop. */
    @JvmStatic external fun nativeCancel()
}
