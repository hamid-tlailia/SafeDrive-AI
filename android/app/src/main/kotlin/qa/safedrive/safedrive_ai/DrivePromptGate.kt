package qa.safedrive.safedrive_ai

/**
 * Decides when the "Looks like you started driving" prompt may be posted
 * while the app is not on screen.
 *
 * In the background the app has no GPS speed (no background-location
 * permission), so one "in vehicle" reading from activity recognition is not
 * enough: a phone shaken and tilted in a game, or a car idling with the
 * engine on, can produce it. The prompt therefore needs a sustained streak
 * of confident "in vehicle" readings, and anything that contradicts driving
 * (still, on foot, bicycle, or the phone being tilted/handled) restarts it.
 *
 * Pure logic (no Android types) so it is unit-tested on the JVM.
 */
data class VehicleStreak(val since: Long = 0L, val last: Long = 0L, val count: Int = 0)

object DrivePromptGate {
    /** Minimum confidence (0..100) for an "in vehicle" reading to count. */
    const val VEHICLE_CONF = 75

    /** A contradicting reading at or above this confidence breaks the streak. */
    const val CONTRA_CONF = 50

    /** The streak must last this long… */
    const val MIN_DURATION_MS = 3 * 60_000L

    /** …with at least this many confident readings (updates come every ~15 s). */
    const val MIN_READINGS = 8

    /** A gap longer than this without a vehicle reading restarts the streak. */
    const val MAX_GAP_MS = 60_000L

    enum class Kind { VEHICLE, STILL, FOOT, BICYCLE, TILTING, UNKNOWN }

    /**
     * Updates the streak with one reading. [tiltingConf] is the confidence of
     * TILTING in the same result (0 if absent): a tilted phone is being
     * handled (games, messages), which is not evidence of driving.
     */
    fun update(s: VehicleStreak, kind: Kind, conf: Int, tiltingConf: Int, now: Long): VehicleStreak {
        if (tiltingConf >= CONTRA_CONF) return VehicleStreak()
        return when (kind) {
            Kind.VEHICLE ->
                if (conf < VEHICLE_CONF) s
                else if (s.since == 0L || now - s.last > MAX_GAP_MS) VehicleStreak(now, now, 1)
                else s.copy(last = now, count = s.count + 1)
            Kind.STILL, Kind.FOOT, Kind.BICYCLE, Kind.TILTING ->
                if (conf >= CONTRA_CONF) VehicleStreak() else s
            Kind.UNKNOWN -> s
        }
    }

    /** True when the streak is long and dense enough to ask the driver. */
    fun shouldPrompt(s: VehicleStreak, now: Long): Boolean =
        s.since != 0L &&
            now - s.last <= MAX_GAP_MS &&
            now - s.since >= MIN_DURATION_MS &&
            s.count >= MIN_READINGS
}
