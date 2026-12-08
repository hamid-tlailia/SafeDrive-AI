package qa.safedrive.safedrive_ai

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat

/**
 * Foreground service that keeps GPS, motion sensors and (optionally) the
 * camera alive with a visible notification while a driving session runs.
 * Android 14+ only allows camera/location FGS types to start while the app
 * is in the foreground and the permissions are granted; we check both and
 * fail safe instead of crashing.
 */
class MonitoringService : Service() {

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val wantCamera = intent?.getBooleanExtra(EXTRA_CAMERA, false) ?: false
        ensureChannel(this)
        var type = 0
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            if (granted(this, Manifest.permission.ACCESS_FINE_LOCATION) ||
                granted(this, Manifest.permission.ACCESS_COARSE_LOCATION)
            ) type = type or ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R && wantCamera &&
                granted(this, Manifest.permission.CAMERA)
            ) type = type or ServiceInfo.FOREGROUND_SERVICE_TYPE_CAMERA
        }
        return try {
            ServiceCompat.startForeground(this, NOTIFICATION_ID, buildNotification(wantCamera), type)
            START_NOT_STICKY
        } catch (e: Exception) {
            // e.g. ForegroundServiceStartNotAllowedException when started from background.
            stopSelf()
            START_NOT_STICKY
        }
    }

    private fun buildNotification(camera: Boolean): Notification {
        val open = PendingIntent.getActivity(
            this, 0,
            Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val ar = resources.configuration.locales[0].language == "ar"
        val title = if (ar) "SafeDrive AI — المراقبة نشطة" else "SafeDrive AI — monitoring active"
        val text = when {
            camera && ar -> "يتم تحليل الانتباه على جهازك فقط"
            camera -> "Attention analysed on-device only"
            ar -> "يتم رصد الرحلة (الموقع والحساسات)"
            else -> "Trip monitoring (location & sensors)"
        }
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(text)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .setContentIntent(open)
            .build()
    }

    companion object {
        private const val CHANNEL_ID = "monitoring"
        private const val NOTIFICATION_ID = 1001
        private const val EXTRA_CAMERA = "camera"

        fun granted(c: Context, p: String) =
            ContextCompat.checkSelfPermission(c, p) == PackageManager.PERMISSION_GRANTED

        fun ensureChannel(c: Context) {
            val nm = c.getSystemService(NotificationManager::class.java)
            if (nm.getNotificationChannel(CHANNEL_ID) == null) {
                nm.createNotificationChannel(
                    NotificationChannel(CHANNEL_ID, "Driving monitoring", NotificationManager.IMPORTANCE_LOW)
                )
            }
        }

        /** Returns false if no permitted FGS type exists (nothing started). */
        fun start(c: Context, camera: Boolean): Boolean {
            val loc = granted(c, Manifest.permission.ACCESS_FINE_LOCATION) ||
                granted(c, Manifest.permission.ACCESS_COARSE_LOCATION)
            val cam = camera && granted(c, Manifest.permission.CAMERA)
            if (!loc && !cam) return false
            return try {
                ContextCompat.startForegroundService(
                    c, Intent(c, MonitoringService::class.java).putExtra(EXTRA_CAMERA, cam)
                )
                true
            } catch (e: Exception) {
                false
            }
        }

        fun stop(c: Context) {
            c.stopService(Intent(c, MonitoringService::class.java))
        }
    }
}
