# SafeDrive AI: Test Plan

## 1. Automated tests (run in CI or locally)

```bash
flutter analyze
flutter test                                    # 86 tests
flutter test --tags screenshots                 # render all screens to build/screenshots/ar
flutter test --tags screenshots --dart-define=LOCALE=en
```

| Suite | File | Tests | Covers |
|---|---|---|---|
| Face metrics | `test/unit/face_metrics_test.dart` | 3 | EAR/MAR geometry, degenerate contours |
| Attention tracker | `test/unit/attention_tracker_test.dart` | 9 | alert baseline, PERCLOS withheld until enough data, blinks vs closures, closure duration, yawn vs talking, nods, no-face/low-quality states |
| Drowsiness engine | `test/unit/drowsiness_engine_test.dart` | 11 | no false alerts on normal/blink/transient spikes, persistence, early→critical, escalation through tracking loss, cooldown, combined rule, unavailable state, auto-clear |
| Driving detector | `test/unit/driving_detector_test.dart` | 8 | single reading ignored, activity+speed start, walking never starts, speed-only persistence, inaccurate GPS ignored, traffic-light vs long stop, manual session, restart suppression |
| Crash detector | `test/unit/crash_detector_test.dart` | 5 | high-speed impact + stop confirmed; phone drop, pothole (kept moving), low-speed impact rejected; normal driving silent |
| Emergency workflow | `test/unit/emergency_workflow_test.dart` | 8 | cancel during countdown, priority order + primary call, failed SMS reported as failed, request-help skip, composer fallback = needsUser, no location, no contacts, phone validation |
| Settings | `test/unit/settings_test.dart` | 4 | defaults (ar, 999), round-trip, tampered values → safe defaults, sensitivity ordering |
| Trip repository | `test/unit/trip_repository_test.dart` | 5 | CRUD, cascade delete, retention purge, dangling trips, SQL-injection literal stored safely |
| Alert flow (widget) | `test/widget/alert_flow_test.dart` | 4 | crash "I'm OK" sends nothing; "Request help" dispatches and reports location unavailable truthfully; early warning acknowledgement; face samples into the real session lead to native `startAlarm(critical)`, an audible report and the critical overlay on screen |
| Eye-closure scenarios | `test/unit/eye_closure_scenarios_test.dart` | 16 | tracker + engine at 12 fps: open, blinking, rapid blinks, closed 1/2/3 s, classifier-closed with lagging contour, closed from first frame, EAR fallback, one eye, face lost, poor quality, closure then face lost, looking down/sideways, yawns |
| Frame conversion | `test/unit/image_convert_test.dart` | 3 | YUV_420_888 to NV21 with strides, truncated planes rejected, rotation candidates |
| Drive prompt (widget) | `test/widget/drive_prompt_test.dart` | 5 | auto-detected trip asks; Not now never starts the camera; Yes starts tracking; no question for manual trips or when turned off; cleared at trip end; setting pushed to native only on change |
| Permissions intro (widget) | `test/widget/permissions_intro_test.dart` | 3 | granted vs missing rows, Enable requests only that permission, permanently denied opens system settings, nothing requested automatically, Continue remembered |
| Heat | `test/unit/heat_test.dart` | 3 | frame gap per thermal status, motion rate switch |
| Screens (render) | `test/screenshots/screens_test.dart` | 10 | all 8 reference screens + trip history render without overflow in ar/en |

Render screens at Galaxy S25 Ultra size with a large system font:

```bash
flutter test test/screenshots --tags screenshots --dart-define=W=412 --dart-define=H=891 \
  --dart-define=TOP=40 --dart-define=DPR=2 --dart-define=TEXT_SCALE_PCT=130
```

## 2. Diagnostic round (do this first)

Build: `flutter build apk --release --split-per-abi --target-platform android-arm64 --dart-define=SAFEDRIVE_DIAGNOSTICS=true`
(file: `SafeDrive-AI-1.3.0-DIAGNOSTIC-arm64.apk`). It installs over earlier versions and keeps your data.

**Parked, engine off, or at home. Phone on a mount or propped up at arm's length, in portrait.**

