package app.motionz.engine

import android.view.Surface

/** JNI entry points into the Rust engine (engine/crates/mz-ffi/src/android.rs). */
object PreviewBridge {
    init {
        System.loadLibrary("mz_ffi")
    }

    /** Starts the render thread on [surface]. Returns false when EGL setup fails. */
    @JvmStatic external fun nativeAttach(surface: Surface, width: Int, height: Int): Boolean

    /** Stops the render thread and releases the surface. */
    @JvmStatic external fun nativeDetach()
}
