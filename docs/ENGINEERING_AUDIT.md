# SafeDrive AI: Engineering Audit & Validation Report (v1.2.0)

Status (v1.2.0): **device round 1 received.** On the Galaxy S25 Ultra the camera → ML Kit → tracker
stages PASS, and the user confirmed that the alert screen appeared and the alarm was heard. The user
also reported a UX defect (orange → red within a second for one 3 s closure); v1.2.0 replaces that
policy (§11). The v1.2.0 policy, profile, contact picker, floating controls and light theme are
**not yet tested on the device**.

## 1. Reported problem

Stationary test on a Galaxy S25 Ultra (v1.0.0). Eyes deliberately closed. No alert.

What the screenshots show:
- **Monitoring screen:** camera preview visible, chip says "calibrating…", **FPS 0**, every metric "—".
- **Dashboard:** "camera not enabled" while a session was active. Later: "tracking unavailable" / "no face".
- **Dashboard ring:** it covers the second line of the tagline.

Reading the code for those states:
- "Calibrating" on the monitoring screen means tracking is `notStarted`.
- In v1.0.0 the dashboard showed "no face" for `notStarted` as well.

So every screenshot is consistent with one fact: **the tracker never received a single
processed frame.** The detection logic was never reached.

## 2. Pipeline audit (camera → alert)

| Stage | Finding | Severity | Fix |
|---|---|---|---|
| Frame processing (`_onFrame`) | Any ML Kit exception was swallowed by `catch (_) {}`, with no counter, no error and no state change. If ML Kit fails on every frame, the app shows "calibrating" with FPS 0 forever. That matches the screenshot exactly. | **Critical** | Every failure is counted and its error text kept. After ~3 s of consecutive failures the camera goes to `error` with code `frame_processing_failed`. Shown in diagnostics. |
| Frame conversion | One unconvertible frame set the camera to `error` permanently, while the stream kept running. The dashboard then showed "camera off" next to a live preview. | High | Per-frame failures are counted, not fatal. A 3-plane YUV_420_888 to NV21 repack is added instead of dropping the frame. |
| Release shrinking (R8 full mode, AGP 9) | ML Kit uses reflection (component registrars) and calls Java from native code. R8 shrank and renamed ML Kit classes. ML Kit's own keep rules were applied, but compatibility with full mode is unproven. | High (unverified) | Explicit keep rules for ML Kit (`android/app/proguard-rules.pro`). This removes the hypothesis at a small size cost. |
| Rotation | 270° (from CameraX `sensorRotationDegrees`, portrait) matches ML Kit's documented formula. A wrong rotation would give "no face" forever, and that cannot be ruled out without the device. | Medium (unverified) | Rotation probing. Until the first face is found, every 2 s without a face tries the next candidate angle; once a face is found, that angle is locked. Shown in diagnostics. |
| Eye openness fusion | Openness was the **average** of ML Kit's eye-open classifier and a contour EAR ratio. ML Kit's eye contours often do not collapse when the eyes are shut. Example: classifier 0.05 and contour 0.70 average to 0.375, which is above the 0.35 "closed" threshold, so the eyes were never counted as closed. **Reproduced by a unit test: closure stayed at 0 ms after 3 s of "closed".** | **Critical** | The classifier (mean of both eyes) is the primary signal. EAR against the baseline is used only when the classifier gives no output. The threshold (0.35) is unchanged. |
| Closure timing | Closure duration was `now − closureStart`. Frames with no face, inside the 2 s tracking grace window, kept extending it. Test: 0.5 s closed then face lost gave a **critical alert from missing data**. | **Critical** | Duration runs only between measured closed frames. Missing frames never extend it. |
| Quality score | Quality multiplied in a yaw penalty. At ≥ ~40° yaw (looking away), tracking became "unavailable", so the distraction alert could never fire on a device. | High | Quality = face size × eye-data availability. The tracker marks eyes "not measurable" at large yaw, but head pose stays tracked. |
| Engine: distraction | Looking away (already 3 s, time-qualified) also had to wait 3 s of "persistence", so ~6 s in total. | Medium | Treated like prolonged closure (already time-qualified). Thresholds are unchanged. |
| Alarm delivery | `startAlarm` returned nothing and errors were swallowed. A silent alarm (ALARM stream volume 0) or a failed AudioTrack was invisible. | High | Native code now reports: sound playing, ALARM volume and max, ringer mode, vibration started, errors. Recorded per alert and shown in diagnostics. |
| UI delivery | The alert overlay is derived from engine state, but there was no proof it was displayed. | Medium | `AlertHost` records which overlay it builds (`ui: overlay none -> critical`). |
| Dashboard status | `notStarted` was shown as "no face"; a camera `error` was shown as "camera off". | Medium | The real state is shown: calibrating / low quality / no face / camera error. |
| Dashboard layout | The ring was positioned independently of the header. At a larger system font (Samsung default) it covered the tagline. Reproduced at 130% text scale. | Low | The ring follows the header in the layout flow. Re-rendered at 412×891, 130% text, ar+en: no overlap, no overflow. |
| Session gating | Checked: alerts are **not** gated on driving state. Detection works while stationary. | — | none needed |

