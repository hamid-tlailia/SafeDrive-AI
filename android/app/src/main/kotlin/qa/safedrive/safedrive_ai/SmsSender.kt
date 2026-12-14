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
     * Lines to try, in order: default SMS SIM, default voice SIM (the one
     * calls use), the device default, then the plain default manager. On
     * dual-SIM phones with "ask every time" there is no default SMS SIM and a
     * background send can be refused; the next line is then tried at once.
     * Static getters: no READ_PHONE_STATE needed.
     */
    private fun candidates(): List<Int> {
        val inv = SubscriptionManager.INVALID_SUBSCRIPTION_ID
        return listOf(
            SubscriptionManager.getDefaultSmsSubscriptionId(),
            SubscriptionManager.getDefaultVoiceSubscriptionId(),
            SubscriptionManager.getDefaultSubscriptionId(),
        ).filter { it != inv }.distinct() + inv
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

    /**
     * Sends automatically, trying each line until one is accepted by the
     * radio. Reports the last failure (with every line tried) if none works.
     */
    fun send(phone: String, message: String, reply: (String) -> Unit) {
        // The platform channel accepts exactly one reply per call.
        val replied = AtomicBoolean(false)
        val done: (String) -> Unit = { r -> if (replied.compareAndSet(false, true)) reply(r) }
        val lines = candidates()
        val failures = ArrayList<String>()
        fun attempt(k: Int) {
            val handled = AtomicBoolean(false)
            val onResult: (String) -> Unit = handler@{ r ->
                if (!handled.compareAndSet(false, true)) return@handler
                if (r == "success") {
                    done(if (failures.isEmpty()) r else "success:after_" + failures.joinToString("|"))
                } else {
                    failures.add(r)
                    if (k + 1 < lines.size) attempt(k + 1)
                    else {
                        // "unavailable" only if every line was refused; any radio failure is "failed".
                        val allRefused = failures.all { it.startsWith("unavailable") }
                        done((if (allRefused) "unavailable:" else "failed:") + failures.joinToString("|"))
                    }
                }
            }
            try {
                sendOnce(phone, message, lines[k], onResult)
            } catch (e: Exception) {
                // Anything unexpected on one line must not stop the other lines.
                onResult((if (e is SecurityException) "unavailable:" else "failed:") + "sub_${lines[k]}:${reason(e)}")
            }
        }
        attempt(0)
    }

    private fun sendOnce(phone: String, message: String, subId: Int, done: (String) -> Unit) {
        val manager: SmsManager = try {
            manager(subId)
        } catch (e: Exception) {
            done("unavailable:no_sms_manager_sub_$subId:${reason(e)}")
            return
        }
        // divideMessage() can throw SecurityException on long texts (see
        // SmsParts); fall back to our own split instead of failing the send.
        val parts: ArrayList<String> = try {
            manager.divideMessage(message)
        } catch (e: Exception) {
            SmsParts.split(message)
        }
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
                done("failed:timeout_sub_$subId")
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
        handler.postDelayed(timeout, 30_000)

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
                manager.sendTextMessage(phone, null, parts[0], sentIntents[0], null)
            } else {
                try {
                    manager.sendMultipartTextMessage(phone, null, parts, sentIntents, null)
                } catch (e: SecurityException) {
                    // Same EMS check on some phones: send each part as its own
                    // short SMS. The receiver still waits for every part.
                    for (i in parts.indices) manager.sendTextMessage(phone, null, parts[i], sentIntents[i], null)
                }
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
