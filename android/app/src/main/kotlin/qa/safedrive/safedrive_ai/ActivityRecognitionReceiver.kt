package qa.safedrive.safedrive_ai

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.core.app.NotificationCompat
import com.google.android.gms.location.ActivityRecognition
import com.google.android.gms.location.ActivityRecognitionResult
import com.google.android.gms.location.DetectedActivity
import io.flutter.plugin.common.EventChannel

/**
 * Receives Google Play Services activity-recognition updates.
 * - App running: forwards readings to Dart (driving detector fuses them).
 * - App not running: if "in vehicle" is confident, posts a notification so
 *   the driver can open the app and start monitoring (Android does not allow
 *   starting the camera from the background).
 */
class ActivityRecognitionReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        if (!ActivityRecognitionResult.hasResult(intent)) return
        val res = ActivityRecognitionResult.extractResult(intent) ?: return
        val a = res.mostProbableActivity
        val type = when (a.type) {
            DetectedActivity.IN_VEHICLE -> "vehicle"
            DetectedActivity.ON_BICYCLE -> "bicycle"
            DetectedActivity.ON_FOOT, DetectedActivity.WALKING, DetectedActivity.RUNNING -> "foot"
            DetectedActivity.STILL -> "still"
            else -> "unknown"
        }
        val s = sink
        if (s != null) {
            val event = mapOf("type" to type, "confidence" to a.confidence, "time" to res.time)
            Handler(Looper.getMainLooper()).post { runCatching { s.success(event) } }
            return
        }
        val p = prefs(context)
        if (type == "vehicle" && a.confidence >= 75 && p.getBoolean(KEY_ENABLED, false) &&
            !p.getBoolean(KEY_SESSION, false)
        ) {
            val now = System.currentTimeMillis()
            if (now - p.getLong(KEY_LAST_NOTIFY, 0) > 20 * 60_000L) {
                p.edit().putLong(KEY_LAST_NOTIFY, now).apply()
                notifyDriving(context)
            }
        }
    }

    companion object {
        @Volatile
        var sink: EventChannel.EventSink? = null

        private const val PREFS = "safedrive_native"
        private const val KEY_ENABLED = "ar_enabled"
        private const val KEY_SESSION = "session_active"
        private const val KEY_LAST_NOTIFY = "last_notify"
        private const val KEY_LAUNCH_TOKEN = "launch_token"

        /** Consumes the one-time launch token; true if [token] matches. */
        fun consumeLaunchToken(c: Context, token: String?): Boolean {
            val p = prefs(c)
            val expected = p.getString(KEY_LAUNCH_TOKEN, null)
            p.edit().remove(KEY_LAUNCH_TOKEN).apply()
            return token != null && expected != null && token == expected
        }
        private const val CHANNEL = "driving_detected"
        private const val ACTION_UPDATE = "qa.safedrive.ACTIVITY_UPDATE"

        private fun prefs(c: Context) = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

        private fun pending(c: Context): PendingIntent {
            val i = Intent(c, ActivityRecognitionReceiver::class.java).setAction(ACTION_UPDATE)
            // Must be mutable: Play Services adds the result extras.
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0)
            return PendingIntent.getBroadcast(c, 42, i, flags)
        }

        fun onBoot(c: Context) {
            prefs(c).edit().putBoolean(KEY_SESSION, false).apply()
            if (prefs(c).getBoolean(KEY_ENABLED, false)) setEnabled(c, true)
        }

        fun setSessionActive(c: Context, active: Boolean) {
            prefs(c).edit().putBoolean(KEY_SESSION, active).apply()
        }

        /** Returns true if updates were (de)registered successfully. */
        fun setEnabled(c: Context, enabled: Boolean): Boolean {
            prefs(c).edit().putBoolean(KEY_ENABLED, enabled).apply()
            val client = ActivityRecognition.getClient(c)
            return try {
                if (enabled) {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
                        !MonitoringService.granted(c, Manifest.permission.ACTIVITY_RECOGNITION)
                    ) return false
                    client.requestActivityUpdates(15_000L, pending(c))
                } else {
                    client.removeActivityUpdates(pending(c))
                }
                true
            } catch (e: SecurityException) {
                false
            } catch (e: Exception) {
                false
            }
        }

        private fun notifyDriving(c: Context) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                !MonitoringService.granted(c, Manifest.permission.POST_NOTIFICATIONS)
            ) return
            val nm = c.getSystemService(NotificationManager::class.java)
            if (nm.getNotificationChannel(CHANNEL) == null) {
                nm.createNotificationChannel(
                    NotificationChannel(CHANNEL, "Driving detected", NotificationManager.IMPORTANCE_HIGH)
                )
            }
            // One-time token so only this notification can trigger auto-start.
            val token = java.util.UUID.randomUUID().toString()
            prefs(c).edit().putString(KEY_LAUNCH_TOKEN, token).apply()
            val open = PendingIntent.getActivity(
                c, 7,
                Intent(c, MainActivity::class.java)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                    .putExtra(MainActivity.EXTRA_ACTION, MainActivity.ACTION_START_MONITORING)
                    .putExtra(MainActivity.EXTRA_TOKEN, token),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
            )
            val ar = c.resources.configuration.locales[0].language == "ar"
            val n = NotificationCompat.Builder(c, CHANNEL)
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(if (ar) "يبدو أنك بدأت القيادة" else "Looks like you started driving")
                .setContentText(if (ar) "اضغط لبدء مراقبة الانتباه" else "Tap to start attention monitoring")
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setAutoCancel(true)
                .setContentIntent(open)
                .build()
            nm.notify(2001, n)
        }
    }
}
