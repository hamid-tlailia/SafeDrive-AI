// Renders every screen at a phone viewport and writes PNGs to
// build/screenshots/ for visual comparison with the reference design.
//
// The states below are injected TEST FIXTURES used only to render the UI;
// the production app never displays injected values.
//
// Run: flutter test test/screenshots --dart-define=SHOTS=1
@Tags(['screenshots'])
library;

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safedrive_ai/app.dart';
import 'package:safedrive_ai/core/diagnostics/diag_log.dart';
import 'package:safedrive_ai/core/platform/native_bridge.dart';
import 'package:safedrive_ai/core/routing/app_scope.dart';
import 'package:safedrive_ai/core/services/app_controller.dart';
import 'package:safedrive_ai/core/services/location_service.dart';
import 'package:safedrive_ai/core/services/motion_service.dart';
import 'package:safedrive_ai/core/services/session_controller.dart';
import 'package:safedrive_ai/core/theme/app_theme.dart';
import 'package:safedrive_ai/features/driver_monitoring/data/camera_face_analyzer.dart';
import 'package:safedrive_ai/features/driver_monitoring/domain/attention_tracker.dart';
import 'package:safedrive_ai/features/drowsiness/domain/drowsiness_engine.dart';
import 'package:safedrive_ai/features/driving_detection/domain/driving_detector.dart';
import 'package:safedrive_ai/features/emergency/data/contacts_repository.dart';
import 'package:safedrive_ai/features/emergency/domain/emergency_models.dart';
import 'package:safedrive_ai/features/emergency/domain/emergency_workflow.dart';
import 'package:safedrive_ai/features/profile/domain/driver_profile.dart';
import 'package:safedrive_ai/features/settings/data/settings_repository.dart';
import 'package:safedrive_ai/features/settings/domain/app_settings.dart';
import 'package:safedrive_ai/features/trips/data/trip_repository.dart';
import 'package:safedrive_ai/features/trips/domain/trip_models.dart';
import 'package:safedrive_ai/shared/widgets/attention_chart.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _dpr = int.fromEnvironment('DPR', defaultValue: 1) * 1.0;
const _locale = String.fromEnvironment('LOCALE', defaultValue: 'ar');
// Logical screen size and status-bar inset; e.g. Galaxy S25 Ultra:
// --dart-define=W=412 --dart-define=H=891 --dart-define=TOP=40
const _w = int.fromEnvironment('W', defaultValue: 390);
const _h = int.fromEnvironment('H', defaultValue: 844);
const _top = int.fromEnvironment('TOP', defaultValue: 0);
const _textScale = int.fromEnvironment('TEXT_SCALE_PCT', defaultValue: 100) / 100;
const _outDir = String.fromEnvironment('OUT', defaultValue: 'build/screenshots');
// navy | black | light | system (system follows the test platform: light).
const _theme = String.fromEnvironment('THEME', defaultValue: 'navy');

