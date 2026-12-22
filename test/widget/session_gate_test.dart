import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safedrive_ai/app.dart';
import 'package:safedrive_ai/core/diagnostics/diag_log.dart';
import 'package:safedrive_ai/core/platform/native_bridge.dart';
import 'package:safedrive_ai/core/routing/app_scope.dart';
import 'package:safedrive_ai/core/services/app_controller.dart';
import 'package:safedrive_ai/core/services/location_service.dart';
import 'package:safedrive_ai/core/services/motion_service.dart';
import 'package:safedrive_ai/core/services/session_controller.dart';
import 'package:safedrive_ai/features/driver_monitoring/data/camera_face_analyzer.dart';
import 'package:safedrive_ai/features/driver_monitoring/domain/face_metrics.dart';
import 'package:safedrive_ai/features/driving_detection/domain/driving_detector.dart';
import 'package:safedrive_ai/features/drowsiness/domain/drowsiness_engine.dart';
import 'package:safedrive_ai/features/drowsiness/presentation/alert_screens.dart';
import 'package:safedrive_ai/features/emergency/data/contacts_repository.dart';
import 'package:safedrive_ai/features/emergency/domain/emergency_workflow.dart';
import 'package:safedrive_ai/features/settings/data/settings_repository.dart';
import 'package:safedrive_ai/features/settings/domain/app_settings.dart';
import 'package:safedrive_ai/features/trips/data/trip_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _Gw implements EmergencyGateway {
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError();
}

const _started = DrivingStatus(state: DrivingState.driving, confidence: 1, manual: true, event: DrivingEvent.started);
const _ended = DrivingStatus(state: DrivingState.ended, confidence: 0, manual: false, event: DrivingEvent.ended);

/// Synthetic frames (test fixtures) fed through the real camera callback.
class _Feed {
  _Feed(this.s);
  final SessionController s;
  final start = DateTime.now();
  int ms = 0;

  FaceSample _f(double p, {bool face = true}) => FaceSample(
      time: start.add(Duration(milliseconds: ms)),
      facePresent: face,
      quality: face ? 0.9 : 0,
      ear: face ? (p > 0.5 ? 0.3 : 0.21) : null,
      eyeOpenProbability: face ? p : null,
      leftEyeOpenProbability: face ? p : null,
      rightEyeOpenProbability: face ? p : null,
      mar: 0.1,
      pitch: 0,
      yaw: 0,
      roll: 0);

  void play(int durMs, double p, {bool face = true}) {
    for (final end = ms + durMs; ms < end; ms += 83) {
      s.camera.onSample!(_f(p, face: face));
    }
  }

  void open(int d) => play(d, 0.95);
  void closed(int d) => play(d, 0.04);
}

/// Camera that "runs" without hardware (tests only).
class _FakeCamera extends CameraFaceAnalyzer {
  @override
  Future<void> start(CameraLens lens) async {
    state = CameraState.running;
    notifyListeners();
  }

  @override
  Future<void> stop() async {
    state = CameraState.off;
    notifyListeners();
  }
}

Future<(SessionController, List<MethodCall>)> _pump(WidgetTester tester, {CameraFaceAnalyzer? camera}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final calls = <MethodCall>[];
  const ch = MethodChannel('qa.safedrive/native');
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(ch, (c) async {
    calls.add(c);
    if (c.method == 'startAlarm') return {'soundRequested': true, 'soundPlaying': true, 'alarmVolume': 5, 'alarmVolumeMax': 7};
    return null;
  });
  addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(ch, null));
  final em = EmergencyWorkflow(gateway: _Gw(), contactsLoader: () async => const []);
  final trips = TripRepository(factory: databaseFactoryFfiNoIsolate, path: inMemoryDatabasePath);
  final s = SessionController(
    native: NativeBridge(),
    location: LocationService(),
    motion: MotionService(),
    camera: camera ?? CameraFaceAnalyzer(),
    trips: trips,
    emergency: em,
  );
  final app = AppController(settingsRepo: SettingsRepository(), contactsRepo: ContactsRepository())
    ..settings = const AppSettings(autoStartMonitoring: false, criticalToSos: false)
    ..session = s
    ..emergency = em;
  s.applySettings(app.settings);
  await tester.pumpWidget(AppScope(app: app, session: s, emergency: em, trips: trips, native: NativeBridge(), child: const SafeDriveApp()));
  await tester.pump();
  return (s, calls);
}

int _alarms(List<MethodCall> c) => c.where((m) => m.method == 'startAlarm').length;

