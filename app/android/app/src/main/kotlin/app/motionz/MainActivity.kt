package app.motionz

import android.content.Intent
import app.motionz.engine.DeviceProbe
import app.motionz.engine.ExportPlugin
import app.motionz.engine.PreviewPlugin
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var preview: PreviewPlugin? = null
    private var export: ExportPlugin? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        preview = PreviewPlugin(flutterEngine.renderer, flutterEngine.dartExecutor.binaryMessenger)
        export = ExportPlugin(this, flutterEngine.dartExecutor.binaryMessenger)
        DeviceProbe.start(applicationContext)
    }

    override fun onTrimMemory(level: Int) {
        super.onTrimMemory(level)
        DeviceProbe.onTrimMemory(level)
    }

    @Deprecated("Forwarded for the pre-Android-10 save picker")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (export?.onActivityResult(requestCode, resultCode, data) != true) {
            super.onActivityResult(requestCode, resultCode, data)
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        preview?.dispose()
        preview = null
        export?.dispose()
        export = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
