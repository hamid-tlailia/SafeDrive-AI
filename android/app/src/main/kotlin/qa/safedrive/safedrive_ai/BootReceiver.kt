package qa.safedrive.safedrive_ai

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Re-registers activity recognition after reboot (if the user enabled it). */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        // Exported for the system broadcast: verify the action strictly.
        if (intent.action != Intent.ACTION_BOOT_COMPLETED) return
        ActivityRecognitionReceiver.onBoot(context)
    }
}