| # | Action | What to send |
|---|---|---|
| D1 | Open the app, Monitoring, tap the orange bug icon, then **Start monitoring**. Look at the camera with eyes open for 15 s. | Screenshot of sections 1–3 (scroll) |
| D2 | Close **both** eyes for 3 s, then open them. | Screenshot of what appears (alert screen?). Did you **hear** a sound? Did it vibrate? |
| D3 | Go back to Diagnostics, tap **Share report** (top right), send it to yourself / to me. | The shared text |
| D4 | Tap **Test critical sound**, then **Stop sound**. | Heard? (yes/no) |
| D5 | Normal blinking for 60 s, looking at the camera. | Was any alert raised? (should be none) |
| D6 | Look down at your lap for 3 s. Then look sideways for 4 s. | Alerts seen? |
| D7 | Repeat D1–D2 in a dim room, then with glasses (and sunglasses, if you wear them). | Share report after each |

How to read section 2 of the report:
- `processed by ML Kit` stays 0 with `detector errors` > 0: the `last error` text is the root cause.
- `processed` grows but `faces in last frame` = 0 while your face is visible: watch `rotation used`; the app tries other rotations every 2 s.
- Face found but no alert with eyes closed: compare `eye-open prob L/R` (should drop below ~0.3) and `openness` (should drop below 0.35).

## 2b''. v1.3.2: cancel and call timing

1. Add your second phone as the only contact. Press SOS, let the countdown end.
2. The call to the first contact starts right away, without waiting for the SMS "sent" reports.
3. Run it again and press "Cancel" while the SMS show "in progress": the screen switches to "cancelled" at once and the Close button appears. No call, retry or messaging app follows. Messages already sent cannot be recalled; their real result still shows.

## 2b'. v1.3.1: emergency SMS on long messages

v1.3.0 showed `sms: unavailable (unavailable:security_sendSms)` for every contact while the short
Test SMS worked. Cause: on some phones `SmsManager.divideMessage()` throws a SecurityException for a
long multi-part text (the Arabic emergency message with its map link), because Android checks EMS
support through a call that needs READ_PHONE_STATE. v1.3.1 splits the text itself (`SmsParts`),
falls back to one short SMS per part if the multi-part send is refused the same way, and no exception
on one SIM line stops the others. The last-resort step opens the default SMS app directly (no chooser).

Check: in the diagnostic build press **Test emergency message…**, pick your own second phone, and
expect `success`. Then run a full emergency with your second phone as a contact.

## 2c. Round 3 (v1.3.0): driving-session gate — do this first

Since v1.3.0, **no drowsiness alert is possible without a driving session**. In the diagnostic build
the Diagnostics screen has four buttons:
**A** "Camera only (NO trip)", **B** "Start manual trip + camera", **C** "End trip", **Stop camera**.
Section **0. Driving session** shows the detector state, evidence, progress, activity, GPS speed ± accuracy;
the engine section shows **ALERT DECISION** (BLOCKED / AUTHORIZED and why).

**Parked, engine off or in P, or at home.**

| # | Action | Expected |
|---|---|---|
| S1 | Tap **A**. Close your eyes for 4 s, three times within 2 min | **No alert, no sound**. ALERT DECISION = `BLOCKED: no driving session`; dashboard tile "Face seen · no trip" (وجه مرصود · بلا رحلة) |
| S2 | Sit in the parked car with the engine running for 3 min (A still on) | Section 0 stays `idle` or `candidate` with "waiting for speed"; **never** `driving`; no alert |
| S3 | Tap **B** (manual trip). Close your eyes once for 3 s (switch "treat as moving" OFF, outdoors with GPS) | Stationary: no red; closures counted toward orange only |
| S4 | Within 5 min, close again for ~1.5 s | **Orange** (repeated closure) |
| S5 | Turn **"Test: treat vehicle as moving"** ON, close your eyes for 3 s | **Red**, siren + vibration |
| S6 | While red is ringing, tap **C** (end trip) | Alarm stops, alert screen disappears, decision returns to BLOCKED |
| S7 | Tap **B** again | Counters start from zero (long closures = 0) |
| S8 | During B, cover the camera / turn away for 10 s | "Tracking unavailable" — **not** a drowsiness alert |
| S9 | Normal blinking 60 s during B | No alert |
| S10 | Tap **Share report** and send it | — |