Thresholds were **not** changed:
- closed below 0.35
- early alert at 1.0 s closed
- critical alert at 2.0 s closed
- PERCLOS 15% / 30%

## 3. Diagnostic mode

Build flag: `--dart-define=SAFEDRIVE_DIAGNOSTICS=true`.
- The production APK does not contain it. Verified: 0 diagnostic strings in the production `libapp.so`, 2 in the diagnostic build.
- Entry points: a bug icon on the monitoring screen, and Settings → About → Diagnostics.

Live real values shown:
- **Camera:** state, error code, preview size, sensor orientation, rotation used (probing or locked).
- **Frames:** format and raw code, plane count, size and bytes, frames received and processed, analysis FPS, ML Kit latency, conversion failures, detector errors, last error text.
- **Face:** faces in the frame, no-face streak, face width, eye-open probability L/R, EAR L/R, MAR, yaw/pitch/roll, quality vs minimum.
- **Tracker:** tracking status, eyes measurable, EAR baseline, EAR ratio, openness and its source, closure ms, PERCLOS, blinks per minute, long closures, yawns/nods, head state.
- **Engine:** level, active alert, reasons, escalation, last alert raised.
- **Delivery:** overlay currently shown, number of alarms started, native alarm report (audible or not).
- **Event log:** state transitions and errors only.

Actions: start/stop monitoring, test early/critical sound, stop sound, **share report** (plain text through the Android share sheet).

Privacy of the report:
- It contains no images, names, phone numbers, locations or message text.
- The log lives in memory only and is never written to disk.

## 4. Automated tests (this release)

- `flutter analyze`: no issues.
- `flutter test`: **86 passed, 0 failed** (66 before this round + 20 new).

New tests:
- `test/unit/eye_closure_scenarios_test.dart` (16 tests). Full tracker + engine at 12 fps with the shipped thresholds:
  - eyes open continuously
  - natural blinking for 120 s (no alert)
  - rapid repeated blinking (no critical)
  - eyes closed 1 s / 2 s / 3 s (early / critical / critical)
  - **classifier-closed with lagging contour** (the root-cause case)
  - closed from the first frame
  - EAR-only fallback
  - one eye closed (not counted)
  - face lost (never counted as closure)
  - poor quality (unavailable, no alert)
  - closure then face lost (no extrapolated alert)
  - looking down 3 s (critical)
  - looking sideways 4 s (early)
  - three yawns (early)
- `test/unit/image_convert_test.dart` (3 tests): YUV to NV21 with padding and strides, truncated planes rejected, rotation candidate order.
- `test/widget/alert_flow_test.dart`, new test: real `SessionController` + face samples lead to the engine going critical, a native `startAlarm(critical)` call, an audible report recorded, and the `CriticalAlertScreen` on screen.

Before the fix, 3 of the new scenarios failed on the v1.0.0 logic. That failure is the evidence for the root causes in §2.

