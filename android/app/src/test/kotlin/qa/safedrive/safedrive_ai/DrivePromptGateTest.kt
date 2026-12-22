package qa.safedrive.safedrive_ai

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import qa.safedrive.safedrive_ai.DrivePromptGate.Kind

class DrivePromptGateTest {
    private val step = 15_000L // activity updates every 15 s

    private fun run(vararg readings: Triple<Kind, Int, Int>): Pair<VehicleStreak, Long> {
        var s = VehicleStreak()
        var t = 1_000_000L
        for ((k, c, tilt) in readings) {
            t += step
            s = DrivePromptGate.update(s, k, c, tilt, t)
        }
        return s to t
    }

    private fun vehicle(n: Int, conf: Int = 90, tilt: Int = 0) = Array(n) { Triple(Kind.VEHICLE, conf, tilt) }

    @Test
    fun singleConfidentVehicleReadingDoesNotPrompt() {
        val (s, t) = run(*vehicle(1))
        assertFalse(DrivePromptGate.shouldPrompt(s, t))
    }

    @Test
    fun twoMinutesOfVehicleIsNotEnough() {
        val (s, t) = run(*vehicle(8)) // 7 intervals = 105 s
        assertFalse(DrivePromptGate.shouldPrompt(s, t))
    }

    @Test
    fun sustainedVehicleForThreeMinutesPrompts() {
        val (s, t) = run(*vehicle(14)) // 13 intervals = 195 s
        assertTrue(DrivePromptGate.shouldPrompt(s, t))
    }

    @Test
    fun gamingTiltingNeverPrompts() {
        // Game: "in vehicle" readings mixed with a tilted, handled phone.
        val r = (0 until 40).map { i ->
            if (i % 4 == 3) Triple(Kind.TILTING, 70, 70) else Triple(Kind.VEHICLE, 85, 0)
        }.toTypedArray()
        val (s, t) = run(*r)
        assertFalse(DrivePromptGate.shouldPrompt(s, t))
    }

    @Test
    fun vehicleReadingWithHighTiltingConfidenceBreaksTheStreak() {
        val (s, t) = run(*vehicle(13), Triple(Kind.VEHICLE, 80, 60))
        assertFalse(DrivePromptGate.shouldPrompt(s, t))
    }

    @Test
    fun idlingCarWithStillReadingsNeverPrompts() {
        // Engine on, parked: activity recognition alternates vehicle/still.
        val r = (0 until 40).map { i ->
            if (i % 5 == 4) Triple(Kind.STILL, 80, 0) else Triple(Kind.VEHICLE, 80, 0)
        }.toTypedArray()
        val (s, t) = run(*r)
        assertFalse(DrivePromptGate.shouldPrompt(s, t))
    }

    @Test
    fun lowConfidenceVehicleDoesNotCount() {
        val (s, t) = run(*vehicle(20, conf = 60))
        assertFalse(DrivePromptGate.shouldPrompt(s, t))
    }

    @Test
    fun longGapRestartsTheStreak() {
        var s = VehicleStreak()
        var t = 0L
        repeat(10) { t += step; s = DrivePromptGate.update(s, Kind.VEHICLE, 90, 0, t) }
        t += 120_000L // two minutes with no reading
        s = DrivePromptGate.update(s, Kind.VEHICLE, 90, 0, t)
        assertFalse(DrivePromptGate.shouldPrompt(s, t))
    }

    @Test
    fun lowConfidenceUnknownReadingsAreTolerated() {
        val r = (0 until 16).map { i ->
            if (i == 8) Triple(Kind.UNKNOWN, 30, 0) else Triple(Kind.VEHICLE, 90, 0)
        }.toTypedArray()
        val (s, t) = run(*r)
        assertTrue(DrivePromptGate.shouldPrompt(s, t))
    }
}