Since build 1.3.0 (rev 2) the report log has one line per eye closure of 0.7 s or more, e.g.
`eyes closed 3.1s: gate=noSession motion=unknown peak=normal long(5min)=1 tracking=ok`.
`gate=noSession` + `peak=normal` proves S1; `gate=authorized` + `peak=critical` proves S5.
Each motion change shows the GPS speed and accuracy that caused it, and each trip ends with
`session ended: long closures=… max closure=… blinks/min=… perclos=…`.
**Keep each trip (button B) at least 2 minutes** so S3–S5 and the blink rate fit in one trip.
Indoors, GPS speed jitter can briefly read 5–10 km/h; the app then counts as "moving"
(safety-first). Do S3 outdoors with a clear sky view, or note the motion lines in the report.

**Auto-detection (only as a passenger, or let someone else drive; never test while you drive):**
with the app open on the dashboard, watch "Checking for a vehicle" → "Driving confirmed" after
~30–60 s above 15–25 km/h, "Temporary stop" at lights, and "Trip ended" a few minutes after parking.
Share the diagnostic report at the end. Walking or a bus ride at low speed should not confirm a trip.
Note: the app cannot tell the driver from a passenger.

**SMS check first (Diagnostics → "Test SMS…", pick your own second phone):** the snackbar and
the log show the native result, e.g. `success`, `unavailable:permission_denied`,
`unavailable:sub_2:SecurityException:…`, `failed:radio_code_1_sub_1`. Send that line.
Device finding (v1.2.0, 2026-12-08): the critical→SOS chain ran and the call to the primary contact
started, but every automatic SMS ended "unavailable". Since rev 3 the app sends from the default SMS
SIM, else the default voice SIM, records the exact reason, and opens the messaging app pre-filled
when automatic sending fails.
Since rev 4 the emergency SMS is fully automatic and never depends on the driver:
- all contacts are sent to at the same time; the primary call is not delayed by SMS;
- each SMS tries every available line (SMS SIM, voice SIM, device default) before failing;
- failed SMS are retried automatically twice, 20 s apart (e.g. no signal after a crash);
- only after that, the messaging app opens pre-filled as a last resort for a bystander;
- before any trip, the dashboard shows a red warning and the SOS tile says "SMS not allowed"
  if Android does not let the app send SMS. Tap the warning to allow it. On some Android versions a
  sideloaded app's SMS permission is a "restricted setting": App info → ⋮ → Allow restricted settings.

