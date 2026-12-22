package qa.safedrive.safedrive_ai

import android.content.Intent
import androidx.lifecycle.Lifecycle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var bridge: NativeBridge? = null

    private fun activityLifecycle(): Lifecycle = super.lifecycle

    /** Lifecycle given to plugins; stays active in the background while
     *  attention monitoring is on (see MonitoringLifecycle). */
    private var monitoring: MonitoringLifecycle? = null

    private fun monitoringLifecycle(): MonitoringLifecycle =
        monitoring ?: MonitoringLifecycle(this, activityLifecycle()).also { monitoring = it }

    override val lifecycle: Lifecycle
        get() = monitoringLifecycle().registry

    /** Monitoring on/off (from Dart): keep the camera running in the background. */
    fun setKeepCameraInBackground(keep: Boolean) {
        monitoringLifecycle().keepAlive = keep
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        bridge = NativeBridge(this, flutterEngine.dartExecutor.binaryMessenger)
        handleIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIntent(intent)
    }

    private fun handleIntent(intent: Intent?) {
        // Only accept our own explicit action; ignore any other extras.
        if (intent?.getStringExtra(EXTRA_ACTION) == ACTION_START_MONITORING) {
            val token = intent.getStringExtra(EXTRA_TOKEN)
            if (ActivityRecognitionReceiver.consumeLaunchToken(this, token)) {
                NativeBridge.pendingLaunchAction = ACTION_START_MONITORING
                // "Yes" is an action button: Android does not auto-cancel
                // the notification for it.
                ActivityRecognitionReceiver.cancelPrompt(this)
            }
            intent.removeExtra(EXTRA_ACTION)
            intent.removeExtra(EXTRA_TOKEN)
        }
    }

    override fun onResume() {
        super.onResume()
        ActivityRecognitionReceiver.appVisible = true
        // In the app the full-screen alert takes over from the small window.
        AlertOverlay.onVisibilityChanged(this)
        DrivePromptOverlay.hide(this)
    }

    override fun onPause() {
        ActivityRecognitionReceiver.appVisible = false
        // Leaving the app during an alert: show it as a small window.
        AlertOverlay.onVisibilityChanged(this)
        super.onPause()
    }

    @Deprecated("FlutterActivity still routes results through this callback")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (bridge?.onActivityResult(requestCode, resultCode, data) == true) return
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onDestroy() {
        bridge?.dispose()
        bridge = null
        super.onDestroy()
    }

    companion object {
        const val EXTRA_ACTION = "qa.safedrive.action"
        const val ACTION_START_MONITORING = "start_monitoring"
        const val EXTRA_TOKEN = "qa.safedrive.token"
    }
}
