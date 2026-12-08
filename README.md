# SafeDrive AI

On-device driver-safety assistant for Android (primary) and iOS, built with Flutter.
Arabic-first (RTL) with English localisation. Initially intended for personal use in Qatar.

> **Safety notice:** SafeDrive AI is an assistive tool. It is **not** a medical device or a
> certified crash-detection system and does not replace attentive driving. Never test
> drowsiness or crash detection by creating dangerous situations while driving.

## Features

| Area | What it does |
|---|---|
| Driving detection | Fuses Google activity recognition (IN_VEHICLE), GPS speed (accuracy-filtered) and vibration. Persistence + hysteresis, so a single reading never starts or ends a trip. Manual start/stop fallback. |
| Driver monitoring | Front camera + **Google ML Kit Face Detection on-device**: Eye Aspect Ratio (contours) + eye-open probability, blinks, closure duration, PERCLOS (60 s), yawns (mouth aspect ratio), head nods / head-down, looking away, tracking quality. Explicit "tracking unavailable" state. |
| Drowsiness engine | Three levels. **Orange needs accumulated evidence** (repeated long closures within 5 min, PERCLOS, yawns, nods); a single closure never alarms. **Red** for a ≥2 s closure/head-down while moving, or when motion is unknown (fail-safe), plus severe PERCLOS/nods in any context. GPS motion context. Configurable sensitivity. |
| Alerts | Native generated tones on the **alarm** stream + vibration (Kotlin `AudioTrack`, Swift `AVAudioPlayer`). No audio assets. |
| Crash detection | Multi-stage: impact spike → drop (free-fall) rejection → speed-before / speed-after → rotation and post-impact stillness → confidence score. Only produces a *candidate* for the user to confirm. |
| Emergency (SOS) | Encrypted emergency contacts (max 5, priority order), configurable countdown, message template + Google Maps link + accuracy + timestamp. Android: real SMS via `SmsManager` with per-part "sent" result; automatic call to the primary personal contact. The emergency number (default 999) is always opened in the dialer for your confirmation. |
| Trips | SQLite history: distance, duration, avg/max speed, attention timeline (gaps are not interpolated), warnings, crash candidates, emergencies, optional route; date filter, delete, retention. |
| Profile | Basic driver info entered at first launch, editable in the Profile tab, stored encrypted; added to emergency messages only if you opt in. |
| Settings | Contacts (typed or picked from the phone's contacts, no contacts permission), emergency, alerts, camera, privacy (route storage, map tiles, retention, delete data, permissions), language (ar/en), theme (automatic / light / navy / black). |

## Architecture

```
lib/
  core/        constants, l10n (ARB), theme, routing (DI scope), platform bridge,
               services (session orchestration, location, motion, permissions), utils
  features/
    driving_detection/  domain/driving_detector.dart
    driver_monitoring/  domain/{face_metrics,attention_tracker}.dart, data/camera_face_analyzer.dart
    drowsiness/         domain/{drowsiness_config,drowsiness_engine}.dart, presentation/alert_screens.dart
    crash_detection/    domain/crash_detector.dart
    emergency/          domain/{emergency_models,emergency_workflow}.dart, data/{contacts_repository,device_emergency_gateway}.dart
    trips/              domain/trip_models.dart, data/trip_repository.dart, presentation/
    settings/           domain/app_settings.dart, data/settings_repository.dart, presentation/
    dashboard/          presentation/dashboard_screen.dart
  shared/widgets/      design-system components and vector illustrations
android/app/src/main/kotlin/qa/safedrive/safedrive_ai/
  NativeBridge.kt  SmsSender.kt  AlarmPlayer.kt  MonitoringService.kt
  ActivityRecognitionReceiver.kt  BootReceiver.kt  MainActivity.kt
ios/Runner/AppDelegate.swift   (SafeDriveNative plugin)
```

Domain engines are pure Dart with an injectable clock and are fully unit-tested.
Screens contain no business logic; `SessionController` orchestrates everything.

## Build

Requirements: Flutter 3.50+ (Dart 3.14), Android SDK 36, JDK 17+. iOS requires macOS + Xcode.

```bash
flutter pub get
flutter gen-l10n
flutter analyze
flutter test                     # unit + widget + screenshot render tests (86)
# Production APK for the Galaxy S25 Ultra (arm64, ~34 MB):
flutter build apk --release --split-per-abi --target-platform android-arm64
# Diagnostic APK (adds the developer diagnostics screen; not for everyday use):
flutter build apk --release --split-per-abi --target-platform android-arm64 --dart-define=SAFEDRIVE_DIAGNOSTICS=true
```

The diagnostics screen (Monitoring → bug icon, or Settings → About → Diagnostics) exists
only in the diagnostic build. It shows the live values of every pipeline stage and can share
a text report: technical values only, no images, names, numbers or locations.

### Release signing (for sharing the APK with friends)

Create a keystore once and `android/key.properties` (git-ignored, never commit it):

```bash
keytool -genkey -v -keystore ~/safedrive-release.jks -keyalg RSA -keysize 4096 -validity 10000 -alias safedrive
```

```properties
storeFile=/absolute/path/safedrive-release.jks
storePassword=...
keyAlias=safedrive
keyPassword=...
```

Without it the release build is signed with the debug key (fine for your own phone only).

### Installing (sideload)

Enable "Install unknown apps" for your file manager, open the APK, then grant:
camera, location ("While using the app"), physical activity, notifications, SMS and phone.
On Samsung devices also set **Battery → Unrestricted** for SafeDrive AI, otherwise One UI may
stop the monitoring service.

## Platform limitations (by design, not bugs)

- **Emergency numbers (999)** can never be auto-dialled by apps on Android or iOS; the dialer opens for confirmation.
- **Automatic SMS/calls** work only on Android with SMS/Phone permissions. Google Play restricts `SEND_SMS`; this build is meant for sideloading. iOS always requires the user to press Send/Call.
- **Camera in background:** Android allows it only via the foreground service started while the app is visible. iOS does not allow it at all: keep the app open on a mount.
- **Auto-start when the app is closed:** Android shows a "driving detected" notification; tapping it starts monitoring (camera cannot start from the background).
- **Low light / sunglasses:** the front camera has no IR; the app shows "tracking unavailable" instead of guessing.
- **Crash detection:** phone IMUs may saturate at 8–16 g; detection is heuristic and requires user confirmation.
- **Heat (Qatar summer):** sustained camera + GPS + screen on a dashboard may throttle the phone; a thermal warning is shown.

## Privacy

- Face analysis runs on-device (ML Kit bundled model). No frames are stored or uploaded.
- No analytics, no crash reporting, no backend. The only network use is optional OpenStreetMap tiles (can be disabled).
- Emergency contacts and the driver profile are stored with Android Keystore / iOS Keychain (`flutter_secure_storage`).
- Trips are stored locally; retention and deletion controls are in Settings → Privacy. `android:allowBackup="false"`.

## Validation status

**Partially validated on a Galaxy S25 Ultra.** With v1.1.0 the camera/ML Kit pipeline passed, and
the user confirmed the eye-closure alert screen and alarm sound. v1.2.0 changes the alert policy and
adds the profile, contact picker, floating controls and light theme; these are **not yet tested on the
device**. See `docs/TESTING.md §2b` and `docs/ENGINEERING_AUDIT.md §11`.

See `docs/TESTING.md` for the device test plan and `docs/FEATURE_REPORT.md` for implementation status.