void main() {
  setUpAll(sqfliteFfiInit);

  testWidgets('1+4: eyes closed 3 s, no session, GPS unknown: no alert, no alarm, no overlay', (tester) async {
    final (s, calls) = await _pump(tester);
    final f = _Feed(s)
      ..open(10000)
      ..closed(3100)
      ..open(2000)
      ..closed(3100);
    await tester.pump(const Duration(milliseconds: 400));
    expect(f.s.attention.isTracking, isTrue);
    expect(s.alertState.activeAlert, DrowsinessLevel.normal);
    expect(s.alertState.gate, AlertGate.noSession);
    expect(_alarms(calls), 0);
    expect(find.byType(CriticalAlertScreen), findsNothing);
    expect(find.byType(EarlyWarningScreen), findsNothing);
  });

  testWidgets('diagnostics log every closure with its alert decision, and a session summary', (tester) async {
    final (s, _) = await _pump(tester);
    diagLog.clear();
    final f = _Feed(s)
      ..open(10000)
      ..closed(3100)
      ..open(1000)
      ..closed(250) // a blink is not logged
      ..open(1000);
    var closures = diagLog.lines.where((l) => l.contains('eyes closed')).toList();
    expect(closures, hasLength(1));
    expect(closures.single, contains('gate=noSession'));
    expect(closures.single, contains('peak=normal'));

    await tester.runAsync(() => s.debugApplyDriving(_started));
    f
      ..open(500)
      ..closed(1300)
      ..open(1000);
    closures = diagLog.lines.where((l) => l.contains('eyes closed')).toList();
    expect(closures, hasLength(2));
    expect(closures.last, contains('gate=authorized'));
    await tester.runAsync(() => s.debugApplyDriving(_ended));
    final summary = diagLog.lines.lastWhere((l) => l.contains('session ended'));
    expect(summary, contains('long closures=1'));
    expect(summary, contains('max closure=1.'));
  });

  testWidgets('parked closures before a session do not accumulate into a driving alert', (tester) async {
    final (s, calls) = await _pump(tester);
    final f = _Feed(s)
      ..open(10000)
      ..closed(1300)
      ..open(3000)
      ..closed(1300)
      ..open(3000);
    expect(s.attention.longClosuresInWindow, 2); // measured while parked
    await tester.runAsync(() => s.debugApplyDriving(_started));
    f.open(500);
    expect(s.attention.longClosuresInWindow, 0, reason: 'evidence reset at session start');
    // One long closure in the session is not repeated fatigue.
    f
      ..closed(1300)
      ..open(2000);
    expect(s.alertState.activeAlert, DrowsinessLevel.normal);
    expect(_alarms(calls), 0);
    // A second one in the same session is.
    f
      ..closed(1300)
      ..open(500);
    expect(s.alertState.activeAlert, DrowsinessLevel.early);
    await tester.runAsync(() => s.debugApplyDriving(_ended));
  });

  testWidgets('3+5+9: closure in a session (GPS unknown) is critical; ending the session clears it and stops the alarm',
      (tester) async {
    final (s, calls) = await _pump(tester);
    final f = _Feed(s)..open(10000);
    await tester.runAsync(() => s.debugApplyDriving(_started));
    f.closed(2300);
    await tester.pump(const Duration(milliseconds: 400));
    expect(s.alertState.activeAlert, DrowsinessLevel.critical);
    expect(s.alertState.gate, AlertGate.authorized);
    expect(_alarms(calls), 1);
    expect(find.byType(CriticalAlertScreen), findsOneWidget);

    calls.clear();
    await tester.runAsync(() => s.debugApplyDriving(_ended));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 400));
    expect(uiAlertTrace.shown, 'none');
    expect(s.alertState.activeAlert, DrowsinessLevel.normal);
    expect(s.drowsiness.state.activeAlert, DrowsinessLevel.normal, reason: 'engine reset, not only the UI');
    expect(calls.where((c) => c.method == 'stopAlarm'), isNotEmpty);
    expect(find.byType(CriticalAlertScreen), findsNothing);

    // Frames keep arriving after the session: no escalation, no new alarm.
    f.closed(40000);
    await tester.pump(const Duration(milliseconds: 400));
    expect(_alarms(calls), 0);
    expect(s.alertState.gate, AlertGate.noSession);
  });

  testWidgets('10: a new session does not reuse the previous session\'s fatigue evidence', (tester) async {
    final (s, calls) = await _pump(tester);
    final f = _Feed(s)..open(10000);
    await tester.runAsync(() => s.debugApplyDriving(_started));
    f
      ..closed(1300)
      ..open(2000);
    expect(s.attention.longClosuresInWindow, 1);
    await tester.runAsync(() => s.debugApplyDriving(_ended));
    await tester.runAsync(() => s.debugApplyDriving(_started));
    f
      ..closed(1300)
      ..open(2000);
    expect(s.attention.longClosuresInWindow, 1);
    expect(s.alertState.activeAlert, DrowsinessLevel.normal);
    expect(_alarms(calls), 0);
    await tester.runAsync(() => s.debugApplyDriving(_ended));
  });

  testWidgets('11: camera loss during a session never produces a closure or an alert', (tester) async {
    final (s, calls) = await _pump(tester);
    final f = _Feed(s)..open(10000);
    await tester.runAsync(() => s.debugApplyDriving(_started));
    f.play(8000, 0, face: false);
    expect(s.attention.currentClosureMs, 0);
    expect(s.alertState.gate, AlertGate.trackingUnavailable);
    expect(s.alertState.activeAlert, DrowsinessLevel.normal);
    expect(_alarms(calls), 0);
    await tester.runAsync(() => s.debugApplyDriving(_ended));
  });

  testWidgets('monitoring keeps the camera running in the background, and releases it when stopped', (tester) async {
    final (s, calls) = await _pump(tester, camera: _FakeCamera());
    List<Object?> keeps() =>
        calls.where((c) => c.method == 'setBackgroundCamera').map((c) => (c.arguments as Map)['keep']).toList();
    await s.startMonitoring();
    expect(keeps(), [true]);
    // The camera foreground service is started first (Android requires it
    // for camera use in the background).
    final fgs = calls.indexWhere((c) => c.method == 'startForegroundService' && (c.arguments as Map)['camera'] == true);
    final keep = calls.indexWhere((c) => c.method == 'setBackgroundCamera');
    expect(fgs, greaterThanOrEqualTo(0));
    expect(fgs, lessThan(keep));
    await s.stopMonitoring();
    expect(keeps(), [true, false]);
    await tester.pump(const Duration(seconds: 1));
  });
}
