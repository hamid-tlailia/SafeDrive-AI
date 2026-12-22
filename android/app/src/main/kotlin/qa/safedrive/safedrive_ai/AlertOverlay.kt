package qa.safedrive.safedrive_ai

import android.content.Context
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Handler
import android.os.Looper
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView

/**
 * Drowsiness alert while the app is in the background (the driver is in a
 * map or another app): a small window at the bottom of the screen, over the
 * other app, that does not cover the whole screen. Inside the app the
 * full-screen alert is shown instead, so this window is hidden whenever the
 * app is on screen.
 *
 * Needs "Display over other apps"; without it the alarm sound and
 * vibration still play. The window shows no personal data, never takes the
 * keyboard focus and lets touches outside it reach the app underneath.
 * Its button acknowledges the alert exactly like the in-app button.
 */
object AlertOverlay {
    const val NONE = 0
    const val EARLY = 1
    const val CRITICAL = 2

    private val main = Handler(Looper.getMainLooper())

    /** Current alert level, as reported by Dart. */
    @Volatile
    private var level = NONE
    private var shownLevel = NONE
    private var view: View? = null

    /** Called when the driver presses the window's button. */
    @Volatile
    var onAcknowledge: (() -> Unit)? = null

    /** New alert level from Dart; shows/updates/hides the window. */
    fun setLevel(c: Context, newLevel: Int) {
        level = if (newLevel in NONE..CRITICAL) newLevel else NONE
        main.post { sync(c.applicationContext) }
    }

    /** App came to the screen or left it. */
    fun onVisibilityChanged(c: Context) {
        main.post { sync(c.applicationContext) }
    }

    private fun sync(app: Context) {
        val want = if (ActivityRecognitionReceiver.appVisible) NONE else level
        if (want == shownLevel && (want == NONE) == (view == null)) return
        hide(app)
        if (want != NONE && DrivePromptOverlay.canShow(app)) show(app, want == CRITICAL)
    }

    private fun show(app: Context, critical: Boolean) {
        val wm = app.getSystemService(WindowManager::class.java) ?: return
        val ar = app.resources.configuration.locales[0].language == "ar"
        fun dp(v: Int) = TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, v.toFloat(), app.resources.displayMetrics).toInt()
        val accent = Color.parseColor(if (critical) "#FF3B3B" else "#FF9F1C")

        val root = LinearLayout(app).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(16), dp(14), dp(16), dp(12))
            layoutDirection = if (ar) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#F2141C33"))
                cornerRadius = dp(20).toFloat()
                setStroke(dp(3), accent)
            }
            elevation = dp(12).toFloat()
        }
        root.addView(TextView(app).apply {
            text = when {
                critical && ar -> "خطر مرتفع!"
                critical -> "High danger!"
                ar -> "تنبيه النعاس المبكر"
                else -> "Early drowsiness warning"
            }
            setTextColor(accent)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 22f)
            setTypeface(typeface, Typeface.BOLD)
            textAlignment = View.TEXT_ALIGNMENT_VIEW_START
        })
        root.addView(TextView(app).apply {
            text = when {
                critical && ar -> "يرجى التوقف فوراً. سيتم الاتصال بالطوارئ إذا لم تستجب."
                critical -> "Please stop now. Emergency contacts will be alerted if you don't respond."
                ar -> "خذ استراحة قصيرة في مكان آمن"
                else -> "Take a short break in a safe place"
            }
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f)
            textAlignment = View.TEXT_ALIGNMENT_VIEW_START
            setPadding(0, dp(4), 0, dp(10))
        })
        root.addView(Button(app).apply {
            text = when {
                critical && ar -> "توقف الآن"
                critical -> "Stop now"
                ar -> "حسناً"
                else -> "OK"
            }
            isAllCaps = false
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 18f)
            setTypeface(typeface, Typeface.BOLD)
            setTextColor(Color.WHITE)
            background = GradientDrawable().apply {
                cornerRadius = dp(16).toFloat()
                setColor(accent)
            }
            minHeight = dp(56)
            setOnClickListener {
                level = NONE
                hide(app)
                onAcknowledge?.invoke()
            }
        }, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT))

        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.BOTTOM
            y = dp(24)
            horizontalMargin = 0.03f
        }
        try {
            wm.addView(root, params)
            view = root
            shownLevel = if (critical) CRITICAL else EARLY
        } catch (e: Exception) {
            // Permission revoked meanwhile: the alarm still sounds.
            view = null
            shownLevel = NONE
        }
    }

    private fun hide(app: Context) {
        val v = view
        view = null
        shownLevel = NONE
        if (v != null) runCatching { app.getSystemService(WindowManager::class.java)?.removeView(v) }
    }
}
