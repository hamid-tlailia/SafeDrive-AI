package qa.safedrive.safedrive_ai

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import kotlin.math.PI
import kotlin.math.min
import kotlin.math.sin

/**
 * Generates alert tones in code (no audio assets) on the ALARM stream so they
 * are audible even when media volume is low.
 *  - early: gentle two-note chime every ~2.5 s
 *  - critical: urgent alternating siren; faster/louder with each stage
 */
class AlarmPlayer(private val ctx: Context) {
    private var track: AudioTrack? = null
    private val sampleRate = 22050

    private val vibrator: Vibrator? by lazy {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            (ctx.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager).defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            ctx.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
        }
    }

    /**
     * Starts the alert and reports what really happened, so the app can verify
     * delivery: whether the tone is playing, the ALARM stream volume (0 means
     * the user will not hear it) and whether vibration was started.
     */
    @Synchronized
    fun start(critical: Boolean, volume: Float, stage: Int, vibrate: Boolean, sound: Boolean): Map<String, Any?> {
        stop()
        val report = HashMap<String, Any?>()
        val am = ctx.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        report["alarmVolume"] = am?.getStreamVolume(AudioManager.STREAM_ALARM)
        report["alarmVolumeMax"] = am?.getStreamMaxVolume(AudioManager.STREAM_ALARM)
        report["ringerMode"] = am?.ringerMode
        report["soundRequested"] = sound
        report["soundPlaying"] = false
        if (sound) try {
            val pcm = if (critical) siren(stage) else chime()
            val t = AudioTrack.Builder()
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build()
                )
                .setAudioFormat(
                    AudioFormat.Builder()
                        .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                        .setSampleRate(sampleRate)
                        .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                        .build()
                )
                .setTransferMode(AudioTrack.MODE_STATIC)
                .setBufferSizeInBytes(pcm.size * 2)
                .build()
            t.write(pcm, 0, pcm.size)
            t.setLoopPoints(0, pcm.size, -1)
            t.setVolume(volume.coerceIn(0.05f, 1f))
            t.play()
            track = t
            report["soundPlaying"] = t.playState == AudioTrack.PLAYSTATE_PLAYING
        } catch (e: Exception) {
            report["soundError"] = e.javaClass.simpleName
        }
        report["vibrationRequested"] = vibrate
        report["vibrating"] = false
        if (vibrate) try {
            val v = vibrator
            if (v != null && v.hasVibrator()) {
                val pattern = if (critical) longArrayOf(0, 600, 200, 600, 200) else longArrayOf(0, 250, 2250)
                v.vibrate(VibrationEffect.createWaveform(pattern, 0))
                report["vibrating"] = true
            }
        } catch (e: Exception) {
            report["vibrationError"] = e.javaClass.simpleName
        }
        return report
    }

    @Synchronized
    fun stop() {
        track?.let {
            runCatching { it.pause(); it.flush(); it.stop() }
            it.release()
        }
        track = null
        runCatching { vibrator?.cancel() }
    }

    private fun tone(out: ShortArray, from: Int, len: Int, freq: Double, amp: Double) {
        for (i in 0 until len) {
            if (from + i >= out.size) return
            // Short attack/release envelope avoids clicks.
            val env = min(1.0, min(i / 220.0, (len - i) / 220.0))
            out[from + i] = (sin(2 * PI * freq * i / sampleRate) * amp * env * Short.MAX_VALUE).toInt().toShort()
        }
    }

    private fun chime(): ShortArray {
        val out = ShortArray((sampleRate * 2.5).toInt())
        val n = (sampleRate * 0.28).toInt()
        tone(out, 0, n, 784.0, 0.55)       // G5
        tone(out, n + 600, n, 1046.5, 0.55) // C6
        return out
    }

    private fun siren(stage: Int): ShortArray {
        val period = (sampleRate * (0.5 - min(stage, 3) * 0.08)).toInt()
        val out = ShortArray(period * 2)
        tone(out, 0, period, 960.0, 0.95)
        tone(out, period, period, 1420.0, 0.95)
        return out
    }
}
