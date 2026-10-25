package app.motionz

import android.content.Intent
import android.os.Bundle
import app.motionz.engine.DeviceProbe
import app.motionz.engine.ExportPlugin
import app.motionz.engine.IncomingFiles
import app.motionz.engine.PreviewPlugin
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var preview: PreviewPlugin? = null
    private var export: ExportPlugin? = null
    private var incoming: IncomingFiles? = null

    /**
     * The launch file was already imported when the activity is recreated from saved state or
     * reopened from Recents: the intent still carries it, and importing again would duplicate
     * the project.
     */
    private var launchFileHandled = false

    override fun onCreate(savedInstanceState: Bundle?) {
        launchFileHandled = savedInstanceState != null ||
            (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        preview = PreviewPlugin(flutterEngine.renderer, flutterEngine.dartExecutor.binaryMessenger)
        export = ExportPlugin(this, flutterEngine.dartExecutor.binaryMessenger)
        incoming = IncomingFiles(this, flutterEngine.dartExecutor.binaryMessenger, launchFileHandled)
        DeviceProbe.start(applicationContext)
    }

    override fun onTrimMemory(level: Int) {
        super.onTrimMemory(level)
        DeviceProbe.onTrimMemory(level)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        incoming?.onNewIntent(intent)
    }

    @Deprecated("Forwarded for the pre-Android-10 save picker and the package picker")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (export?.onActivityResult(requestCode, resultCode, data) != true &&
            incoming?.onActivityResult(requestCode, resultCode, data) != true
        ) {
            super.onActivityResult(requestCode, resultCode, data)
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        preview?.dispose()
        preview = null
        export?.dispose()
        export = null
        incoming?.dispose()
        incoming = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
