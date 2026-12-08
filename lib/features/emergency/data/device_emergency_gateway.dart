import 'dart:io' show Platform;

import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/diagnostics/diag_log.dart';
import '../../../core/platform/native_bridge.dart';
import '../../../core/services/location_service.dart';
import '../domain/emergency_models.dart';
import '../domain/emergency_workflow.dart';

/// Real device implementation of [EmergencyGateway].
///
/// Android (sideloaded build): sends SMS via SmsManager and reports the
/// radio's "sent" result; places calls with ACTION_CALL to personal
/// contacts. Emergency numbers (e.g. 999) are always routed to the dialer by
/// Android itself, so they need the user's tap.
///
/// iOS: the OS forbids automatic SMS/calls; we open the composer/dialer and
/// report [ActionStatus.needsUser].
class DeviceEmergencyGateway implements EmergencyGateway {
  DeviceEmergencyGateway(this._native, this._location);
  final NativeBridge _native;
  final LocationService _location;

  @override
  Future<bool> canSendSmsAutomatically() async {
    if (!Platform.isAndroid) return false;
    if (!await Permission.sms.isGranted) return false;
    return (await _native.capabilities()).canSendSms;
  }

  @override
  Future<bool> canCallAutomatically() async {
    if (!Platform.isAndroid) return false;
    if (!await Permission.phone.isGranted) return false;
    return (await _native.capabilities()).canCall;
  }

  @override
  Future<ActionStatus> sendSms(String phone, String message) async {
    final st = await _native.sendSms(phone, message);
    // Result and reason only: never the number or the text.
    diagLog.add('sms: ${st.name} (${_native.lastSmsResult})');
    return st;
  }

  @override
  Future<ActionStatus> composeSms(List<String> phones, String message) async {
    final sep = Platform.isIOS ? ',' : ';';
    final uri = Uri(
      scheme: 'sms',
      path: phones.join(sep),
      queryParameters: {'body': message},
    );
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication) ? ActionStatus.needsUser : ActionStatus.failed;
    } catch (_) {
      return ActionStatus.failed;
    }
  }

  @override
  Future<ActionStatus> placeCall(String phone) => _native.placeCall(phone);

  @override
  Future<ActionStatus> openDialer(String phone) async {
    try {
      return await launchUrl(Uri(scheme: 'tel', path: phone)) ? ActionStatus.needsUser : ActionStatus.failed;
    } catch (_) {
      return ActionStatus.failed;
    }
  }

  @override
  Future<LocationFix?> currentLocation(Duration timeout) => _location.currentFix(timeout);
}
