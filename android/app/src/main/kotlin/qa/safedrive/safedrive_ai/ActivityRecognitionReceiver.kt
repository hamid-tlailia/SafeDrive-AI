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
 * - App not on screen (closed or in the background): if "in vehicle" is
 *   confident and the driver allowed it, posts a heads-up prompt asking
 *   whether to turn on attention tracking, with "Turn on" / "Not now"
 *   buttons. "Turn on" opens the app, which starts monitoring (Android does
 *   not allow starting the camera from the background).
 */
class ActivityRecognitionReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        // "Not now" on the prompt: our own explicit broadcast (the receiver
        // is not exported), carries no data.
        if (intent.action == ACTION_NOT_NOW) {
            DrivePromptOverlay.hide(context)
            snooze(context)
            return
        }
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
        }
        // Background prompt evidence: a sustained streak of "in vehicle"
        // readings with no contradicting reading (see DrivePromptGate).
        val p = prefs(context)
        val now = System.currentTimeMillis()
        val kind = when (a.type) {
            DetectedActivity.IN_VEHICLE -> DrivePromptGate.Kind.VEHICLE
            DetectedActivity.STILL -> DrivePromptGate.Kind.STILL
            DetectedActivity.ON_FOOT, DetectedActivity.WALKING, DetectedActivity.RUNNING -> DrivePromptGate.Kind.FOOT
            DetectedActivity.ON_BICYCLE -> DrivePromptGate.Kind.BICYCLE
            DetectedActivity.TILTING -> DrivePromptGate.Kind.TILTING
            else -> DrivePromptGate.Kind.UNKNOWN
        }
        val tilting = res.getActivityConfidence(DetectedActivity.TILTING)
        val streak = DrivePromptGate.update(
            VehicleStreak(p.getLong(KEY_VEH_SINCE, 0), p.getLong(KEY_VEH_LAST, 0), p.getInt(KEY_VEH_COUNT, 0)),
            kind, a.confidence, tilting, now,
        )
        p.edit()
            .putLong(KEY_VEH_SINCE, streak.since)
            .putLong(KEY_VEH_LAST, streak.last)
            .putInt(KEY_VEH_COUNT, streak.count)
            .apply()

        // While the app is on screen, the app itself asks (on-screen card,
        // only after GPS speed confirms the trip). Otherwise ask here.
        if (appVisible) return
        if (DrivePromptGate.shouldPrompt(streak, now) && p.getBoolean(KEY_ENABLED, false) &&
            p.getBoolean(KEY_ASK, true) && !p.getBoolean(KEY_SESSION, false)
        ) {
            if (now - p.getLong(KEY_LAST_NOTIFY, 0) > 20 * 60_000L &&
                now >= p.getLong(KEY_SNOOZE_UNTIL, 0)
            ) {
                p.edit().putLong(KEY_LAST_NOTIFY, now).apply()
                askDriver(context)
            }
        }
    }

    companion object {
        @Volatile
        var sink: EventChannel.EventSink? = null

        /** True while MainActivity is resumed (set by MainActivity). */
        @Volatile
        var appVisible: Boolean = false

        private const val PREFS = "safedrive_native"
        private const val KEY_ENABLED = "ar_enabled"
        private const val KEY_SESSION = "session_active"
        private const val KEY_LAST_NOTIFY = "last_notify"
        private const val KEY_LAUNCH_TOKEN = "launch_token"
        private const val KEY_ASK = "ask_on_driving"
        private const val KEY_SNOOZE_UNTIL = "snooze_until"
        private const val KEY_VEH_SINCE = "veh_streak_since"
        private const val KEY_VEH_LAST = "veh_streak_last"
        private const val KEY_VEH_COUNT = "veh_streak_count"
        private const val SNOOZE_MS = 60 * 60_000L
        private const val NOTIFICATION_ID = 2001
        private const val ACTION_NOT_NOW = "qa.safedrive.DRIVE_PROMPT_NOT_NOW"

        /** Removes the driving prompt (the driver answered it in the app). */
        fun cancelPrompt(c: Context) {
            DrivePromptOverlay.hide(c)
            c.getSystemService(NotificationManager::class.java).cancel(NOTIFICATION_ID)
        }

        /** Driver's choice: ask to turn on tracking when driving is detected. */
        fun setAskOnDriving(c: Context, ask: Boolean) {
            prefs(c).edit().putBoolean(KEY_ASK, ask).apply()
            if (!ask) {
                DrivePromptOverlay.hide(c)
                c.getSystemService(NotificationManager::class.java).cancel(NOTIFICATION_ID)
            }
        }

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

        /** Snoozes the question for an hour ("Not now"). */
        private fun snooze(c: Context) {
            prefs(c).edit()
                .remove(KEY_LAUNCH_TOKEN)
                .putLong(KEY_SNOOZE_UNTIL, System.currentTimeMillis() + SNOOZE_MS)
                .apply()
            c.getSystemService(NotificationManager::class.java).cancel(NOTIFICATION_ID)
        }

        /** New one-time token so only this question can trigger auto-start. */
        private fun newToken(c: Context): String {
            val token = java.util.UUID.randomUUID().toString()
            prefs(c).edit().putString(KEY_LAUNCH_TOKEN, token).apply()
            return token
        }

        /**
         * Asks the driver: a small window over the current app when
         * "Display over other apps" is allowed, otherwise the notification.
         * An unanswered window becomes the notification.
         */
        private fun askDriver(c: Context) {
            val app = c.applicationContext
            val ar = app.resources.configuration.locales[0].language == "ar"
            val token = newToken(app)
            val shown = DrivePromptOverlay.show(
                app, ar,
                onYes = { runCatching { DrivePromptOverlay.openApp(app, token) } },
                onNo = { snooze(app) },
                onTimeout = { notifyDriving(app) },
            )
            if (!shown) notifyDriving(app)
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
            // One-time token so only this question can trigger auto-start
            // (reuses the window's token if the window timed out).
            val token = prefs(c).getString(KEY_LAUNCH_TOKEN, null) ?: newToken(c)
            val open = PendingIntent.getActivity(
                c, 7,
                Intent(c, MainActivity::class.java)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                    .putExtra(MainActivity.EXTRA_ACTION, MainActivity.ACTION_START_MONITORING)
                    .putExtra(MainActivity.EXTRA_TOKEN, token),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
            )
            val notNow = PendingIntent.getBroadcast(
                c, 8,
                Intent(c, ActivityRecognitionReceiver::class.java).setAction(ACTION_NOT_NOW),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
            )
            val ar = c.resources.configuration.locales[0].language == "ar"
            val n = NotificationCompat.Builder(c, CHANNEL)
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(if (ar) "يبدو أنك بدأت القيادة" else "Looks like you started driving")
                .setContentText(
                    if (ar) "هل تريد تفعيل تتبع الانتباه؟" else "Turn on attention tracking?"
                )
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setCategory(NotificationCompat.CATEGORY_REMINDER)
                .setAutoCancel(true)
                .setTimeoutAfter(10 * 60_000L)
                .setContentIntent(open)
                .addAction(0, if (ar) "نعم، فعّل التتبع" else "Yes, turn on", open)
                .addAction(0, if (ar) "ليس الآن" else "Not now", notNow)
                .build()
            nm.notify(NOTIFICATION_ID, n)
        }
    }
}
