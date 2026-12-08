import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safedrive_ai/app.dart';
import 'package:safedrive_ai/core/platform/native_bridge.dart';
import 'package:safedrive_ai/core/routing/app_scope.dart';
import 'package:safedrive_ai/core/services/app_controller.dart';
import 'package:safedrive_ai/core/services/location_service.dart';
import 'package:safedrive_ai/core/services/motion_service.dart';
import 'package:safedrive_ai/core/services/session_controller.dart';
import 'package:safedrive_ai/features/driver_monitoring/data/camera_face_analyzer.dart';
import 'package:safedrive_ai/features/driver_monitoring/domain/face_metrics.dart';
import 'package:safedrive_ai/features/drowsiness/domain/drowsiness_engine.dart';
import 'package:safedrive_ai/features/emergency/data/contacts_repository.dart';
import 'package:safedrive_ai/features/emergency/domain/emergency_models.dart';
import 'package:safedrive_ai/features/emergency/domain/emergency_workflow.dart';
import 'package:safedrive_ai/features/settings/data/settings_repository.dart';
import 'package:safedrive_ai/features/settings/domain/app_settings.dart';
import 'package:safedrive_ai/features/trips/data/trip_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Records what would be sent (test fixture, no real SMS).
class _RecGw implements EmergencyGateway {
  final sms = <String>[];
  @override
  Future<bool> canSendSmsAutomatically() async => true;
  @override
  Future<bool> canCallAutomatically() async => true;
  @override
  Future<ActionStatus> sendSms(String p, String m) async {
    sms.add(p);
    return ActionStatus.success;
  }

  @override
  Future<ActionStatus> composeSms(List<String> p, String m) async => ActionStatus.needsUser;
  @override
  Future<ActionStatus> placeCall(String p) async => ActionStatus.success;
  @override
  Future<ActionStatus> openDialer(String p) async => ActionStatus.needsUser;
  @override
  Future<LocationFix?> currentLocation(Duration t) async => null;
}

const _contact = EmergencyContact(id: '1', name: 'Test', phone: '+97455550001', priority: 1);

/// End-to-end: a red alert nobody answers must reach the contact's SMS.
/// Uses the real session start path (startManualSession), the real 1 s
/// evaluation timer and the real emergency countdown. Durations are
/// shortened; the code path is the production one.
void main() {
  setUpAll(sqfliteFfiInit);

  testWidgets('unanswered critical alert -> emergency countdown -> SMS to contact', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    const ch = MethodChannel('qa.safedrive/native');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(ch, (c) async {
      if (c.method == 'startAlarm') return {'soundRequested': true, 'soundPlaying': true, 'alarmVolume': 5, 'alarmVolumeMax': 7};
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(ch, null));
    // Phone sensors are not available in tests: silent stand-ins.
    const sensorsMethod = MethodChannel('dev.fluttercommunity.plus/sensors/method');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(sensorsMethod, (c) async => null);
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(sensorsMethod, null));
    for (final name in ['accelerometer', 'gyroscope', 'user_accel', 'magnetometer', 'barometer']) {
      final sc = MethodChannel('dev.fluttercommunity.plus/sensors/$name');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(sc, (c) async => null);
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(sc, null));
    }

    final gw = _RecGw();
    final em = EmergencyWorkflow(gateway: gw, contactsLoader: () async => const [_contact])
      ..config = const EmergencyConfig(crashCountdownSec: 2);
    final trips = TripRepository(factory: databaseFactoryFfiNoIsolate, path: inMemoryDatabasePath);
    final s = SessionController(
      native: NativeBridge(),
      location: LocationService(),
      motion: MotionService(),
      camera: CameraFaceAnalyzer(),
      trips: trips,
      emergency: em,
    );
    final app = AppController(settingsRepo: SettingsRepository(), contactsRepo: ContactsRepository())
      ..settings = const AppSettings(autoStartMonitoring: false, criticalToSos: true, criticalToSosSec: 2)
      ..session = s
      ..emergency = em;
    s.applySettings(app.settings);
    await tester.pumpWidget(AppScope(app: app, session: s, emergency: em, trips: trips, native: NativeBridge(), child: const SafeDriveApp()));
    await tester.pump();

    await tester.runAsync(() async {
      await s.startManualSession();
      // Real-time frames (the controller compares with DateTime.now()).
      FaceSample f(double p) => FaceSample(
          time: DateTime.now(),
          facePresent: true,
          quality: 0.9,
          ear: p > 0.5 ? 0.3 : 0.21,
          eyeOpenProbability: p,
          leftEyeOpenProbability: p,
          rightEyeOpenProbability: p,
          mar: 0.1,
          pitch: 0,
          yaw: 0,
          roll: 0);
      Future<void> play(int ms, double p) async {
        final end = DateTime.now().add(Duration(milliseconds: ms));
        while (DateTime.now().isBefore(end)) {
          s.camera.onSample!(f(p));
          await Future<void>.delayed(const Duration(milliseconds: 83));
        }
      }

      await play(6000, 0.95);
      await play(2600, 0.04); // eyes closed, motion unknown -> red
      expect(s.alertState.activeAlert, DrowsinessLevel.critical);
      // Nobody presses "I'm awake": wait past criticalToSosSec + countdown.
      for (var i = 0; i < 80 && gw.sms.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      expect(em.isActive || em.phase != EmergencyPhase.idle, isTrue, reason: 'emergency workflow must start');
    });
    for (var i = 0; i < 20 && gw.sms.isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pump();
    }
    expect(gw.sms, ['+97455550001']);
    await tester.runAsync(() => s.stopSession());
  });
}
