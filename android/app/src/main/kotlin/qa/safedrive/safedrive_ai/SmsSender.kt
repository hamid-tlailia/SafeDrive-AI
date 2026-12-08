package qa.safedrive.safedrive_ai

import android.app.Activity
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.telephony.SmsManager
import android.telephony.SubscriptionManager
import androidx.core.content.ContextCompat
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicInteger

/**
 * Sends an SMS and reports the radio's "sent" result for every part.
 * Resolves "success" only if all parts report RESULT_OK; times out as failed.
 *
 * Result strings: "success", "failed:<reason>", "unavailable:<reason>".
 * Reasons never contain the phone number or the message text.
 */
class SmsSender(private val ctx: Context) {
    private val seq = AtomicInteger(0)

    /**
     * SIM to send from. On dual-SIM phones with "ask every time" for messages
     * there is no default SMS SIM and a background send can be refused; the
     * default voice SIM (the one emergency calls use) is the next choice.
     * Static getters: no READ_PHONE_STATE needed.
     */
    private fun subscriptionId(): Int {
        val sms = SubscriptionManager.getDefaultSmsSubscriptionId()
        if (sms != SubscriptionManager.INVALID_SUBSCRIPTION_ID) return sms
        val voice = SubscriptionManager.getDefaultVoiceSubscriptionId()
        if (voice != SubscriptionManager.INVALID_SUBSCRIPTION_ID) return voice
        return SubscriptionManager.getDefaultSubscriptionId()
    }

    private fun manager(subId: Int): SmsManager {
        val valid = subId != SubscriptionManager.INVALID_SUBSCRIPTION_ID
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val base = ctx.getSystemService(SmsManager::class.java)
            if (valid) base.createForSubscriptionId(subId) else base
        } else {
            @Suppress("DEPRECATION")
            if (valid) SmsManager.getSmsManagerForSubscriptionId(subId) else SmsManager.getDefault()
        }
    }

    /** Exception summary without digits runs that could be a phone number. */
    private fun reason(e: Throwable): String =
        (e.javaClass.simpleName + ":" + (e.message ?: "")).replace(Regex("\\d{5,}"), "#").take(160)

    fun send(phone: String, message: String, done: (String) -> Unit) {
        val subId = subscriptionId()
        val manager: SmsManager = try {
            manager(subId)
        } catch (e: Exception) {
            done("unavailable:no_sms_manager:${reason(e)}")
            return
        }
        val parts = manager.divideMessage(message)
        val id = seq.incrementAndGet()
        val action = "${ctx.packageName}.SMS_SENT_$id"
        val remaining = AtomicInteger(parts.size)
        val finished = AtomicBoolean(false)
        var failure: String? = null
        val handler = Handler(Looper.getMainLooper())

        lateinit var receiver: BroadcastReceiver
        val timeout = Runnable {
            if (finished.compareAndSet(false, true)) {
                runCatching { ctx.unregisterReceiver(receiver) }
                done("failed:timeout")
            }
        }
        receiver = object : BroadcastReceiver() {
            override fun onReceive(c: Context, intent: Intent) {
                if (resultCode != Activity.RESULT_OK) failure = "failed:radio_code_${resultCode}_sub_$subId"
                if (remaining.decrementAndGet() == 0 && finished.compareAndSet(false, true)) {
                    handler.removeCallbacks(timeout)
                    runCatching { ctx.unregisterReceiver(receiver) }
                    done(failure ?: "success")
                }
            }
        }
        ContextCompat.registerReceiver(ctx, receiver, IntentFilter(action), ContextCompat.RECEIVER_NOT_EXPORTED)
        handler.postDelayed(timeout, 45_000)

        val sentIntents = ArrayList<PendingIntent>()
        for (i in parts.indices) {
            val intent = Intent(action).setPackage(ctx.packageName)
            sentIntents.add(
                PendingIntent.getBroadcast(
                    ctx, id * 100 + i, intent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
            )
        }
        try {
            if (parts.size == 1) {
                manager.sendTextMessage(phone, null, message, sentIntents[0], null)
            } else {
                manager.sendMultipartTextMessage(phone, null, parts, sentIntents, null)
            }
        } catch (e: Exception) {
            if (finished.compareAndSet(false, true)) {
                handler.removeCallbacks(timeout)
                runCatching { ctx.unregisterReceiver(receiver) }
                done(
                    (if (e is SecurityException) "unavailable:" else "failed:") +
                        "sub_$subId:${reason(e)}"
                )
            }
        }
    }
}
