import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp, Scrollable, ValueKey;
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
import 'package:safedrive_ai/features/emergency/domain/emergency_models.dart';
import 'package:safedrive_ai/features/emergency/domain/emergency_workflow.dart';
import 'package:safedrive_ai/features/settings/data/settings_repository.dart';
import 'package:safedrive_ai/features/trips/data/trip_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _Gw implements EmergencyGateway {
  final sent = <String>[];
  @override
  Future<bool> canSendSmsAutomatically() async => true;
  @override
  Future<bool> canCallAutomatically() async => true;
  @override
  Future<ActionStatus> sendSms(String p, String m) async {
    sent.add(p);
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

const _c = [EmergencyContact(id: '1', name: 'A', phone: '+97455550001', priority: 1)];

Future<(SessionController, EmergencyWorkflow, _Gw)> _pump(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final gw = _Gw();
  final em = EmergencyWorkflow(gateway: gw, contactsLoader: () async => _c);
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
    ..contacts = _c
    ..session = s
    ..emergency = em;
  await tester.pumpWidget(AppScope(app: app, session: s, emergency: em, trips: trips, native: NativeBridge(), child: const SafeDriveApp()));
  await tester.pump();
  return (s, em, gw);
}

void main() {
  setUpAll(sqfliteFfiInit);
  testWidgets('crash: "I am OK" cancels countdown, nothing is sent', (tester) async {
    final (_, em, gw) = await _pump(tester);
    em.startCountdown(EmergencyTrigger.crash);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('هل أنت بخير؟'), findsOneWidget);
    expect(find.text('00:30'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    expect(find.text('00:27'), findsOneWidget);

    await tester.tap(find.text('أنا بخير'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(em.phase, EmergencyPhase.cancelled);
    expect(find.text('تم إلغاء العملية'), findsOneWidget);
    await tester.pump(const Duration(seconds: 40));
    expect(gw.sent, isEmpty);

    await tester.tap(find.text('إغلاق'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(em.phase, EmergencyPhase.idle);
  });

  testWidgets('crash: "request help" dispatches immediately with truthful status', (tester) async {
    final (_, em, gw) = await _pump(tester);
    em.startCountdown(EmergencyTrigger.crash);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('طلب المساعدة'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(gw.sent, ['+97455550001']);
    expect(em.phase, EmergencyPhase.completed);
    expect(em.outcome, EmergencyOutcome.allSucceeded);
    expect(find.text('تمت جميع الإجراءات المطلوبة'), findsOneWidget);
    expect(find.text('بدأ الاتصال (لا يعني الرد)'), findsWidgets);
    // Location was unavailable: the UI must say so, not show success.
    expect(find.text('الموقع غير متاح'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('إغلاق'), 200, scrollable: find.byType(Scrollable).last);
    await tester.tap(find.text('إغلاق'));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('dashboard: the ring is the start button, no bottom start button', (tester) async {
    final (s, _, _) = await _pump(tester);
    expect(s.isSessionActive, isFalse);
    // The ring carries the "Start monitoring" pill and is tappable.
    expect(find.byKey(const ValueKey('ring-button')), findsOneWidget);
    expect(find.byKey(const ValueKey('ring-start')), findsOneWidget);
    // "Start monitoring" appears once: inside the ring, not as a bar button.
    expect(find.text('بدء المراقبة'), findsOneWidget);
    expect(
      find.ancestor(of: find.text('بدء المراقبة'), matching: find.byKey(const ValueKey('ring-button'))),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('stop-monitoring')), findsNothing);
  });

  testWidgets('early warning shows and "OK" acknowledges it', (tester) async {
    final (s, _, _) = await _pump(tester);
    s.alertState = const DrowsinessState(level: DrowsinessLevel.early, activeAlert: DrowsinessLevel.early);
    s.debugNotify();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('تنبيه النعاس المبكر'), findsOneWidget);
    // Compact window: well short of the full screen, app visible above it.
    final screen = tester.getSize(find.byType(MaterialApp).first);
    expect(tester.getSize(find.byKey(const ValueKey('early-panel'))).height, lessThan(screen.height * 0.55));
    expect(tester.getTopLeft(find.byKey(const ValueKey('early-panel'))).dy, greaterThan(screen.height * 0.3));
    // "Ignore" is disabled for the first 5 s.
    expect(find.text('تجاهل (5 ثوانٍ)'), findsOneWidget);
    await tester.tap(find.text('حسناً'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 2));
    expect(s.alertState.activeAlert, DrowsinessLevel.normal);
    expect(find.text('تنبيه النعاس المبكر'), findsNothing);
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('eyes closed > 2 s in a session: samples reach engine, native alarm and critical overlay', (tester) async {
    final calls = <MethodCall>[];
    const ch = MethodChannel('qa.safedrive/native');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(ch, (c) async {
      calls.add(c);
      if (c.method == 'startAlarm') {
        return {'soundRequested': true, 'soundPlaying': true, 'alarmVolume': 5, 'alarmVolumeMax': 7,
            'vibrationRequested': true, 'vibrating': true};
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(ch, null));
    final (s, _, _) = await _pump(tester);
    final feed = s.camera.onSample!;
    final start = DateTime.now();
    FaceSample f(int ms, double p) => FaceSample(
        time: start.add(Duration(milliseconds: ms)), facePresent: true, quality: 0.9, ear: p > 0.5 ? 0.3 : 0.21,
        eyeOpenProbability: p, leftEyeOpenProbability: p, rightEyeOpenProbability: p, mar: 0.1, pitch: 0, yaw: 0, roll: 0);
    var ms = 0;
    for (; ms < 10000; ms += 83) {
      feed(f(ms, 0.95));
    }
    expect(s.attention.isTracking, isTrue);
    expect(find.byType(CriticalAlertScreen), findsNothing);
    // Alerts require a confirmed driving session (manual start here).
    await tester.runAsync(() => s.debugApplyDriving(const DrivingStatus(
        state: DrivingState.driving, confidence: 1, manual: true, event: DrivingEvent.started)));
    for (final end = ms + 2300; ms < end; ms += 83) {
      feed(f(ms, 0.04));
    }
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));

    expect(s.alertState.activeAlert, DrowsinessLevel.critical);
    final alarm = calls.where((c) => c.method == 'startAlarm').toList();
    expect(alarm, isNotEmpty);
    expect((alarm.last.arguments as Map)['critical'], isTrue);
    expect(s.lastAlarmReport?.audible, isTrue);
    expect(find.byType(CriticalAlertScreen), findsOneWidget);
    expect(uiAlertTrace.shown, 'critical');
  });
}
