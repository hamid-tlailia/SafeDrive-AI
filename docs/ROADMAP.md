# SafeDrive AI: remaining risks and roadmap (after v1.3.0)

Status words: **Feasible** (can be built and tested on the phone), **Research** (possible, but
accuracy must be proven with data before any alert relies on it), **Not feasible**.

## 1. Remaining risks and how to close them

| # | Risk | Fix | Effort | Needs |
|---|---|---|---|---|
| R1 | No device validation of v1.3.0 | Run `docs/TESTING.md §2c`, share the diagnostic report; adjust only from measured data | Your test session | Your phone |
| R2 | Driver vs passenger not distinguishable | (a) When a trip is auto-confirmed, notification with **"I'm a passenger"** → no alerts for this trip. (b) Optional "my car" Bluetooth pairing: car connected ⇒ likely driver. (c) Manual trips stay driver-confirmed | (a) small, (b) medium | (b) needs `BLUETOOTH_CONNECT` (new permission, your approval) |
| R3 | Trip database not encrypted | Replace `sqflite` with `sqflite_sqlcipher`; 256-bit key generated once and kept in Android Keystore (`flutter_secure_storage`); migration: copy → `sqlcipher_export` into new file → verify row counts and checksums → atomic swap → keep plaintext backup only until verified, then delete; rollback on any failure; tests with a real old DB file | ~1 day + device test | New native dependency (your approval) |
| R4 | Samsung kills the background service | Settings → "Background reliability" card: explains Samsung "Never sleeping apps" and opens the system battery-optimization screen (`ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS`, no new permission); shows current status | small | — |
| R5 | Blinks possibly under-counted | Use your 60 s blink count (D5/R1) vs the report's `bpm`; per-user calibration of the eye-open threshold during the first minute of each trip (already have an EAR baseline) | small after data | Your measurement |
| R6 | Jam longer than 15 min may end the trip | Before ending while IN_VEHICLE is still reported: notification "Is your trip still running?" with Continue / End; also do not end while a face is tracked in driving position | small | — |
| R7 | iOS untested and limited | Needs a Mac, Xcode, Apple developer account. iOS cannot send SMS automatically (user must tap Send) and cannot run the camera in the background | large | Mac + account |
| R8 | Google Play | `SEND_SMS` / `CALL_PHONE` are restricted on Play; fine for sideloading. Publishing would need a policy exception or user-tap SMS | — | Decision if you publish |

## 2. Proposals

### 2.1 AI (on-device only)
The app already uses on-device AI (Google ML Kit face landmarks). Useful next steps:
1. **Personal baseline** (Feasible): learn each driver's normal eye openness, blink rate and head
   pose during the first minutes of a trip; alerts compare against the driver, not a fixed number.
2. **Temporal drowsiness model** (Research): a small TFLite model over 30–60 s sequences of
   eye/mouth/head signals, trained on public drowsiness datasets (e.g. NTHU-DDD, UTA-RLDD).
   It may add only *early* (orange) warnings after it beats the current rules on held-out data;
   red stays rule-based (prolonged closure).
3. **No cloud AI / chatbot** for detection: latency, privacy (face data) and offline use rule it out.

### 2.2 Fatigue without the camera facing the driver
- **Trip-fatigue reminders** (Feasible): continuous driving > 2 h, or driving between 02:00 and 06:00
  → "take a break" reminder. Well established; no camera needed.
- **Vehicle behaviour from phone sensors** (Research, orange-level hint only): a mounted phone can
  measure the car's yaw rate (gyroscope) and lateral acceleration. Drowsy driving shows a typical
  pattern: long smooth drift then a sharp correction, repeated ("weaving"). This can raise
  "possible weaving" as one piece of evidence. It cannot see the road, so it cannot tell a lane
  change or curve from a drift with certainty; it must never trigger red on its own.
- **Smartwatch heart rate** (Research): research-grade only; not reliable enough for alerts.

### 2.3 Lane departure / heading towards a wall or off the road
- **GPS alone: Not feasible.** Phone GPS error is 3–10 m, wider than a lane; it cannot know where
  the kerb or a wall is.
- **Rear camera facing the road** (Feasible, larger project): lane-line detection and forward
  objects with an on-device model, like dash-cam ADAS apps. Constraint: the phone must face the road,
  so it cannot watch the driver at the same time unless the device supports **concurrent front+back
  cameras** (Android `getConcurrentCameraIds`; must be checked on the S25 Ultra). Heavier battery and
  heat load. Alternative: a second old phone as a road-facing camera.
- Map-based: knowing the road geometry (OpenStreetMap) + GPS can say "approaching a sharp curve too
  fast", but not "drifting toward the wall".

### 2.4 Satellite "360° camera" view of the car
**Not feasible.** Satellites do not provide live video of a moving car: commercial imagery is
taken minutes to days apart, at best ~30 cm per pixel (a car is a few pixels), and it cannot be
pointed at one car on demand. Live 360° views come from cameras mounted on the car itself
(manufacturer surround-view, or a 360° dash cam). A realistic option is to show the trip on a
map (already available) or integrate a Wi-Fi dash cam later.

## 3. Suggested order
1. R1 device test round (blocks everything else).
2. R4 battery guidance, R6 jam prompt, R2(a) passenger button, R5 calibration.
3. Trip-fatigue reminders (2.2).
4. R3 SQLCipher migration (with your approval of the dependency).
5. Weaving detection as an orange hint, after collecting real trip data in diagnostics.
6. Road-facing camera ADAS only if concurrent cameras work on the S25 Ultra.
