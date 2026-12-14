import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safedrive_ai/app.dart';
import 'package:safedrive_ai/core/platform/native_bridge.dart';
import 'package:safedrive_ai/core/routing/app_scope.dart';
import 'package:safedrive_ai/core/services/app_controller.dart';
import 'package:safedrive_ai/core/services/location_service.dart';
import 'package:safedrive_ai/core/services/motion_service.dart';
import 'package:safedrive_ai/core/services/session_controller.dart';
import 'package:safedrive_ai/features/driver_monitoring/data/camera_face_analyzer.dart';
import 'package:safedrive_ai/features/driving_detection/domain/driving_detector.dart';
import 'package:safedrive_ai/features/driving_detection/presentation/drive_prompt_card.dart';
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

const _auto = DrivingStatus(state: DrivingState.driving, confidence: 1, manual: false, event: DrivingEvent.started);
const _manual = DrivingStatus(state: DrivingState.driving, confidence: 1, manual: true, event: DrivingEvent.started);
const _ended = DrivingStatus(state: DrivingState.ended, confidence: 0, manual: false, event: DrivingEvent.ended);

Future<(SessionController, AppController, List<MethodCall>)> _pump(WidgetTester tester, AppSettings settings) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final calls = <MethodCall>[];
  const ch = MethodChannel('qa.safedrive/native');
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(ch, (c) async {
    calls.add(c);
    return null;
  });
  addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(ch, null));
  final em = EmergencyWorkflow(gateway: _Gw(), contactsLoader: () async => const []);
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
    ..settings = settings
    ..session = s
    ..emergency = em;
  s.applySettings(app.settings);
  await tester.pumpWidget(AppScope(app: app, session: s, emergency: em, trips: trips, native: NativeBridge(), child: const SafeDriveApp()));
  await tester.pump();
  return (s, app, calls);
}

void main() {
  setUpAll(sqfliteFfiInit);

  testWidgets('driving detected automatically, tracking off: asks on screen; Not now hides it', (tester) async {
    final (s, _, _) = await _pump(tester, const AppSettings(autoStartMonitoring: false, criticalToSos: false));
    expect(find.byType(DrivePromptCard), findsNothing);
    await tester.runAsync(() => s.debugApplyDriving(_auto));
    await tester.pump();
    expect(s.drivePromptPending, isTrue);
    expect(find.byType(DrivePromptCard), findsOneWidget);
    expect(find.text('هل تريد تفعيل تتبع الانتباه؟'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('drive-prompt-no')));
    await tester.pump();
    expect(s.drivePromptPending, isFalse);
    expect(find.byType(DrivePromptCard), findsNothing);
    expect(s.isMonitoring, isFalse, reason: 'Not now must not start the camera');
    await tester.runAsync(() => s.debugApplyDriving(_ended));
  });

  testWidgets('Yes asks to start tracking and hides the card', (tester) async {
    final (s, _, _) = await _pump(tester, const AppSettings(autoStartMonitoring: false, criticalToSos: false));
    await tester.runAsync(() => s.debugApplyDriving(_auto));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('drive-prompt-yes')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    expect(s.drivePromptPending, isFalse);
    expect(s.monitoringRequested, isTrue);
    expect(find.byType(DrivePromptCard), findsNothing);
    await tester.runAsync(() => s.debugApplyDriving(_ended));
  });

  testWidgets('no question when the driver turned it off, or started the trip by hand', (tester) async {
    final (s, _, _) = await _pump(
        tester, const AppSettings(autoStartMonitoring: false, criticalToSos: false, askOnDriving: false));
    await tester.runAsync(() => s.debugApplyDriving(_auto));
    await tester.pump();
    expect(s.drivePromptPending, isFalse);
    expect(find.byType(DrivePromptCard), findsNothing);
    await tester.runAsync(() => s.debugApplyDriving(_ended));

    s.applySettings(const AppSettings(autoStartMonitoring: false, criticalToSos: false));
    await tester.runAsync(() => s.debugApplyDriving(_manual));
    await tester.pump();
    expect(s.drivePromptPending, isFalse, reason: 'a manual start already means the driver chose');
    await tester.runAsync(() => s.debugApplyDriving(_ended));
  });

  testWidgets('session end clears the question; turning the setting off clears it too', (tester) async {
    final (s, _, _) = await _pump(tester, const AppSettings(autoStartMonitoring: false, criticalToSos: false));
    await tester.runAsync(() => s.debugApplyDriving(_auto));
    expect(s.drivePromptPending, isTrue);
    await tester.runAsync(() => s.debugApplyDriving(_ended));
    await tester.pump();
    expect(s.drivePromptPending, isFalse);
    expect(find.byType(DrivePromptCard), findsNothing);

    await tester.runAsync(() => s.debugApplyDriving(_auto));
    expect(s.drivePromptPending, isTrue);
    s.applySettings(const AppSettings(autoStartMonitoring: false, criticalToSos: false, askOnDriving: false));
    expect(s.drivePromptPending, isFalse);
    await tester.runAsync(() => s.debugApplyDriving(_ended));
  });

  testWidgets('the setting reaches the native side only when it changes', (tester) async {
    final (s, _, calls) = await _pump(tester, const AppSettings(autoStartMonitoring: false));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    var pushes = calls.where((c) => c.method == 'setAskOnDriving').toList();
    expect(pushes, hasLength(1));
    expect(pushes.single.arguments, {'ask': true});
    s.applySettings(const AppSettings(autoStartMonitoring: false));
    s.applySettings(const AppSettings(autoStartMonitoring: false, askOnDriving: false));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    pushes = calls.where((c) => c.method == 'setAskOnDriving').toList();
    expect(pushes, hasLength(2));
    expect(pushes.last.arguments, {'ask': false});
  });
}