Low light and glasses cannot be simulated honestly. Their effect (a lower classifier
confidence, or no face) is covered by the quality and face-lost tests. The real behaviour
must be measured on the device.

## 5. Feature status (PASS = verified on the physical device)

| Feature | Automated | Device | Status |
|---|---|---|---|
| Camera → ML Kit frame pipeline | conversion unit tests | report R1: 419 processed, 410 with a face, 0 errors, 10.5 fps | **PASS** |
| Face / eye measurement | unit scenarios | R1: prob L/R 0.99/1.00, EAR 0.32, quality 1.00 | **PASS** (eyes open, good light) |
| Prolonged eye-closure alert (critical acceptance criterion) | 16 scenarios + E2E widget test | R1 (v1.1.0): user saw the alert screen and heard the sound | **PASS** on v1.1.0; v1.2.0 policy NOT TESTED |
| Blink / PERCLOS / yawn / nod / head pose | unit scenarios | not yet | NOT TESTED |
| Alarm audible on the ALARM stream | report parsing tested | R1: user heard it | **PASS** (user report) |
| Alert overlay delivery | widget test | R1: user saw it | **PASS** (user report) |
| Driving detection (auto) | 8 unit tests | not yet | NOT TESTED |
| Manual start/stop | unit + widget | not yet | NOT TESTED |
| Crash detection + confirmation | 5 unit + widget | not testable safely | NOT TESTED (stationary drop test only) |
| SOS countdown / per-contact status | 8 unit + widget | not yet | NOT TESTED |
| Android SMS / call to a personal contact | none (native) | not yet | NOT TESTED |
| Trip history / settings persistence | 9 unit tests | not yet | NOT TESTED on device |
| Background / foreground service / boot | none | not yet | NOT TESTED |
| Dashboard layout at large font | render test 130% | your screenshot = FAIL before fix | Fixed; **NOT TESTED** on device |
| iOS | none | no Mac | NOT TESTED |

## 6. Security review (this release)

- **New code:**
  - The diagnostics log holds technical values only and is never persisted. Sharing it is user-initiated, through the system share sheet.
  - The diagnostics UI is compiled out of production builds (verified).
- **Permissions and exported components:** unchanged from 1.0.0, re-verified in the APK manifest:
  - no microphone or storage permissions;
  - exported components: `MainActivity`, `BootReceiver` (checks its action strictly), androidx `ProfileInstallReceiver` (DUMP-protected).
- **R8:** the keep rules only reduce shrinking for ML Kit. No security impact.
- **Trip database (SQLCipher):** intentionally **not migrated** in this round. It is unrelated to the critical bug, and a migration needs a safe plan:
  1. Generate a random key in Android Keystore (via `flutter_secure_storage`).
  2. Open the existing DB, `sqlcipher_export` into a new encrypted file inside a transaction, verify row counts, then atomically rename.
  3. Keep the plaintext file until verification passes, then securely delete it.
  4. On any failure, keep using the old DB and report.
  This is planned for after the detection pipeline passes on the device.
- **Network:** unchanged. Only the optional OpenStreetMap tiles; no analytics, no backend.
- **Dependencies:** no new dependencies added.

## 7. Remaining risks

1. Detection has not been proven on the device yet (the acceptance criterion is open).
2. Rotation and ML Kit-in-release hypotheses: fixed defensively, but they still need confirmation from the diagnostic report.
3. ML Kit's eye classifier with sunglasses or low light: expect "unavailable", not detection.
4. The trip DB is unencrypted (see §6).
5. iOS has never been built.

## 8. Deferred user requests

Started in v1.2.0 once alert delivery was confirmed on the device; see §11. All four are implemented
and tested automatically, but NOT yet tested on the device.

## 9. Files changed in this round

**New:**
- `lib/core/diagnostics/diag_log.dart`
- `lib/features/diagnostics/diagnostics_screen.dart`
- `lib/features/driver_monitoring/data/image_convert.dart`
- `android/app/proguard-rules.pro`
- `test/unit/eye_closure_scenarios_test.dart`
- `test/unit/image_convert_test.dart`
- `docs/ENGINEERING_AUDIT.md`

