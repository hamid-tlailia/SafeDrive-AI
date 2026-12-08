import 'package:material_ui/material_ui.dart';

import '../../features/emergency/domain/emergency_workflow.dart';
import '../../features/trips/data/trip_repository.dart';
import '../platform/native_bridge.dart';
import '../services/app_controller.dart';
import '../services/session_controller.dart';

/// Simple dependency-injection scope (no extra state-management package).
class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.app,
    required this.session,
    required this.emergency,
    required this.trips,
    required this.native,
    required super.child,
  });

  final AppController app;
  final SessionController session;
  final EmergencyWorkflow emergency;
  final TripRepository trips;
  final NativeBridge native;

  static AppScope of(BuildContext context) {
    final s = context.getInheritedWidgetOfExactType<AppScope>();
    assert(s != null, 'AppScope missing');
    return s!;
  }

  @override
  bool updateShouldNotify(AppScope old) => false;
}

extension AppScopeX on BuildContext {
  AppScope get scope => AppScope.of(this);
}
