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
import 'package:safedrive_ai/features/emergency/data/contacts_repository.dart';
import 'package:safedrive_ai/features/emergency/domain/emergency_workflow.dart';
import 'package:safedrive_ai/features/profile/data/profile_repository.dart';
import 'package:safedrive_ai/features/profile/domain/driver_profile.dart';
import 'package:safedrive_ai/features/profile/presentation/profile_screens.dart';
import 'package:safedrive_ai/features/settings/data/settings_repository.dart';
import 'package:safedrive_ai/features/settings/presentation/permissions_screen.dart';
import 'package:safedrive_ai/features/trips/data/trip_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// In-memory stand-in for the encrypted store (test only).
class _MemRepo extends ProfileRepository {
  String? stored;
  @override
  Future<(bool, DriverProfile?)> load() async => (true, stored == null ? null : DriverProfile.decode(stored!));
  @override
  Future<void> save(DriverProfile p) async => stored = p.encode();
  @override
  Future<void> delete() async => stored = null;
}

class _NoGw implements EmergencyGateway {
  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError();
}

Future<(AppController, _MemRepo)> _pump(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final repo = _MemRepo();
  final em = EmergencyWorkflow(gateway: _NoGw(), contactsLoader: () async => const []);
  final trips = TripRepository(factory: databaseFactoryFfiNoIsolate, path: inMemoryDatabasePath);
  final s = SessionController(
    native: NativeBridge(),
    location: LocationService(),
    motion: MotionService(),
    camera: CameraFaceAnalyzer(),
    trips: trips,
    emergency: em,
  );
  final app = AppController(settingsRepo: SettingsRepository(), contactsRepo: ContactsRepository(), profileRepo: repo)
    ..session = s
    ..emergency = em;
  final (loaded, p) = await repo.load();
  app
    ..profileLoaded = loaded
    ..profile = p;
  await tester.pumpWidget(AppScope(app: app, session: s, emergency: em, trips: trips, native: NativeBridge(), child: const SafeDriveApp()));
  await tester.pump();
  return (app, repo);
}

void main() {
  setUpAll(sqfliteFfiInit);

  testWidgets('first launch: onboarding requires a name, then opens the app', (tester) async {
    final (app, repo) = await _pump(tester);
    expect(find.byType(OnboardingScreen), findsOneWidget);

    // Empty name is rejected; nothing stored.
    await tester.ensureVisible(find.text('ابدأ'));
    await tester.tap(find.text('ابدأ'));
    await tester.pump();
    expect(repo.stored, isNull);
    expect(find.byType(OnboardingScreen), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), '  حامد  ');
    await tester.enterText(find.byType(TextFormField).at(1), '1890'); // implausible
    await tester.ensureVisible(find.text('ابدأ'));
    await tester.tap(find.text('ابدأ'));
    await tester.pump();
    expect(repo.stored, isNull);

    await tester.enterText(find.byType(TextFormField).at(1), '1990');
    await tester.ensureVisible(find.text('ابدأ'));
    await tester.tap(find.text('ابدأ'));
    await tester.pump();
    await tester.pump();
    expect(app.profile?.name, 'حامد');
    expect(app.profile?.birthYear, 1990);
    expect(app.profile?.shareInSos, isFalse, reason: 'sharing is opt-in');
    expect(find.byType(OnboardingScreen), findsNothing);
    expect(find.byType(HomeShell), findsOneWidget);

    // Then, once: the permissions list. Continue opens the app and is
    // remembered.
    expect(find.byType(PermissionsIntroScreen), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('perm-continue')));
    await tester.pump();
    await tester.pump();
    expect(app.settings.permissionsIntroSeen, isTrue);
    expect(find.byType(PermissionsIntroScreen), findsNothing);
  });

  testWidgets('profile tab shows saved info; deleting asks for confirmation', (tester) async {
    final (app, repo) = await _pump(tester);
    app.settings = app.settings.copyWith(permissionsIntroSeen: true);
    await app.saveProfile(const DriverProfile(name: 'حامد', bloodType: 'O+'));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.person_rounded).last);
    await tester.pump();
    expect(find.text('حامد'), findsWidgets);
    expect(find.text('O+'), findsOneWidget);

    await tester.scrollUntilVisible(find.byIcon(Icons.delete_outline_rounded), 200,
        scrollable: find.byType(Scrollable).last);
    await tester.tap(find.byIcon(Icons.delete_outline_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();
    expect(repo.stored, isNotNull);

    await tester.tap(find.byIcon(Icons.delete_outline_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حذف').last);
    await tester.pumpAndSettle();
    expect(repo.stored, isNull);
    expect(app.profile, isNull);
  });
}