**Modified:**
- `camera_face_analyzer.dart`
- `attention_tracker.dart`
- `face_metrics.dart`
- `drowsiness_engine.dart`
- `session_controller.dart`
- `native_bridge.dart`
- `AlarmPlayer.kt`
- `NativeBridge.kt`
- `app.dart`
- `routes.dart`
- `dashboard_screen.dart`
- `monitoring_screen.dart`
- `settings_pages.dart`
- `app_info.dart`
- `pubspec.yaml`
- `build.gradle.kts`
- `test/widget/alert_flow_test.dart`
- `test/screenshots/screens_test.dart`
- `README.md`
- `docs/TESTING.md`
- `docs/FEATURE_REPORT.md`

## 10. Device evidence log

### Round 1: 2026-12-08, Galaxy S25 Ultra, diagnostic APK 1.1.0 (user report)

```
camera=running err=null preview=720x480 sensor=270 rot=270 locked=true
frame=nv21/17 planes=1 720x480 bytes=541392
received=1255 processed=419 withFace=410 fps=10.5 latency=45ms convFail=0 detErr=0 lastError=null
face: n=1 width=0.59 probL=0.99 probR=1.00 earL=0.319 earR=0.324 mar=0.03 yaw=-2 pitch=9 q=1.00
tracker: ok eyes=true base=0.309 ratio=1.00 open=0.99(classifier) closure=0ms perclos=0.06 bpm=1 long=1
engine: level=normal alert=   <- report truncated here
```

Conclusions:
- The frame format (single-plane NV21) and the rotation (270°, locked on the first candidate) were correct all along. They were **not** the 1.0.0 cause.
- The only behavioural change in the ML Kit call path between 1.0.0 (FPS 0) and 1.1.0 (0 errors) is the R8 keep rules. R8 full-mode shrinking of ML Kit is therefore the most probable 1.0.0 root cause. This is an inference by elimination; the 1.0.0 mapping was overwritten, so it is not proven directly.
- Measured blink rate is low (1–5/min, against a typical 10–20). A ~100–150 ms blink spans only 1–2 analysed frames at ~10 fps, so some blinks are likely missed. This affects blink and PERCLOS statistics, not the ≥1 s closure alerts. Re-check with test D5 (count your own blinks for 60 s). No threshold change without that evidence.
- Pending: the engine, delivery and log sections of the report; whether the alert was seen, heard and felt.

User follow-up (same round): "the alert screen appeared and I heard the sound, but it went from
orange straight to red". Alert delivery and audibility: **PASS** (user report, v1.1.0 diagnostic APK).

### Defect found in the share sheet

The shared report stopped at exactly 500 characters. Cause: `shareText` truncated its input to 500
characters (`NativeBridge.kt`, `AppDelegate.swift`). The cap is now 100 000 characters; the text is still
shared only through the system share sheet, at the user's request.

## 11. v1.2.0 changes

### 11.1 Drowsiness policy (user report: orange → red in about 1 s)

**Root cause (design, not a bug):** v1.1.0 raised *early* when one closure reached 1 s and *critical*
at 2 s. Any single closure longer than 2 s therefore showed orange, then red a second later. A single
deliberate closure (resting the eyes while parked) also triggered alerts.

**New policy** (`drowsiness_engine.dart`, `attention_tracker.dart`, `motion_context.dart`):

| Level | Triggers |
|---|---|
| none | one closure ≥ 1 s on its own (recorded as evidence, no alert) |
| early (orange) | accumulated evidence: ≥ 2 long closures (≥ 1 s) within 5 min (3 on low sensitivity), PERCLOS ≥ 15 % sustained, ≥ 3 yawns, ≥ 2 nods, distraction while moving |
| critical (red) | closure ≥ 2 s or head down **while moving or when motion is unknown**; or PERCLOS ≥ 30 %, ≥ 3 nods, or 3 combined early signals in any context |

