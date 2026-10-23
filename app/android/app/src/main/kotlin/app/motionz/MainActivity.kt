package app.motionz

import app.motionz.engine.PreviewPlugin
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var preview: PreviewPlugin? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        preview = PreviewPlugin(flutterEngine.renderer, flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        preview?.dispose()
        preview = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
