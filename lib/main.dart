import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/platform/native_bridge.dart';
import 'core/routing/app_scope.dart';
import 'core/services/app_controller.dart';
import 'core/services/location_service.dart';
import 'core/services/motion_service.dart';
import 'core/services/session_controller.dart';
import 'features/driver_monitoring/data/camera_face_analyzer.dart';
import 'features/emergency/data/contacts_repository.dart';
import 'features/emergency/data/device_emergency_gateway.dart';
import 'features/emergency/domain/emergency_models.dart';
import 'features/emergency/domain/emergency_workflow.dart';
import 'features/settings/data/settings_repository.dart';
import 'features/trips/data/trip_repository.dart';
import 'features/trips/domain/trip_models.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  // Bundled font licence (SIL OFL) shown on the licences page.
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(['IBM Plex Sans Arabic'], text);
  });

  // Never print sensitive data; in release, errors are swallowed after
  // being reported to the framework (no remote crash reporting).
  FlutterError.onError = (d) {
    if (kDebugMode) FlutterError.presentError(d);
  };

  final native = NativeBridge();
  final location = LocationService();
  final trips = TripRepository();
  final contacts = ContactsRepository();
  final app = AppController(settingsRepo: SettingsRepository(), contactsRepo: contacts);

  late final SessionController session;
  final emergency = EmergencyWorkflow(
    gateway: DeviceEmergencyGateway(native, location),
    contactsLoader: contacts.load,
    onFinished: (s) {
      session.onEmergencyFinished(s);
      unawaited(trips.addEmergency(EmergencyRecord(
        time: s.startedAt,
        trigger: s.trigger.name,
        outcome: s.cancelledByUser ? 'cancelled' : 'completed',
        summary: s.results
            .map((r) => '${maskPhone(r.contact.phone)} sms=${r.sms.name} call=${r.call.name}')
            .join('\n')
            .ifEmpty(s.cancelledByUser ? '-' : 'no contacts'),
      )));
    },
  );
  session = SessionController(
    native: native,
    location: location,
    motion: MotionService(),
    camera: CameraFaceAnalyzer(),
    trips: trips,
    emergency: emergency,
  );
  app
    ..session = session
    ..emergency = emergency;

  await app.load();

  runApp(AppScope(
    app: app,
    session: session,
    emergency: emergency,
    trips: trips,
    native: native,
    child: const _Lifecycle(child: SafeDriveApp()),
  ));

  // Heavier initialisation after first frame.
  unawaited(session.init(app.settings).then((_) => session.onAppResumed()));
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

class _Lifecycle extends StatefulWidget {
  const _Lifecycle({required this.child});
  final Widget child;
  @override
  State<_Lifecycle> createState() => _LifecycleState();
}

class _LifecycleState extends State<_Lifecycle> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final s = context.scope.session;
    if (state == AppLifecycleState.resumed) {
      s.onAppResumed();
    } else if (state == AppLifecycleState.paused) {
      s.onAppPaused();
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
