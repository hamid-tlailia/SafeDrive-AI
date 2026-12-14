import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:safedrive_ai/core/l10n/gen/app_localizations.dart';
import 'package:safedrive_ai/core/platform/native_bridge.dart';
import 'package:safedrive_ai/core/routing/app_scope.dart';
import 'package:safedrive_ai/core/services/app_controller.dart';
import 'package:safedrive_ai/core/services/location_service.dart';
import 'package:safedrive_ai/core/services/motion_service.dart';
import 'package:safedrive_ai/core/services/permission_service.dart';
import 'package:safedrive_ai/core/services/session_controller.dart';
import 'package:safedrive_ai/features/driver_monitoring/data/camera_face_analyzer.dart';
import 'package:safedrive_ai/features/emergency/data/contacts_repository.dart';
import 'package:safedrive_ai/features/emergency/domain/emergency_workflow.dart';
import 'package:safedrive_ai/features/settings/data/settings_repository.dart';
import 'package:safedrive_ai/features/settings/presentation/permissions_screen.dart';
import 'package:safedrive_ai/features/trips/data/trip_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _Gw implements EmergencyGateway {
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError();
}

class _FakePerms extends PermissionService {
  _FakePerms(this.state);
  final Map<AppPermission, PermissionStatus> state;
  final requested = <AppPermission>[];
  int settingsOpened = 0;

  @override
  Future<Map<AppPermission, PermissionStatus>> statuses() async => Map.of(state);

  @override
  Future<PermissionStatus> request(AppPermission p) async {
    requested.add(p);
    return state[p] = PermissionStatus.granted;
  }

  @override
  Future<bool> openSystemSettings() async {
    settingsOpened++;
    return true;
  }
}

Future<AppController> _pump(WidgetTester tester, _FakePerms perms) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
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
    ..session = s
    ..emergency = em;
  await tester.pumpWidget(AppScope(
    app: app,
    session: s,
    emergency: em,
    trips: trips,
    native: NativeBridge(),
    child: MaterialApp(
      locale: const Locale('ar'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
      home: PermissionsIntroScreen(service: perms),
    ),
  ));
  await tester.pump();
  await tester.pump();
  return app;
}

void main() {
  setUpAll(sqfliteFfiInit);

  testWidgets('lists granted and missing permissions; Enable asks only for that one', (tester) async {
    final perms = _FakePerms({
      AppPermission.camera: PermissionStatus.granted,
      AppPermission.location: PermissionStatus.denied,
      AppPermission.notifications: PermissionStatus.permanentlyDenied,
    });
    await _pump(tester, perms);
    expect(find.text('الكاميرا'), findsOneWidget);
    expect(find.byKey(const ValueKey('perm-camera')), findsOneWidget);
    expect(find.byKey(const ValueKey('perm-location')), findsOneWidget);
    // Granted row has no button; the two others do.
    expect(find.descendant(of: find.byKey(const ValueKey('perm-camera')), matching: find.byType(TextButton)),
        findsNothing);

    await tester.tap(find.descendant(of: find.byKey(const ValueKey('perm-location')), matching: find.byType(TextButton)));
    await tester.pump();
    await tester.pump();
    expect(perms.requested, [AppPermission.location]);
    expect(find.descendant(of: find.byKey(const ValueKey('perm-location')), matching: find.byType(TextButton)),
        findsNothing);

    // Permanently denied: no new request, opens system settings instead.
    final settingsBtn =
        find.descendant(of: find.byKey(const ValueKey('perm-notifications')), matching: find.byType(TextButton));
    await tester.ensureVisible(settingsBtn);
    await tester.pump();
    await tester.tap(settingsBtn);
    await tester.pump();
    await tester.pump();
    expect(perms.requested, [AppPermission.location]);
    expect(perms.settingsOpened, 1);
  });

  testWidgets('nothing is requested automatically; Continue is remembered', (tester) async {
    final perms = _FakePerms({AppPermission.camera: PermissionStatus.denied});
    final app = await _pump(tester, perms);
    expect(perms.requested, isEmpty);
    expect(app.settings.permissionsIntroSeen, isFalse);
    await tester.tap(find.byKey(const ValueKey('perm-continue')));
    await tester.pump();
    expect(app.settings.permissionsIntroSeen, isTrue);
  });

  testWidgets('the ask-on-driving switch is on the screen and saves', (tester) async {
    final app = await _pump(tester, _FakePerms({}));
    expect(app.settings.askOnDriving, isTrue);
    await tester.tap(find.byType(Switch));
    await tester.pump();
    expect(app.settings.askOnDriving, isFalse);
  });
}
