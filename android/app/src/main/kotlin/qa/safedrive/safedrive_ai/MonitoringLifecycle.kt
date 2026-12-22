package qa.safedrive.safedrive_ai

import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.LifecycleOwner
import androidx.lifecycle.LifecycleRegistry

/**
 * The lifecycle MainActivity hands to plugins (the camera plugin binds the
 * camera to it).
 *
 * It follows the activity's real lifecycle, except while attention
 * monitoring is on ([keepAlive]): then leaving the app (another app in
 * front, screen locked) does not move it below RESUMED, so the camera keeps
 * delivering frames and drowsiness is still detected in the background.
 * Android allows this because the camera is held by our foreground service
 * of type "camera", started while the app was on screen; the system shows
 * its camera-in-use indicator and the ongoing notification the whole time.
 *
 * It always follows the activity to DESTROYED, and drops back to the real
 * state as soon as monitoring stops, so the camera is released.
 */
class MonitoringLifecycle(owner: LifecycleOwner, private val real: Lifecycle) {
    val registry = LifecycleRegistry(owner)

    var keepAlive: Boolean = false
        set(value) {
            field = value
            sync()
        }

    init {
        real.addObserver(LifecycleEventObserver { _, _ -> sync() })
    }

    private fun sync() {
        val realState = real.currentState
        val current = registry.currentState
        if (current == Lifecycle.State.DESTROYED) return
        registry.currentState = target(realState, current, keepAlive)
    }

    companion object {
        /** Pure rule (unit-tested): the state plugins should see. */
        fun target(real: Lifecycle.State, current: Lifecycle.State, keepAlive: Boolean): Lifecycle.State {
            if (real == Lifecycle.State.DESTROYED) return Lifecycle.State.DESTROYED
            if (!keepAlive) return real
            // Never go down while monitoring; still follow the activity up.
            return if (real.isAtLeast(current)) real else current
        }
    }
}