- A dangerous closure while moving now goes **straight to red**. There is no orange step a second before.
- Thresholds were **not loosened**. The 2 s critical closure and the PERCLOS, yawn and nod values are unchanged. The only removal is the single-closure early warning; it is replaced by the repeated-closure rule.
- **Motion gating (fail-safe):** GPS speed ≥ 2.8 m/s held 8 s means moving. ≤ 1.5 m/s for ≥ 8 s with accuracy ≤ 2 m/s means stationary. Anything else, including a stale fix older than 10 s, means **unknown, which is treated like moving**. Only a *confirmed* stop suppresses the red alarm for closures, head-down and distraction. Those closures still count toward the orange fatigue warning.
- **Trade-off:** if GPS wrongly reported "stationary" while driving, a single long closure would not sound red. This is mitigated by the accuracy gate, 8 s persistence and the stale-fix fallback. PERCLOS and nod criticals are never suppressed by motion. For parked testing, the diagnostic build has a "treat vehicle as moving" switch; production builds compile it out.
- Tests: `drowsiness_engine_test.dart` (5 new policy tests), `eye_closure_scenarios_test.dart` (single closure, two within 5 min, 6 min apart, 2–3 s moving, unknown, stationary), `motion_context_test.dart` (6).

### 11.2 User requests implemented

| Request | Implementation | Automated test | Device |
|---|---|---|---|
| Light theme, automatic switching | `AppThemeVariant.system/light`, palette switches with phone brightness, rebuild without losing navigation. Default = automatic (new key `theme2`; old stored theme ignored once) | `theme_mode_test.dart` (3), screenshots in light + dark, ar + en, 130 % text | NOT TESTED |
| Floating start/stop | `PinnedActionBar` on Dashboard and Monitoring: the button stays above the bottom bar while content scrolls | screenshots | NOT TESTED |
| Footer Settings → Profile; info at first launch, editable | `OnboardingScreen` (shown only when the profile store was read and is empty), `ProfileScreen` (view, edit, opt-in SOS sharing, delete with confirmation); top-right gear opens Settings | `driver_profile_test.dart` (5), `profile_flow_test.dart` (2) | NOT TESTED |
| Add contacts from the phone | System contact picker (`ACTION_PICK` on phone numbers; `CNContactPickerViewController` on iOS); **no READ_CONTACTS permission** (verified in the APK manifest); picked numbers are cleaned, then pass the same validation as manual entry | `emergency_workflow_test.dart` (+1) | NOT TESTED |

### 11.3 Security review (v1.2.0)

- **Profile data** (name, birth year, blood type, vehicle, medical notes) is personal and health-related:
  - stored only in `flutter_secure_storage` (Keystore/Keychain), never in SharedPreferences, logs or the trip DB;
  - validated on input and again on load (length limits, control characters rejected, blood type from a fixed list, plausible birth year); a tampered store is dropped field by field;
  - included in emergency SMS **only** if the user enables "include in emergency messages" (default off);
  - can be deleted from the Profile tab.
- **Contact picker:** the app receives only the one contact the user selects, through the system UI. No contacts permission and no bulk access. Name is capped at 60 characters and number at 32, then cleaned and validated.
- **Share cap:** raised to 100 000 characters. Still user-initiated via the share sheet; the diagnostics report contains no personal data (no profile, no contacts).
- **Diagnostics:** compiled out of production; verified on the 1.2.0 production APK (0 diagnostic strings, against 3 in the diagnostic APK).
- **Dependencies:** none added.

### 11.4 Remaining risks (v1.2.0)

1. The new policy, light theme, profile and picker are untested on the device.
2. The motion gate depends on GPS quality. Under a bridge or in a tunnel it becomes "unknown", which fails safe to red.
3. Blink rate is still possibly under-counted at about 10 fps (awaiting test D5).
4. The trip DB is still unencrypted (SQLCipher plan in §6).
5. iOS has not been compiled (the Swift picker code is unverified).

### 11.5 Files (v1.2.0)

