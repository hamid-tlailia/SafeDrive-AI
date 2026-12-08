# SafeDrive AI: Engineering Audit & Validation Report (v1.1.0)

Status: **device round 1 partially received.** The camera → ML Kit → tracker stages PASS on the
Galaxy S25 Ultra. Alert delivery is still unconfirmed (the shared report was truncated). Nothing in this report is device-verified
yet. The diagnostic APK in this release exists to collect that evidence.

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
| Prolonged eye-closure alert (critical acceptance criterion) | 16 scenarios + E2E widget test | R1: one closure ≥1 s measured (`long=1`); engine/delivery lines truncated | **NOT YET CONFIRMED** |
| Blink / PERCLOS / yawn / nod / head pose | unit scenarios | not yet | NOT TESTED |
| Alarm audible on the ALARM stream | report parsing tested | not yet | NOT TESTED |
| Alert overlay delivery | widget test | not yet | NOT TESTED |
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

## 8. Deferred user requests (after the critical issue passes on the device)

Per the instruction "do not begin unrelated feature development before resolving critical issues", these are queued, not started:
- Light theme with an automatic system mode.
- Floating start/stop controls.
- Replace the bottom-bar Settings tab with a Profile tab (basic info at first launch, editable).
- Add emergency contacts from the phone's contacts (system picker, no READ_CONTACTS permission needed) as well as manually.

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