Future<void> _loadFonts() async {
  final plex = FontLoader('IBMPlexSansArabic');
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    plex.addFont(Future.value(ByteData.sublistView(File('assets/fonts/IBMPlexSansArabic-$w.ttf').readAsBytesSync())));
  }
  await plex.load();
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/opt/sdk/flutter';
  final icons = FontLoader('MaterialIcons')
    ..addFont(Future.value(ByteData.sublistView(
        File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf').readAsBytesSync())));
  await icons.load();
}

class _HoldGateway implements EmergencyGateway {
  final _never = Completer<ActionStatus>();
  @override
  Future<bool> canSendSmsAutomatically() async => true;
  @override
  Future<bool> canCallAutomatically() async => true;
  @override
  Future<ActionStatus> sendSms(String phone, String message) async =>
      phone.endsWith('1') ? ActionStatus.success : _never.future;
  @override
  Future<ActionStatus> composeSms(List<String> phones, String message) => _never.future;
  @override
  Future<ActionStatus> placeCall(String phone) => _never.future;
  @override
  Future<ActionStatus> openDialer(String phone) => _never.future;
  @override
  Future<LocationFix?> currentLocation(Duration timeout) async =>
      LocationFix(lat: 25.3176, lon: 51.5262, time: DateTime(2025, 12, 6, 9, 40), accuracyM: 6);
}

const _contacts = [
  EmergencyContact(id: '1', name: 'أحمد', phone: '+97455550001', priority: 1, relation: 'أخ'),
  EmergencyContact(id: '2', name: 'سارة', phone: '+97455550002', priority: 2),
  EmergencyContact(id: '3', name: 'محمد', phone: '+97455550003', priority: 3),
];

class _Env {
  late AppController app;
  late SessionController session;
  late EmergencyWorkflow emergency;
  late TripRepository trips;
  late NativeBridge native;
  int? tripId;

  Future<void> init() async {
    SharedPreferences.setMockInitialValues({});
    sqfliteFfiInit();
    native = NativeBridge();
    trips = TripRepository(factory: databaseFactoryFfiNoIsolate, path: inMemoryDatabasePath);
    app = AppController(settingsRepo: SettingsRepository(), contactsRepo: ContactsRepository());
    app.settings = AppSettings(
      locale: _locale,
      loadMapTiles: false,
      theme: AppThemeVariant.values.byName(_theme),
    );
    app.contacts = _contacts;
    emergency = EmergencyWorkflow(gateway: _HoldGateway(), contactsLoader: () async => _contacts);
    session = SessionController(
      native: native,
      location: LocationService(),
      motion: MotionService(),
      camera: CameraFaceAnalyzer(),
      trips: trips,
      emergency: emergency,
    );
    app
      ..session = session
      ..emergency = emergency;
    session.applySettings(app.settings);
    await _seedTrip();
  }

  Future<void> _seedTrip() async {
    await trips.deleteAllTrips(); // in-memory DB is shared across tests
    final start = DateTime(2025, 12, 6, 8, 15);
    final end = start.add(const Duration(hours: 1, minutes: 25));
    tripId = await trips.insertTrip(Trip(
      start: start,
      end: end,
      distanceM: 45200,
      avgSpeedKmh: 58,
      maxSpeedKmh: 104,
      avgAttention: 97,
      minAttention: 71,
      earlyWarnings: 1,
    ));
    for (var i = 0; i <= 85 * 4; i++) {
      final t = start.add(Duration(seconds: i * 15));
      final m = i / 4.0;
      final dip = m > 62 ? (m - 62) * 0.9 : 0.0;
      final att = (99 - 3 * ((i * 7) % 5) / 4 - dip).clamp(55, 100).toDouble();
      await trips.addSample(tripId!, TripSample(time: t, attention: att, speedKmh: 60));
    }
    await trips.addEvent(TripEvent(tripId: tripId!, time: start.add(const Duration(minutes: 78)), type: TripEventType.early));
    // Doha corniche-ish route.
    const pts = [
      (25.2867, 51.5333), (25.2950, 51.5290), (25.3040, 51.5240), (25.3120, 51.5230), (25.3176, 51.5262),
    ];
    for (var i = 0; i < pts.length; i++) {
      await trips.addRoutePoint(tripId!, RoutePoint(start.add(Duration(minutes: i * 20)), pts[i].$1, pts[i].$2));
    }
  }

  void driving() {
    final now = DateTime.now();
    session.drivingStatus = const DrivingStatus(state: DrivingState.driving, confidence: 0.92, manual: false);
    session.gpsAvailable = true;
    session.location.debugInject(SpeedReading(time: now, lat: 25.3, lon: 51.5, speedMps: 16, accuracyM: 5));
    session.camera.state = CameraState.running;
    session.attention = AttentionSnapshot(
      time: now,
      tracking: TrackingStatus.ok,
      openness: 0.98,
      perclos: 0.03,
      blinksPerMinute: 18,
      headState: HeadState.centered,
      attentionScore: 96,
    );
    session.liveChart
      ..clear()
      ..addAll(List.generate(120, (i) {
        final v = 0.82 + 0.12 * ((i * 37) % 11) / 10 - (i % 9 == 0 ? 0.18 : 0);
        return ChartPoint(now.subtract(Duration(milliseconds: (120 - i) * 500)), v.clamp(0, 1));
      }));
    session.alertState = const DrowsinessState(level: DrowsinessLevel.normal, activeAlert: DrowsinessLevel.normal);
  }

  Widget build() => AppScope(
        app: app,
        session: session,
        emergency: emergency,
        trips: trips,
        native: native,
        child: RepaintBoundary(key: _boundary, child: const SafeDriveApp()),
      );
}

final _boundary = GlobalKey();

Future<void> _shot(WidgetTester tester, String name) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
  // Decode bundled pictures (the road car) for real before capturing.
  await tester.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await tester.pump();
  await tester.runAsync(() async {
    final b = _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: _dpr);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    final f = File('$_outDir/$_locale${_theme == 'navy' ? '' : '_$_theme'}/$name.png')..createSync(recursive: true);
    f.writeAsBytesSync(data!.buffer.asUint8List());
  });
}