New:
- `lib/features/drowsiness/domain/motion_context.dart`
- `lib/features/profile/domain/driver_profile.dart`
- `lib/features/profile/data/profile_repository.dart`
- `lib/features/profile/presentation/profile_screens.dart`
- Tests: `test/unit/motion_context_test.dart`, `test/unit/driver_profile_test.dart`, `test/unit/theme_mode_test.dart`, `test/widget/profile_flow_test.dart`

Modified:
- Drowsiness: `drowsiness_config.dart`, `drowsiness_engine.dart`, `attention_tracker.dart`, `alert_screens.dart`, `session_controller.dart`, `monitoring_screen.dart`, `diagnostics_screen.dart`
- Contacts: `NativeBridge.kt`, `MainActivity.kt`, `AndroidManifest.xml`, `AppDelegate.swift`, `native_bridge.dart`, `emergency_models.dart`, `settings_pages.dart`
- Profile: `app_controller.dart`, `emergency_workflow.dart`, `app.dart`
- Theme: `app_theme.dart`, `app_settings.dart`, and the widgets that used compile-time colours (const removed only)
- Floating controls: `glow_widgets.dart`, `dashboard_screen.dart`, `monitoring_screen.dart`
- l10n ARB files, `pubspec.yaml`, `app_info.dart` (1.2.0+3), docs



## 12. v1.3.0: driving-session gate (focused engineering correction)

### 12.1 Root causes of drowsiness alarms outside a drive
1. `SessionController._onFaceSample` fed every camera sample to the drowsiness engine with **no session
   check**: opening Monitoring while parked was enough to arm alerts.
2. Motion `unknown` (no GPS fix, indoors) was treated as **moving** (fail-safe), so a parked closure
   could go red.
3. Fatigue evidence (long closures, PERCLOS window, yawns, nods) **persisted** across parked time and
   across sessions; parked closures counted toward the next orange.
4. `stopMonitoring` cleared the UI alert but **not the engine**; a stale critical state kept escalating
   and could restart the alarm.
5. `DrivingDetector` could confirm driving from IN_VEHICLE (score 0.55) + vibration (0.1) ≥ 0.6 with
   **no speed at all**: sitting in a stationary car with the engine running could start a trip.

### 12.2 New logic
- **Separation**: face monitoring (camera) ≠ vehicle motion (GPS MotionContext) ≠ driving session
  (`DrivingStatus.isDriving`: driving or stopping, auto or manual) ≠ alert authorization (`AlertGate`).
- **Gate** (`DrowsinessEngine.update(s, sessionActive:)`): no session → engine `reset()` and
  `gate = noSession`, level normal (or unavailable if no face). Session + no tracking →
  `trackingUnavailable` (never drowsiness). Session + tracking → `authorized`. Sensitivity presets only
  change thresholds after the gate.
- **Evidence reset**: `AttentionTracker.resetEvidence()` + engine reset at session start and end
  (EAR baseline and calibrated pose are kept). Session end also stops the alarm and clears the overlay
  (`_clearAlerts`); a running emergency countdown is not cancelled by it.
- **Policy inside a session** (thresholds unchanged): orange = repeated closures, PERCLOS with
  coverage, yawns, nods, combined indicators. Red = prolonged closure / head-down ≥ 2 s while moving or
  motion unknown, or severe combined evidence. Stationary inside a session (lights): no red for a single
  closure; closures still count toward orange. Wording says "eye closure", not a medical diagnosis.
- **Driving detector**: IDLE → CANDIDATE → DRIVING ⇄ STOPPING → ENDED (held 60 s, then IDLE).
  Start needs fresh accurate GPS speed (accuracy ≤ 3 m/s, age ≤ 5 s): IN_VEHICLE ≥ 60 % and ≥ 15 km/h
  for 30 s of evidence, or speed only ≥ 25 km/h for 60 s. Evidence gaps ≤ 10 s tolerated, but gap time
  does not count. Walking/running/cycling in the recent past blocks starts below 35 km/h. Vibration is
  diagnostic only. Stop < 6 km/h → STOPPING; resume ≥ 10 km/h. End: 300 s stopped (900 s if still
  IN_VEHICLE: jam), 45 s walking, or 600 s GPS lost without vehicle activity (tunnel tolerated).
  Manual trips end only manually; a manual stop suppresses auto-restart until 60 s stationary.
  Progress capped at 99 % while CANDIDATE; confidence shown separately (low/medium/high).
