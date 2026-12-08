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
import 'package:safedrive_ai/features/driving_detection/domain/driving_detector.dart';
import 'package:safedrive_ai/features/emergency/data/contacts_repository.dart';
import 'package:safedrive_ai/features/emergency/domain/emergency_models.dart';
import 'package:safedrive_ai/features/emergency/domain/emergency_workflow.dart';
import 'package:safedrive_ai/features/settings/data/settings_repository.dart';
import 'package:safedrive_ai/features/trips/data/trip_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// First contact's SMS succeeds, second fails; call starts (test fixture).
class _HalfGw implements EmergencyGateway {
  @override
  Future<bool> canSendSmsAutomatically() async => true;
  @override
  Future<bool> canCallAutomatically() async => true;
  @override
  Future<ActionStatus> sendSms(String p, String m) async => p.endsWith('1') ? ActionStatus.success : ActionStatus.failed;
  @override
  Future<ActionStatus> composeSms(List<String> p, String m) async => ActionStatus.needsUser;
  @override
  Future<ActionStatus> placeCall(String p) async => ActionStatus.success;
  @override
  Future<ActionStatus> openDialer(String p) async => ActionStatus.needsUser;
  @override
  Future<LocationFix?> currentLocation(Duration t) async => null;
}

const _c = [
  EmergencyContact(id: '1', name: 'A', phone: '+97455550001', priority: 1),
  EmergencyContact(id: '2', name: 'B', phone: '+97455550002', priority: 2),
];

Future<(SessionController, EmergencyWorkflow)> _pump(WidgetTester tester,
    {List<EmergencyContact> contacts = _c, bool canSendSms = true}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  const ch = MethodChannel('qa.safedrive/native');
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(ch, (c) async {
    if (c.method == 'capabilities') return {'hasTelephony': true, 'canSendSms': canSendSms, 'canCall': true};
    return null;
  });
  addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(ch, null));
  final em = EmergencyWorkflow(gateway: _HalfGw(), contactsLoader: () async => contacts)
    ..config = const EmergencyConfig(sosCountdownSec: 0, smsRetryDelay: Duration.zero);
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
    ..contacts = contacts
    ..session = s
    ..emergency = em;
  await tester.pumpWidget(AppScope(app: app, session: s, emergency: em, trips: trips, native: NativeBridge(), child: const SafeDriveApp()));
  await tester.pump();
  return (s, em);
}

void main() {
  setUpAll(sqfliteFfiInit);

  testWidgets('12: one failed SMS shows "partially completed", never all-success', (tester) async {
    final (_, em) = await _pump(tester);
    em.startCountdown(EmergencyTrigger.manualSos);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(em.phase, EmergencyPhase.completed);
    expect(em.outcome, EmergencyOutcome.partial);
    expect(find.text('اكتملت بعض الإجراءات فقط'), findsOneWidget);
    expect(find.text('تمت جميع الإجراءات المطلوبة'), findsNothing);
    expect(find.text('جزئي'), findsOneWidget); // notify step
    expect(find.text('فشل'), findsNWidgets(2)); // contact B's SMS + location (none in this fixture)
    expect(find.text('قبلها نظام الهاتف'), findsOneWidget); // contact A's SMS
    em.dismiss();
    await tester.pump(const Duration(seconds: 1));
  });

  for (final allowed in [false, true]) {
    testWidgets('dashboard warns before the trip when automatic SMS is not allowed (allowed=$allowed)', (tester) async {
      final (s, _) = await _pump(tester, canSendSms: allowed);
      await tester.runAsync(s.refreshReadiness);
      await tester.pump();
      expect(s.smsReady, allowed);
      expect(find.text('رسائل الطوارئ التلقائية غير مسموحة. اضغط للسماح بإرسال الرسائل.'),
          allowed ? findsNothing : findsOneWidget);
      expect(find.text('الرسائل غير مسموحة'), allowed ? findsNothing : findsOneWidget);
      expect(find.text('جاهز'), allowed ? findsOneWidget : findsNothing);
    });
  }

  testWidgets('13: no contacts: says nothing was sent', (tester) async {
    final (_, em) = await _pump(tester, contacts: const []);
    em.startCountdown(EmergencyTrigger.manualSos);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(em.outcome, EmergencyOutcome.noContacts);
    expect(find.text('لم يُرسل شيء: لا توجد جهات اتصال طوارئ'), findsOneWidget);
    em.dismiss();
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('14: candidate driving is never presented as confirmed', (tester) async {
    final (s, _) = await _pump(tester);
    s.drivingStatus = const DrivingStatus(
        state: DrivingState.candidate,
        confidence: 1.0,
        manual: false,
        progress: 0.999,
        evidence: DrivingEvidence.activityAndSpeed);
    s.debugNotify();
    await tester.pump();
    expect(find.text('جارٍ التحقق من وجود مركبة'), findsOneWidget);
    expect(find.textContaining('التحقق 99٪'), findsOneWidget);
    expect(find.textContaining('100'), findsNothing);
    expect(find.text('تم تأكيد القيادة'), findsNothing);

    s.drivingStatus = const DrivingStatus(
        state: DrivingState.candidate, confidence: 0.5, manual: false, evidence: DrivingEvidence.vehicleActivityOnly);
    s.debugNotify();
    await tester.pump();
    expect(find.textContaining('بانتظار سرعة GPS موثوقة'), findsOneWidget);

    s.drivingStatus = const DrivingStatus(state: DrivingState.driving, confidence: 1, manual: false, progress: 1);
    s.debugNotify();
    await tester.pump();
    expect(find.text('تم تأكيد القيادة'), findsOneWidget);
  });
}
