package qa.safedrive.safedrive_ai

import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView

/**
 * "Looks like you started driving — turn on attention tracking?" as a small
 * window at the bottom of the screen, over whatever app is open. Needs the
 * "Display over other apps" permission; without it the caller falls back to
 * the notification.
 *
 * - Small and non-modal: touches outside it go to the app underneath, and it
 *   never takes the keyboard focus (FLAG_NOT_FOCUSABLE / NOT_TOUCH_MODAL).
 * - Shows no personal data.
 * - Closes by itself after [AUTO_HIDE_MS]; the caller then posts the
 *   notification so the question is not lost.
 */
object DrivePromptOverlay {
    private const val AUTO_HIDE_MS = 45_000L

    private val main = Handler(Looper.getMainLooper())
    private var view: View? = null
    private var timeout: Runnable? = null

    fun canShow(c: Context): Boolean =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && Settings.canDrawOverlays(c)

    /**
     * Shows the window. [onYes] / [onNo] run when the driver answers;
     * [onTimeout] when the window closes unanswered. Returns false if it
     * could not be shown (no permission, or the system refused).
     */
    fun show(c: Context, ar: Boolean, onYes: () -> Unit, onNo: () -> Unit, onTimeout: () -> Unit): Boolean {
        if (!canShow(c)) return false
        val app = c.applicationContext
        val wm = app.getSystemService(WindowManager::class.java) ?: return false
        hide(app)

        fun dp(v: Int) = TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, v.toFloat(), app.resources.displayMetrics).toInt()

        val root = LinearLayout(app).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(16), dp(14), dp(16), dp(10))
            layoutDirection = if (ar) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#F2141C33"))
                cornerRadius = dp(20).toFloat()
                setStroke(dp(2), Color.parseColor("#22D3EE"))
            }
            elevation = dp(10).toFloat()
        }
        root.addView(TextView(app).apply {
            text = if (ar) "يبدو أنك بدأت القيادة" else "Looks like you started driving"
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 18f)
            setTypeface(typeface, android.graphics.Typeface.BOLD)
            textAlignment = View.TEXT_ALIGNMENT_VIEW_START
        })
        root.addView(TextView(app).apply {
            text = if (ar) "هل تريد تفعيل تتبع الانتباه؟" else "Turn on attention tracking?"
            setTextColor(Color.parseColor("#B8C2D9"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
            textAlignment = View.TEXT_ALIGNMENT_VIEW_START
            setPadding(0, dp(2), 0, dp(8))
        })
        val row = LinearLayout(app).apply { orientation = LinearLayout.HORIZONTAL }
        fun button(label: String, filled: Boolean, action: () -> Unit) = Button(app).apply {
            text = label
            isAllCaps = false
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f)
            setTextColor(if (filled) Color.parseColor("#06202A") else Color.WHITE)
            background = GradientDrawable().apply {
                cornerRadius = dp(14).toFloat()
                if (filled) setColor(Color.parseColor("#22D3EE")) else setStroke(dp(1), Color.parseColor("#6B7891"))
            }
            minHeight = dp(52)
            setOnClickListener {
                hide(app)
                action()
            }
        }
        val lp = { LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f).apply { marginStart = dp(4); marginEnd = dp(4) } }
        row.addView(button(if (ar) "ليس الآن" else "Not now", false, onNo), lp())
        row.addView(button(if (ar) "نعم، فعّل التتبع" else "Yes, turn on", true, onYes), lp())
        root.addView(row)

        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.BOTTOM
            x = 0
            y = dp(24)
            horizontalMargin = 0.03f
        }
        return try {
            wm.addView(root, params)
            view = root
            val t = Runnable {
                if (view === root) {
                    hide(app)
                    onTimeout()
                }
            }
            timeout = t
            main.postDelayed(t, AUTO_HIDE_MS)
            true
        } catch (e: Exception) {
            // BadTokenException / SecurityException: permission revoked meanwhile.
            view = null
            false
        }
    }

    fun hide(c: Context) {
        timeout?.let { main.removeCallbacks(it) }
        timeout = null
        val v = view ?: return
        view = null
        runCatching { c.applicationContext.getSystemService(WindowManager::class.java)?.removeView(v) }
    }

    /** Opens MainActivity to start monitoring, with the one-time [token]. */
    fun openApp(c: Context, token: String) {
        c.startActivity(
            Intent(c, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                .putExtra(MainActivity.EXTRA_ACTION, MainActivity.ACTION_START_MONITORING)
                .putExtra(MainActivity.EXTRA_TOKEN, token)
        )
    }
}
