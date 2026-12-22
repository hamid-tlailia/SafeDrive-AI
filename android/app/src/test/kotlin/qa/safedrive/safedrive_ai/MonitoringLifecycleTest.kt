package qa.safedrive.safedrive_ai

import androidx.lifecycle.Lifecycle.State
import org.junit.Assert.assertEquals
import org.junit.Test

class MonitoringLifecycleTest {
    private fun t(real: State, current: State, keep: Boolean) = MonitoringLifecycle.target(real, current, keep)

    @Test
    fun withoutMonitoringFollowsTheActivity() {
        assertEquals(State.STARTED, t(State.STARTED, State.RESUMED, false))
        assertEquals(State.CREATED, t(State.CREATED, State.RESUMED, false))
    }

    @Test
    fun monitoringKeepsCameraLifecycleResumedInBackground() {
        // App leaves the screen (onPause, onStop): plugins stay RESUMED.
        assertEquals(State.RESUMED, t(State.STARTED, State.RESUMED, true))
        assertEquals(State.RESUMED, t(State.CREATED, State.RESUMED, true))
    }

    @Test
    fun monitoringStillFollowsTheActivityUp() {
        assertEquals(State.RESUMED, t(State.RESUMED, State.CREATED, true))
        assertEquals(State.STARTED, t(State.STARTED, State.CREATED, true))
    }

    @Test
    fun destroyAlwaysWins() {
        assertEquals(State.DESTROYED, t(State.DESTROYED, State.RESUMED, true))
        assertEquals(State.DESTROYED, t(State.DESTROYED, State.RESUMED, false))
    }

    @Test
    fun stoppingMonitoringInBackgroundReleasesTheCamera() {
        // Monitoring turned off while the app is stopped: drop to the real state.
        assertEquals(State.CREATED, t(State.CREATED, State.RESUMED, false))
    }
}