Future<_Env> _setup(WidgetTester tester) async {
  tester.view.physicalSize = Size(_w.toDouble(), _h.toDouble()) * _dpr;
  tester.view.devicePixelRatio = _dpr;
  tester.view.padding = FakeViewPadding(top: _top * _dpr);
  tester.platformDispatcher.textScaleFactorTestValue = _textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  addTearDown(tester.view.reset);
  late _Env env;
  await tester.runAsync(() async {
    await _loadFonts();
    env = _Env();
    await env.init();
  });
  return env;
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

NavigatorState _nav(WidgetTester tester) => tester.state<NavigatorState>(find.byType(Navigator).first);

void main() {
  testWidgets('1 dashboard', (tester) async {
    final env = await _setup(tester);
    env.driving();
    await tester.pumpWidget(env.build());
    await _shot(tester, '1_dashboard');
    await _finish(tester);
  });

  testWidgets('1b dashboard idle', (tester) async {
    final env = await _setup(tester);
    await tester.pumpWidget(env.build());
    await _shot(tester, '1b_dashboard_idle');
    await _finish(tester);
  });

  testWidgets('1c dashboard verifying (candidate)', (tester) async {
    final env = await _setup(tester);
    env.session.drivingStatus = const DrivingStatus(
        state: DrivingState.candidate,
        confidence: 0.8,
        manual: false,
        progress: 0.4,
        evidence: DrivingEvidence.activityAndSpeed);
    await tester.pumpWidget(env.build());
    await _shot(tester, '1c_dashboard_verifying');
    await _finish(tester);
  });

  testWidgets('2 monitoring', (tester) async {
    final env = await _setup(tester);
    env.driving();
    await tester.pumpWidget(env.build());
    unawaited(_nav(tester).pushNamed('/monitoring'));
    await _shot(tester, '2_monitoring');
    await _finish(tester);
  });

  testWidgets('3 early warning', (tester) async {
    final env = await _setup(tester);
    env.driving();
    env.session.alertState = const DrowsinessState(
      level: DrowsinessLevel.early,
      activeAlert: DrowsinessLevel.early,
      reasons: {DrowsinessReason.yawning},
    );
    await tester.pumpWidget(env.build());
    await _shot(tester, '3_early_warning');
    await _finish(tester);
  });

  testWidgets('4 critical', (tester) async {
    final env = await _setup(tester);
    env.driving();
    env.session.alertState = DrowsinessState(
      level: DrowsinessLevel.critical,
      activeAlert: DrowsinessLevel.critical,
      reasons: const {DrowsinessReason.perclos},
      alertStartedAt: DateTime.now(),
    );
    await tester.pumpWidget(env.build());
    await _shot(tester, '4_critical');
    await _finish(tester);
  });

  testWidgets('5 crash', (tester) async {
    final env = await _setup(tester);
    env.driving();
    await tester.pumpWidget(env.build());
    env.emergency.startCountdown(EmergencyTrigger.crash);
    await _shot(tester, '5_crash');
    env.emergency.cancel();
    await _finish(tester);
  });

  testWidgets('6 sos', (tester) async {
    final env = await _setup(tester);
    env.driving();
    await tester.pumpWidget(env.build());
    env.emergency.config = const EmergencyConfig(sosCountdownSec: 0);
    await tester.runAsync(() async {
      env.emergency.startCountdown(EmergencyTrigger.manualSos);
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await _shot(tester, '6_sos');
    await _finish(tester);
  });

  testWidgets('7 trip details', (tester) async {
    final env = await _setup(tester);
    await tester.pumpWidget(env.build());
    unawaited(_nav(tester).pushNamed('/trips/details', arguments: env.tripId));
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await _shot(tester, '7_trip_details');
    await _finish(tester);
  });

  testWidgets('8 settings', (tester) async {
    final env = await _setup(tester);
    await tester.pumpWidget(env.build());
    await tester.tap(find.byIcon(Icons.settings_rounded).last);
    await _shot(tester, '8_settings');
    await _finish(tester);
  });

  testWidgets('9 trip history', (tester) async {
    final env = await _setup(tester);
    await tester.pumpWidget(env.build());
    unawaited(_nav(tester).pushNamed('/trips'));
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await _shot(tester, '9_trip_history');
    await _finish(tester);
  });

  testWidgets('10 profile', (tester) async {
    final env = await _setup(tester);
    env.app
      ..profileLoaded = true
      ..profile = const DriverProfile(name: 'حامد', birthYear: 1990, bloodType: 'O+', vehicle: 'تويوتا كامري', shareInSos: true)
      ..settings = env.app.settings.copyWith(permissionsIntroSeen: true);
    await tester.pumpWidget(env.build());
    await tester.tap(find.byIcon(Icons.person_rounded).last);
    await _shot(tester, '10_profile');
    await _finish(tester);
  });

  testWidgets('12 permissions (first launch, after profile)', (tester) async {
    final env = await _setup(tester);
    env.app
      ..profileLoaded = true
      ..profile = const DriverProfile(name: 'حامد');
    await tester.pumpWidget(env.build());
    await tester.pump();
    await _shot(tester, '12_permissions');
    await _finish(tester);
  });

  testWidgets('1d dashboard asks to turn on tracking', (tester) async {
    final env = await _setup(tester);
    env.driving();
    env.session.camera.state = CameraState.off;
    env.session.drivePromptPending = true;
    await tester.pumpWidget(env.build());
    await _shot(tester, '1d_drive_prompt');
    await _finish(tester);
  });

  testWidgets('11 onboarding (first launch)', (tester) async {
    final env = await _setup(tester);
    env.app
      ..profileLoaded = true
      ..profile = null;
    await tester.pumpWidget(env.build());
    await _shot(tester, '11_onboarding');
    await _finish(tester);
  });

  testWidgets('12 general settings (theme)', (tester) async {
    final env = await _setup(tester);
    await tester.pumpWidget(env.build());
    unawaited(_nav(tester).pushNamed('/settings/general'));
    await _shot(tester, '12_general_settings');
    await _finish(tester);
  });

  testWidgets('13 diagnostics (diagnostic build only)', (tester) async {
    if (!kDiagnosticsBuild) return;
    final env = await _setup(tester);
    await tester.pumpWidget(env.build());
    unawaited(_nav(tester).pushNamed('/diagnostics'));
    await _shot(tester, '13_diagnostics');
    await _finish(tester);
  });
}

