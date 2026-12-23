package qa.safedrive.safedrive_ai

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.ContactsContract
import android.provider.Telephony
import android.os.BatteryManager
import android.os.Build
import android.os.PowerManager
import android.telephony.PhoneNumberUtils
import android.telephony.TelephonyManager
import android.view.WindowManager
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Platform channel for SafeDrive AI. Every method reports the real outcome:
 * "success" only when Android confirms it, otherwise "failed:<reason>" or
 * "unavailable". Sensitive values (phone numbers, message text) are never logged.
 */
class NativeBridge(private val activity: Activity, messenger: BinaryMessenger) :
    MethodChannel.MethodCallHandler {

    private val ctx: Context = activity.applicationContext
    private val channel = MethodChannel(messenger, "qa.safedrive/native")
    private val activityChannel = EventChannel(messenger, "qa.safedrive/activity")
    private val faceChannel = EventChannel(messenger, "qa.safedrive/bgface")
    private val alarm = AlarmPlayer(ctx)
    private val sms = SmsSender(ctx)

    init {
        channel.setMethodCallHandler(this)
        // Driver pressed the background alert window's button.
        AlertOverlay.onAcknowledge = {
            runCatching { channel.invokeMethod("alertAcknowledged", null) }
        }
        faceChannel.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                BackgroundFaceCamera.sink = events
            }

            override fun onCancel(arguments: Any?) {
                BackgroundFaceCamera.sink = null
            }
        })
        activityChannel.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                ActivityRecognitionReceiver.sink = events
            }

            override fun onCancel(arguments: Any?) {
                ActivityRecognitionReceiver.sink = null
            }
        })
    }

    fun dispose() {
        AlertOverlay.onAcknowledge = null
        AlertOverlay.setLevel(ctx, AlertOverlay.NONE)
        channel.setMethodCallHandler(null)
        activityChannel.setStreamHandler(null)
        faceChannel.setStreamHandler(null)
        BackgroundFaceCamera.sink = null
        BackgroundFaceCamera.stop()
        ActivityRecognitionReceiver.sink = null
        alarm.stop()
    }

    private fun granted(p: String) =
        ContextCompat.checkSelfPermission(ctx, p) == PackageManager.PERMISSION_GRANTED

    private fun hasTelephony(): Boolean =
        ctx.packageManager.hasSystemFeature(PackageManager.FEATURE_TELEPHONY)

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "capabilities" -> result.success(
                    mapOf(
                        "hasTelephony" to hasTelephony(),
                        "canSendSms" to (hasTelephony() && granted(Manifest.permission.SEND_SMS)),
                        "canCall" to (hasTelephony() && granted(Manifest.permission.CALL_PHONE)),
                    )
                )

                "sendSms" -> {
                    val phone = call.argument<String>("phone")
                    val message = call.argument<String>("message")
                    if (phone.isNullOrBlank() || message.isNullOrBlank() || !isValidNumber(phone)) {
                        result.success("failed:invalid_args"); return
                    }
                    if (!hasTelephony()) { result.success("unavailable:no_telephony"); return }
                    if (!granted(Manifest.permission.SEND_SMS)) { result.success("unavailable:permission_denied"); return }
                    sms.send(phone, message) { status -> activity.runOnUiThread { result.success(status) } }
                }

                "composeSms" -> {
                    // Invalid numbers are skipped, never passed to another app.
                    val phones = call.argument<List<String>>("phones").orEmpty()
                        .filter { isValidNumber(it) }.take(10)
                    val message = call.argument<String>("message")
                    if (phones.isEmpty() || message.isNullOrBlank() || message.length > 2000) {
                        result.success("failed:invalid_args"); return
                    }
                    result.success(composeSms(phones, message))
                }

                "placeCall" -> {
                    val phone = call.argument<String>("phone")
                    if (phone.isNullOrBlank() || !isValidNumber(phone)) {
                        result.success("failed:invalid_args"); return
                    }
                    result.success(placeCall(phone))
                }

                "startAlarm" -> {
                    val report = alarm.start(
                        critical = call.argument<Boolean>("critical") ?: false,
                        volume = (call.argument<Double>("volume") ?: 0.9).toFloat(),
                        stage = call.argument<Int>("stage") ?: 0,
                        vibrate = call.argument<Boolean>("vibrate") ?: true,
                        sound = call.argument<Boolean>("sound") ?: true,
                    )
                    result.success(report)
                }

                "stopAlarm" -> { alarm.stop(); result.success(null) }

                // Attention camera while the app is in the background (no
                // preview; held by the camera foreground service).
                "startBackgroundCamera" -> {
                    val front = call.argument<Boolean>("front") ?: true
                    BackgroundFaceCamera.start(ctx, front) { r -> result.success(r) }
                }

                "stopBackgroundCamera" -> { BackgroundFaceCamera.stop(); result.success(null) }

                // 0 none, 1 early, 2 critical: small window over other apps
                // while the app is in the background.
                "setAlertOverlay" -> {
                    AlertOverlay.setLevel(ctx, call.argument<Int>("level") ?: AlertOverlay.NONE)
                    result.success(DrivePromptOverlay.canShow(ctx))
                }

                "startForegroundService" -> {
                    val camera = call.argument<Boolean>("camera") ?: false
                    result.success(MonitoringService.start(ctx, camera))
                }

                "stopForegroundService" -> { MonitoringService.stop(ctx); result.success(null) }

                "setKeepScreenOn" -> {
                    val on = call.argument<Boolean>("on") ?: false
                    activity.runOnUiThread {
                        if (on) activity.window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        else activity.window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                    result.success(null)
                }

                "deviceStatus" -> result.success(deviceStatus())

                "setActivityRecognition" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    result.success(ActivityRecognitionReceiver.setEnabled(ctx, enabled))
                }

                "setAskOnDriving" -> {
                    ActivityRecognitionReceiver.setAskOnDriving(ctx, call.argument<Boolean>("ask") ?: false)
                    result.success(null)
                }

                "setSessionActive" -> {
                    ActivityRecognitionReceiver.setSessionActive(ctx, call.argument<Boolean>("active") ?: false)
                    result.success(null)
                }

                "consumeLaunchAction" -> {
                    val a = pendingLaunchAction
                    pendingLaunchAction = null
                    result.success(a)
                }

                "pickContact" -> pickContact(result)

                "shareText" -> {
                    val text = call.argument<String>("text") ?: ""
                    val send = Intent(Intent.ACTION_SEND).apply {
                        type = "text/plain"
                        // Diagnostic reports are a few KB; cap only to bound memory.
                        putExtra(Intent.EXTRA_TEXT, text.take(100_000))
                    }
                    activity.startActivity(Intent.createChooser(send, null))
                    result.success(null)
                }

                else -> result.notImplemented()
            }
        } catch (e: SecurityException) {
            result.success("unavailable:security_${call.method}")
        } catch (e: Exception) {
            result.error("native_error", e.javaClass.simpleName, null)
        }
    }

    private fun isValidNumber(p: String) = Regex("^\\+?[0-9]{3,15}$").matches(p)

    private fun isEmergencyNumber(phone: String): Boolean = try {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            (ctx.getSystemService(Context.TELEPHONY_SERVICE) as TelephonyManager).isEmergencyNumber(phone)
        } else {
            @Suppress("DEPRECATION")
            PhoneNumberUtils.isEmergencyNumber(phone)
        }
    } catch (e: Exception) {
        // If we cannot tell, treat short numbers as potential emergency numbers.
        phone.length <= 4
    }

    /**
     * Last resort when automatic sending failed: opens the phone's default
     * SMS app directly, pre-filled, so nobody has to pick between WhatsApp,
     * Messages and other apps. Falls back to the system's own resolution
     * only if the phone reports no default SMS app.
     */
    private fun composeSms(phones: List<String>, message: String): String {
        val uri = Uri.parse("smsto:" + phones.joinToString(";"))
        val base = Intent(Intent.ACTION_SENDTO, uri)
            .putExtra("sms_body", message)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        val pkg = runCatching { Telephony.Sms.getDefaultSmsPackage(ctx) }.getOrNull()
        if (pkg != null) {
            val direct = Intent(base).setPackage(pkg)
            if (runCatching { activity.startActivity(direct) }.isSuccess) return "needsUser"
        }
        return if (runCatching { activity.startActivity(base) }.isSuccess) "needsUser" else "failed:no_sms_app"
    }

    private fun placeCall(phone: String): String {
        if (!hasTelephony()) return "unavailable"
        val uri = Uri.fromParts("tel", phone, null)
        // Android never lets apps auto-dial emergency numbers; open the dialer.
        if (isEmergencyNumber(phone) || !granted(Manifest.permission.CALL_PHONE)) {
            activity.startActivity(Intent(Intent.ACTION_DIAL, uri).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            return "needsUser"
        }
        activity.startActivity(Intent(Intent.ACTION_CALL, uri).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        return "success"
    }

    private fun deviceStatus(): Map<String, Any?> {
        val bm = ctx.getSystemService(Context.BATTERY_SERVICE) as BatteryManager
        val pm = ctx.getSystemService(Context.POWER_SERVICE) as PowerManager
        val thermal = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) pm.currentThermalStatus else null
        return mapOf(
            "battery" to bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY),
            "charging" to bm.isCharging,
            "thermal" to thermal,
            "powerSave" to pm.isPowerSaveMode,
        )
    }

    // --- Contact picker -------------------------------------------------
    // System picker for one phone number: Android grants temporary read
    // access to the chosen row only, so no READ_CONTACTS permission is needed
    // and the rest of the address book is never visible to the app.
    private var pendingPick: MethodChannel.Result? = null

    private fun pickContact(result: MethodChannel.Result) {
        if (pendingPick != null) {
            result.error("busy", "picker already open", null)
            return
        }
        val intent = Intent(Intent.ACTION_PICK, ContactsContract.CommonDataKinds.Phone.CONTENT_URI)
        if (intent.resolveActivity(activity.packageManager) == null) {
            result.success(mapOf("status" to "unavailable"))
            return
        }
        pendingPick = result
        try {
            activity.startActivityForResult(intent, REQ_PICK_CONTACT)
        } catch (e: Exception) {
            pendingPick = null
            result.success(mapOf("status" to "unavailable"))
        }
    }

    /** Called by MainActivity. Returns true if the result was ours. */
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQ_PICK_CONTACT) return false
        val r = pendingPick ?: return true
        pendingPick = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            r.success(mapOf("status" to "cancelled"))
            return true
        }
        try {
            val projection = arrayOf(
                ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME,
                ContactsContract.CommonDataKinds.Phone.NUMBER,
            )
            activity.contentResolver.query(uri, projection, null, null, null)?.use { c ->
                if (c.moveToFirst()) {
                    val name = c.getString(0)?.trim()?.take(60) ?: ""
                    val number = c.getString(1)?.trim()?.take(32) ?: ""
                    r.success(mapOf("status" to "ok", "name" to name, "phone" to number))
                    return true
                }
            }
            r.success(mapOf("status" to "failed"))
        } catch (e: Exception) {
            r.success(mapOf("status" to "failed"))
        }
        return true
    }

    companion object {
        private const val REQ_PICK_CONTACT = 7301
        @Volatile
        var pendingLaunchAction: String? = null
    }
}
