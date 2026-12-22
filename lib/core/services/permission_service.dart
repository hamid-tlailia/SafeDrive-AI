import 'dart:io' show Platform;

import 'package:permission_handler/permission_handler.dart';

enum AppPermission { camera, location, activity, notifications, sms, phone, overlay }

/// Central place for runtime permissions. Never assumes a permission is
/// granted; callers must handle denial gracefully.
class PermissionService {
  Permission _map(AppPermission p) => switch (p) {
        AppPermission.camera => Permission.camera,
        AppPermission.location => Permission.locationWhenInUse,
        AppPermission.activity => Platform.isIOS ? Permission.sensors : Permission.activityRecognition,
        AppPermission.notifications => Permission.notification,
        AppPermission.sms => Permission.sms,
        AppPermission.phone => Permission.phone,
        // "Display over other apps": the driving question as a small window
        // over any app (Android only). Requesting it opens the system page.
        AppPermission.overlay => Permission.systemAlertWindow,
      };

  /// SMS/phone/overlay permissions only exist on Android.
  List<AppPermission> get relevant => Platform.isAndroid
      ? AppPermission.values
      : const [AppPermission.camera, AppPermission.location, AppPermission.activity, AppPermission.notifications];

  Future<PermissionStatus> status(AppPermission p) => _map(p).status;

  Future<PermissionStatus> request(AppPermission p) => _map(p).request();

  Future<Map<AppPermission, PermissionStatus>> statuses() async =>
      {for (final p in relevant) p: await status(p)};

  /// Permissions needed for a monitored driving session.
  Future<void> requestSessionPermissions() async {
    for (final p in [AppPermission.camera, AppPermission.location, AppPermission.activity, AppPermission.notifications]) {
      if (!(await status(p)).isGranted) await request(p);
    }
  }

  /// Permissions needed for automatic emergency SMS / calls (Android).
  Future<void> requestEmergencyPermissions() async {
    if (!Platform.isAndroid) return;
    for (final p in [AppPermission.sms, AppPermission.phone, AppPermission.location]) {
      if (!(await status(p)).isGranted) await request(p);
    }
  }

  Future<bool> openSystemSettings() => openAppSettings();
}
