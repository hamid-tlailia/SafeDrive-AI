# SafeDrive AI: Test Plan

## 1. Automated tests (run in CI or locally)

```bash
flutter analyze
flutter test                                    # 66 tests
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
| Alert flow (widget) | `test/widget/alert_flow_test.dart` | 3 | crash "I'm OK" sends nothing; "Request help" dispatches and reports location unavailable truthfully; early warning acknowledgement |
| Screens (render) | `test/screenshots/screens_test.dart` | 10 | all 8 reference screens + trip history render without overflow in ar/en |

## 2. Device test checklist (Samsung Galaxy S25 Ultra or similar)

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
- [ ] Hold eyes closed ~1.5 s repeatedly (parked) → early warning screen + chime.
- [ ] Hold eyes closed > 2 s (parked) → critical screen + siren + vibration.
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

## 3. iOS
Not tested: no macOS build host was available. Required before any iOS use:
`pod install`, Xcode build, test camera/ML Kit on device, verify the SMS/call composer
fallbacks and that the background mode does not keep the camera running (iOS forbids it).