**Emergency (your own second phone as the only contact):** trigger SOS from the dashboard and let the
countdown finish. The result screen must show one headline ("All required actions completed", "Only partially
completed", or failed), a per-contact SMS line ("Accepted by the phone") and a call line
("Call started (not answered)"). The 999 number is only opened in the dialer.
Cancel during the countdown: nothing is sent.

## 2b. Round 2 (v1.2.0): historical — superseded by §2c

> R2–R5 below were written before the session gate. In v1.3.0 they only apply after starting a
> trip with button **B**; without a trip no alert is expected.

Use the diagnostic APK, **parked**. The red alarm for a closure now needs "moving" or "unknown" motion.
Parked with good GPS, the app knows you are stopped. To test the red alarm safely, use the switch
**Diagnostics → "Test: treat vehicle as moving"** (it exists only in the diagnostic build).

| # | Action | Expected |
|---|---|---|
| R1 | Monitoring, normal blinking for 60 s; count your own blinks | No alert; send the blink count and the `bpm` value from the report (D5) |
| R2 | Close your eyes once for 2–3 s (switch OFF, parked outdoors with GPS) | **No alert**; diagnostics "long closures (5 min)" = 1; "vehicle motion" = stationary |
| R3 | Within 5 min, close your eyes again for ~1.5 s | **Orange** "repeated eye closure" |
| R4 | Switch ON, close your eyes for 3 s | **Red directly**, siren + vibration; no orange a second before |
| R5 | Indoors without GPS (motion = unknown), switch OFF, close your eyes for 3 s | Red (fail-safe) |
| R6 | First launch after install, or after deleting the profile | Welcome screen; name required; profile then shown in the Profile tab |
| R7 | Contacts → Add → "Choose from phone contacts" | System picker; name and number filled in; saved after validation |
| R8 | Phone in light mode, then dark mode (Settings → Display) | App follows automatically; Settings → General → Theme lets you force a theme |
| R9 | Scroll the dashboard and monitoring screens | Start/stop button stays visible above the bottom bar |

## 3. Device test checklist (Samsung Galaxy S25 Ultra or similar)

> **All tests below are stationary.** Never close your eyes, simulate drowsiness, or
> shake the phone while a vehicle is moving. Use a parked car (engine off or P) or a desk.

Before you start: add yourself (a second phone) as the only emergency contact, so that no
friend receives test SMS messages.

### Install & permissions
- [ ] APK installs; app name "SafeDrive AI", Arabic RTL by default.
- [ ] Permission prompts: camera, location (while using), physical activity, notifications, SMS, phone.
- [ ] Deny camera: Monitoring shows "camera unavailable", no fake metrics.
- [ ] Battery → Unrestricted set for the app.

### Camera / monitoring (stationary, phone on mount)
- [ ] Face detected within ~3 s; tracking quality shown; overlay follows the face.
- [ ] Normal blinking: no warning; blink rate plausible (10–25/min).
- [ ] One eye closure of 1–3 s while parked (confirmed stationary) → **no alert** (v1.2.0 policy).
- [ ] Two closures of ~1.5 s within 5 min (parked) → early (orange) "repeated eye closure".
- [ ] Diagnostic build, switch "treat vehicle as moving" ON, eyes closed > 2 s → **red directly** (no orange first) + siren + vibration.
- [ ] Yawn 3× within a few minutes → early warning reason "yawning".
- [ ] Look down at your lap > 3 s → head-down reason.
- [ ] Cover the camera → "tracking unavailable"; no drowsiness score.
- [ ] Low light (garage/night): verify the app reports low quality rather than false alerts.
- [ ] Sunglasses: expect "low quality"/unavailable; document the result.
- [ ] Incoming phone call during monitoring → camera recovers after the call.
- [ ] App to background and back → camera resumes; foreground notification visible.

### Driving detection
- [ ] Manual start/stop works; after a manual stop, auto-detection does not immediately restart.
- [ ] As a passenger (not the driver): auto-detection starts a trip after ~1 min of driving.
- [ ] App closed, as a passenger: "driving detected" notification appears; tap → monitoring starts.
- [ ] GPS loss (tunnel/underground parking): trip continues; no speed spikes in history.

### Crash detection (stationary only)
- [ ] Drop the phone onto a bed/sofa: **no** crash screen (free-fall rejection).
- [ ] Shake hard by hand while stationary: **no** crash screen (low-speed rejection).
- [ ] Real crash cannot be tested safely; rely on unit tests and the manual SOS test below.

### Emergency (use your own second phone as contact)
- [ ] SOS → countdown → "I'm OK" cancels; nothing is sent (check the second phone).
- [ ] SOS → let it run → SMS arrives with a Google Maps link and accuracy; status shows "Sent".
- [ ] Primary contact call starts automatically (Android).
- [ ] Airplane mode → SMS step shows "Failed", not "Sent".
- [ ] "Call 999" opens the dialer with 999 pre-filled; **do not press call**.
- [ ] Emergency appears in the trip's history.

### Battery & heat
- [ ] 30-minute monitoring session on mount, charging: record battery % and temperature.
- [ ] Thermal warning appears when the device reports throttling (summer daytime).

### Privacy
- [ ] Settings → Privacy → disable map tiles: no network traffic in monitoring/trips.
- [ ] Delete all data: trips gone, contacts remain until removed separately.

## 4. iOS
Not tested: no macOS build host was available. Required before any iOS use:
`pod install`, Xcode build, test camera/ML Kit on device, verify the SMS/call composer
fallbacks and that the background mode does not keep the camera running (iOS forbids it).
