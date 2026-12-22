# SafeDrive AI: Feature & Security Report

> **v1.3.0 update:** drowsiness alerts now require a driving session; new driving detector
> (speed mandatory), emergency outcome reporting. See `docs/ENGINEERING_AUDIT.md §12` for the current
> PASS / FAIL / NOT TESTED table.

> **v1.1.0 update:** the v1.0.0 eye-closure detection **FAILED** on the Galaxy S25 Ultra
> (no frame ever reached the tracker). Root causes, fixes, and the current
> PASS / FAIL / NOT TESTED table are in `docs/ENGINEERING_AUDIT.md`, which supersedes the
> status column below. The v1.0.0 table is kept for history.

Status legend: **Implemented**: code complete and covered by automated tests or a verified build.
**Partial**: works in part, or the code exists but has not been verified on a device. **Not implemented**.

"Device-verified" is **no** for every row: no physical phone was available in the build
environment. Use `docs/TESTING.md §2` before relying on any feature.

## 1. Features

| Feature | Status | Test evidence |
|---|---|---|
| 8 reference screens (Dashboard, Monitoring, Early, Critical, Crash, SOS, Trip details, Settings) | Implemented | `screens_test.dart` renders all in ar + en; visually compared with the reference |
| Arabic RTL + English, IBM Plex Sans Arabic | Implemented | gen-l10n, screenshots in both locales |
| Driving detection (activity + GPS + vibration, hysteresis) | Implemented (logic) / Partial (device) | `driving_detector_test.dart` (8) |
| Manual start/stop + restart suppression | Implemented | `driving_detector_test.dart` |
| Background "driving detected" notification (Android) | Partial | Kotlin compiles in the release APK; not run on a device |
| Face metrics: EAR, MAR | Implemented | `face_metrics_test.dart` (3) |
| Blinks, closures, PERCLOS, yawns, nods, head-down, quality | Implemented (logic) | `attention_tracker_test.dart` (9) |
| ML Kit camera pipeline | Partial | Compiles; frame conversion and ML Kit not exercised without a device camera |
| "Tracking unavailable" instead of fake values | Implemented | tracker + engine tests; Monitoring screen shows the unavailable state |
| Drowsiness engine (evidence-based early, motion-gated critical, persistence, cooldown, escalation) | Implemented (v1.2.0 policy) | `drowsiness_engine_test.dart`, `eye_closure_scenarios_test.dart`, `motion_context_test.dart`; v1.1.0 alert seen + heard on S25 Ultra, v1.2.0 not device-tested |
| Alert overlays above any screen + native alarm tones | Implemented (UI) / Partial (audio) | `alert_flow_test.dart`; AudioTrack code compiles, not heard on a device |
| Crash candidate detection + confirmation countdown | Implemented (logic) | `crash_detector_test.dart` (5), `alert_flow_test.dart` |
| SOS workflow + truthful per-contact status | Implemented (logic) | `emergency_workflow_test.dart` (8), widget tests |
| Android automatic SMS (SmsManager, real sent result) | Partial | Compiles; not tested on a SIM |
| Android automatic call to primary contact | Partial | Compiles; not tested on a device |
| 999 via dialer (never auto-dialled) | Implemented | Native bridge routes emergency numbers to ACTION_DIAL |
| Encrypted emergency contacts (max 5, validation) | Implemented | Validation unit tests; secure storage not run on a device |
| Trip history, details, analytics, route, delete, retention | Implemented | `trip_repository_test.dart` (5), screenshot tests |
| Settings + privacy controls | Implemented | `settings_test.dart` (4), screenshots |
| Driver profile + first-launch onboarding (encrypted, opt-in SOS sharing) | Implemented | `driver_profile_test.dart` (5), `profile_flow_test.dart` (2); not device-tested |
| Pick emergency contact from the phone (no contacts permission) | Implemented | number cleaning test; picker not device-tested |
| Light theme + automatic (follow phone) | Implemented | `theme_mode_test.dart` (3), light/dark screenshots; not device-tested |
| Pinned start/stop controls | Implemented | screenshots; not device-tested |
| Thermal / low-battery warning | Partial | Native code compiles; not verified on a device |
| Release APK build | Implemented | `flutter build apk --release`: 87.8 MB universal APK |
| iOS build | Not verified | No macOS host; Swift code written but never compiled |
| iOS automatic SMS/calls | Not possible | Platform restriction: composer and dialer fallback only |
| External camera (e.g. dashcam/USB) | Not implemented | Settings shows an informational note only |
| Bluetooth car connection as a driving signal | Not implemented | No code |
| Camera monitoring with the app in the background on iOS | Not possible | Platform restriction |

## 2. Security report

### Controls implemented
- **No backend, no accounts:** no auth endpoints, tokens, cookies or OTPs exist, so those
  checklist items do not apply. All processing is on-device.
