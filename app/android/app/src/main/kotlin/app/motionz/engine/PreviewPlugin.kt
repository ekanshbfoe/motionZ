package app.motionz.engine

import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.view.TextureRegistry

/**
 * Gives the Rust render thread a Flutter texture to draw into (ADR-0004).
 *
 * Channel `motionz/preview`:
 * - `create {width, height}` → `{textureId, attached}`
 * - `resize {width, height}` → `attached`
 * - `dispose`
 */
class PreviewPlugin(private val textures: TextureRegistry, messenger: BinaryMessenger) :
    MethodChannel.MethodCallHandler {

    private val channel = MethodChannel(messenger, "motionz/preview").also { it.setMethodCallHandler(this) }
    private var producer: TextureRegistry.SurfaceProducer? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "create" -> {
                val w = call.argument<Int>("width") ?: 1
                val h = call.argument<Int>("height") ?: 1
                release()
                val p = textures.createSurfaceProducer()
                p.setSize(w, h)
                p.setCallback(object : TextureRegistry.SurfaceProducer.Callback {
                    override fun onSurfaceAvailable() {
                        PreviewBridge.nativeAttach(p.surface, p.width, p.height)
                    }

                    override fun onSurfaceCleanup() {
                        PreviewBridge.nativeDetach()
                    }
                })
                producer = p
                val attached = PreviewBridge.nativeAttach(p.surface, w, h)
                result.success(mapOf("textureId" to p.id(), "attached" to attached))
            }
            "resize" -> {
                val p = producer
                if (p == null) {
                    result.success(false)
                    return
                }
                val w = call.argument<Int>("width") ?: p.width
                val h = call.argument<Int>("height") ?: p.height
                p.setSize(w, h)
                // A new size can mean a new Surface: restart rendering on the current one.
                result.success(PreviewBridge.nativeAttach(p.surface, w, h))
            }
            "dispose" -> {
                release()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun release() {
        producer?.let {
            PreviewBridge.nativeDetach()
            it.release()
        }
        producer = null
    }

    fun dispose() {
        release()
        channel.setMethodCallHandler(null)
    }
}