- **Limitation**: driver vs passenger (bus, taxi, passenger seat) cannot be distinguished by phone
  sensors. A passenger with the app open will get a trip; the alerts then depend on the camera seeing a
  face with eyes closed.
- **Emergency outcome**: `EmergencyOutcome {allSucceeded, partial, failed, cancelled, awaitingUser}`
  computed over required actions (each contact's SMS + primary call if enabled). SMS success means
  "accepted by the phone", call success means "call started (not answered)". 999 is dialer-only.
  Cancelling marks remaining actions as skipped.
- **Robustness**: GPS plugin errors no longer abort a manual trip; GPS/motion sensors switch off after
  5 min idle without vehicle activity; unexpected camera errors become an explicit error state.

### 12.3 P6 review
| Item | Result |
|---|---|
| Permissions | Unchanged from 1.2.0 (16 entries, aapt2 diff identical). No new permission. |
| Foreground service | Type-specific permission checks; background-start refusal is caught and logged. |
| Samsung battery | No in-app battery-optimization prompt; documented as a recommendation (TESTING §3). |
| Camera recovery | Unexpected errors caught → error state → "tracking unavailable", never drowsiness. |
| GPS loss | Trip kept (STOPPING / tolerance); ends only after 10 min without vehicle activity. |
| Alarm recovery | Session end / stop monitoring stops the alarm and resets the engine. |
| Emergency cancel | Remaining actions marked skipped; outcome `cancelled`. |
| Sensitive data | Diagnostic report has speed/accuracy but **no coordinates**; no contacts, no tokens. |
| SQLCipher | **Prepared, not implemented.** Needs replacing `sqflite` with `sqflite_sqlcipher` (native dependency), key in Keystore, a copy-encrypt-verify-swap migration with rollback, and on-device verification. Not done blind to avoid risking trip history. |

### 12.4 Tests (all automated, 163 passing; `flutter analyze` clean)
| Brief # | Test file |
|---|---|
| 1, 4 | `test/widget/session_gate_test.dart`, `test/unit/eye_closure_scenarios_test.dart` (driving-session gate) |
| 2 parked closures not accumulated | both files above |
| 3, 5, 9 session end clears alert/alarm/overlay | `session_gate_test.dart` |
| 6, 7, 8 policy / presets cannot bypass | `eye_closure_scenarios_test.dart` |
| 10 new session fresh evidence | `session_gate_test.dart` |
| 11 camera loss ≠ drowsiness | `session_gate_test.dart` |
| 12 partial emergency UI, 13 no contacts, 14 candidate never "confirmed" | `test/widget/status_truth_test.dart` |
| Driving scenarios (walk, run, stationary car, IN_VEHICLE+vibration regression, bus, lights, jam, tunnel, parking, activity loss) | `test/unit/driving_detection_scenarios_test.dart` (16) |
| Emergency outcome matrix | `test/unit/emergency_outcome_test.dart` (11) |
| End-to-end SOS | `test/widget/alert_flow_test.dart` |

### 12.5 Status
| Feature | Status |
|---|---|
| Camera + ML Kit pipeline, alert screen + alarm sound | **PASS** (device, v1.1.0, user report) |
| No alert without a session | NOT TESTED on device (PASS automated) |
| Prolonged closure → red in a confirmed session | NOT TESTED on device (PASS automated) |
| Auto driving detection (new state machine) | NOT TESTED on device |
| Evidence reset / alert clearing on session end | NOT TESTED on device (PASS automated) |
| Emergency outcome wording | NOT TESTED on device (PASS automated) |
| SQLCipher encryption of trips | NOT IMPLEMENTED (prepared) |
| iOS | NOT TESTED |