- **Least privilege:**
  - Plugin-merged `RECORD_AUDIO` and storage permissions are removed (`tools:node="remove"`), verified with `aapt2 dump permissions`.
  - SMS and phone permissions are requested only when you add an emergency contact.
- **Exported components:**
  - Only `MainActivity` and `BootReceiver` are exported. `BootReceiver` strictly checks the action.
  - `ActivityRecognitionReceiver` and `MonitoringService` are not exported (verified in the APK manifest).
- **Intent spoofing:** the "start monitoring" launch from the notification needs a one-time random token. Other apps cannot start the camera through `MainActivity`.
- **SMS result receiver:** registered `RECEIVER_NOT_EXPORTED`. "Sent" is reported only when every part returns `RESULT_OK`.
- **Input validation:**
  - Phone numbers are checked on both the Dart side and the Kotlin side (`^\+?[0-9]{3,15}$`).
  - Contact names are validated.
  - Settings loaded from storage are range- and regex-checked, so a tampered value falls back to the default (tested).
- **SQL injection:** all queries are parameterised (tested with metacharacters).
- **Data at rest:**
  - Contacts are in Android Keystore / iOS Keychain-backed storage.
  - `allowBackup=false`.
  - Retention purge runs, and delete-all happens in a single transaction.
- **Secure logging:** no `print`, `debugPrint` or `Log.*` calls in app code. Phone numbers are masked in emergency history. Message text is never logged.
- **Secrets:**
  - The signing key is read from `key.properties`, which is git-ignored along with `*.jks`.
  - No API keys exist in the app.
- **Privacy:**
  - Camera frames are never stored or uploaded.
  - Mock GPS positions are ignored.
  - Map tiles can be disabled.
- **Race conditions:**
  - The emergency workflow refuses to start a second run while one is active.
  - "Cancel" during dispatch skips the remaining steps.

### Vulnerabilities prevented
- Fake "driving detected" broadcasts or launch intents starting the camera.
- Spoofed SMS-sent results.
- SQL injection.
- Leaking phone numbers through logs or backups.
- Over-privileged microphone and storage access.
- Fabricated safety values shown to the driver.

### Files modified in the final hardening pass
- `android/app/src/main/AndroidManifest.xml`: removes the unused permissions.
- `android/app/build.gradle.kts`: compileSdk 37, needed by permission_handler. targetSdk is unchanged.
- `android/.gitignore`

### Tests performed
- `flutter analyze`: no issues.
- `flutter test`: 66/66 tests pass.
- Release APK builds.
- The permissions and exported components in the APK manifest were inspected.

### Remaining risks
1. **Trip database is not encrypted.** It holds route points and timestamps. Anyone with root access or a forensic extraction could read it. Recommendation: SQLCipher, or keep route storage off (setting).
2. **`SEND_SMS` / `CALL_PHONE`:** the build cannot be distributed on Google Play. A compromised app process could misuse these permissions.
3. **OpenStreetMap tile requests** reveal your approximate area and your IP address to the tile server. They can be disabled.
4. **Debug-key signing** if no `key.properties` is provided. Friends would then be unable to verify updates. Use a release keystore.
5. **Detection thresholds are not clinically validated.** False negatives are possible. The app is assistive only.
6. **Nothing has been tested on a device.** Native code (SMS, calls, alarm, foreground service, activity recognition) is compiled but has never been run.
7. **iOS Swift code has never been compiled.**
8. **Dependencies:** run `flutter pub outdated` and review advisories before each release.

### Recommended additional protections
- SQLCipher for the trip database.
- An optional app lock (biometric) for trip history.
- Release-key signing with APK signature verification (`apksigner verify`) before sharing.
- Run `flutter build apk --split-per-abi` to ship a smaller APK. This also reduces the attack surface from unused native libraries.

## 1.4.0 (2026-12-14)

- **Ask on driving.** Native `ActivityRecognitionReceiver` posts "Turn on attention tracking?" with **Yes** (the existing one-time launch token, which starts a manual session and monitoring) and **Not now** (60 min snooze) only when: IN_VEHICLE ≥ 75 %, auto-detection on, the driver's "ask" setting on, no session, app not on screen, 20 min cooldown. In the app, a non-blocking card appears for an automatic trip start when tracking is off; it is never shown over an alert or the emergency screens. Readings now reach Dart even when the prompt is suppressed.
- **Heat.** Thermal-adaptive face analysis (80/125/200 ms gaps), slower motion sensors outside a trip, no endless Pulse animation on the dashboard ring or monitoring icon.
- **Real car picture** on the dashboard road, seen from behind (`assets/images/car_rear.png`, AI-generated, licence notes in `assets/images/LICENSE-car_rear.md`). It replaced the side view first shown in the ring.
- **Permissions screen** once after the profile on first launch (also shown once to people updating from 1.3.x).
- Not verified on a phone: notification buttons, heat reduction in practice, the picture on a real screen.
