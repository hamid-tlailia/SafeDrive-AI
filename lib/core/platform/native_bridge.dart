import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../features/driving_detection/domain/driving_detector.dart';
import '../../features/emergency/domain/emergency_models.dart';

class DeviceStatus {
  const DeviceStatus({this.batteryPercent, this.charging, this.thermal, this.powerSave});
  final int? batteryPercent;
  final bool? charging;

  /// Android PowerManager thermal status 0 (none) … 6 (shutdown); iOS 0..3.
  final int? thermal;
  final bool? powerSave;

  bool get isHot => (thermal ?? 0) >= 3;
  bool get isLowBattery => (batteryPercent ?? 100) <= 15 && charging != true;
}

class ActivityReading {
  const ActivityReading(this.type, this.confidence, this.time);
  final ActivityType type;
  final int confidence;
  final DateTime time;
}

class NativeCapabilities {
  const NativeCapabilities({this.hasTelephony = false, this.canSendSms = false, this.canCall = false});
  final bool hasTelephony;
  final bool canSendSms;
  final bool canCall;
}

/// Thin typed wrapper around the app's own platform channels
/// (android/app/src/main/kotlin/.../NativeBridge.kt, ios/Runner/NativeBridge.swift).
/// Every method fails safe: on error it reports "unavailable"/false rather
/// than pretending success.
class NativeBridge {
  NativeBridge({MethodChannel? channel, EventChannel? activity, EventChannel? faces})
      : _ch = channel ?? const MethodChannel('qa.safedrive/native'),
        _activity = activity ?? const EventChannel('qa.safedrive/activity'),
        _faces = faces ?? const EventChannel('qa.safedrive/bgface');

  final MethodChannel _ch;
  final EventChannel _activity;
  final EventChannel _faces;

  Future<T?> _call<T>(String m, [Map<String, Object?>? args]) async {
    try {
      return await _ch.invokeMethod<T>(m, args);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<NativeCapabilities> capabilities() async {
    final m = await _call<Map>('capabilities');
    if (m == null) return const NativeCapabilities();
    return NativeCapabilities(
      hasTelephony: m['hasTelephony'] == true,
      canSendSms: m['canSendSms'] == true,
      canCall: m['canCall'] == true,
    );
  }

  /// Native results are "success", "needsUser", "unavailable[:reason]" or
  /// "failed[:reason]". Null means the native call itself failed.
  @visibleForTesting
  static ActionStatus statusOf(String? s) {
    if (s == null) return ActionStatus.failed;
    final head = s.split(':').first;
    return switch (head) {
      'success' => ActionStatus.success,
      'needsUser' => ActionStatus.needsUser,
      'unavailable' => ActionStatus.unavailable,
      _ => ActionStatus.failed,
    };
  }

  static ActionStatus _status(String? s) => statusOf(s);

  /// Raw native result of the last SMS attempt (diagnostics; it never
  /// contains the phone number or the message).
  String? lastSmsResult;

  /// Resolves only when Android's SMS "sent" broadcast reports a result.
  Future<ActionStatus> sendSms(String phone, String message) async {
    final raw = await _call<String>('sendSms', {'phone': phone, 'message': message});
    lastSmsResult = raw ?? 'failed:native_call_error';
    return statusOf(raw);
  }

  /// Opens the default SMS app pre-filled (no app chooser). The user still
  /// has to press Send, so success here is [ActionStatus.needsUser].
  Future<ActionStatus> composeSms(List<String> phones, String message) async =>
      _status(await _call<String>('composeSms', {'phones': phones, 'message': message}));

  Future<ActionStatus> placeCall(String phone) async => _status(await _call<String>('placeCall', {'phone': phone}));

  /// Starts the native alert. Returns what the OS actually did, or null if
  /// the platform gave no report (call failed or not supported).
  Future<AlarmReport?> startAlarm({required bool critical, required double volume, int stage = 0, bool vibrate = true, bool sound = true}) async {
    final m = await _call<Map>('startAlarm', {
      'critical': critical,
      'volume': volume,
      'stage': stage,
      'vibrate': vibrate,
      'sound': sound,
    });
    return m == null ? null : AlarmReport.fromMap(m.cast<Object?, Object?>());
  }

  Future<void> stopAlarm() => _call<void>('stopAlarm');

  /// Background attention camera (native, no preview), used while the app
  /// is not on screen. Returns "ok" or "error:reason" (null: unavailable).
  Future<String?> startBackgroundCamera({required bool front}) =>
      _call<String>('startBackgroundCamera', {'front': front});

  Future<void> stopBackgroundCamera() => _call<void>('stopBackgroundCamera');

  /// Raw face values from the background camera (one map per frame).
  Stream<Map<Object?, Object?>> backgroundFaces() => _faces
      .receiveBroadcastStream()
      .where((e) => e is Map)
      .map((e) => (e as Map).cast<Object?, Object?>());

  /// Drowsiness alert level for the small window shown over other apps
  /// while SafeDrive is in the background: 0 none, 1 early, 2 critical.
  Future<void> setAlertOverlay(int level) => _call<void>('setAlertOverlay', {'level': level});

  /// [onAck] runs when the driver presses the background window's button.
  void setAlertAckHandler(void Function() onAck) {
    try {
      _ch.setMethodCallHandler((call) async {
        if (call.method == 'alertAcknowledged') onAck();
        return null;
      });
    } catch (_) {
      // No platform binding (pure unit tests): nothing to listen to.
    }
  }

  /// Foreground service keeps sensors/GPS/camera alive with a visible
  /// notification while a session is active. Must be called while the app
  /// is in the foreground (Android 14+ restriction for camera FGS).
  Future<bool> startForegroundService({required bool camera}) async =>
      (await _call<bool>('startForegroundService', {'camera': camera})) ?? false;

  Future<void> stopForegroundService() => _call<void>('stopForegroundService');

  Future<void> setKeepScreenOn(bool on) => _call<void>('setKeepScreenOn', {'on': on});

  Future<DeviceStatus> deviceStatus() async {
    final m = await _call<Map>('deviceStatus');
    if (m == null) return const DeviceStatus();
    return DeviceStatus(
      batteryPercent: m['battery'] as int?,
      charging: m['charging'] as bool?,
      thermal: m['thermal'] as int?,
      powerSave: m['powerSave'] as bool?,
    );
  }

  /// Enables OS activity recognition. When the app is not running, Android
  /// shows a "driving detected" notification instead (camera cannot be
  /// started from the background).
  Future<bool> setActivityRecognition(bool enabled) async =>
      (await _call<bool>('setActivityRecognition', {'enabled': enabled})) ?? false;

  /// Driver's choice: when driving is detected while the app is not on
  /// screen, show a notification asking whether to turn on tracking.
  Future<void> setAskOnDriving(bool ask) => _call<void>('setAskOnDriving', {'ask': ask});

  Future<void> setSessionActive(bool active) => _call<void>('setSessionActive', {'active': active});

  /// Returns 'start_monitoring' if the app was opened from the driving
  /// notification, then clears it.
  Future<String?> consumeLaunchAction() => _call<String>('consumeLaunchAction');

  Future<void> shareText(String text) => _call<void>('shareText', {'text': text});

  /// Opens the system contact picker for a single phone number. The values
  /// come from the user's address book and are untrusted: callers must
  /// normalise and validate them. Returns null if cancelled/unavailable.
  Future<PickedContact?> pickContact() async {
    final m = await _call<Map>('pickContact');
    if (m == null || m['status'] != 'ok') return null;
    final name = (m['name'] as String? ?? '').trim();
    final phone = (m['phone'] as String? ?? '').trim();
    if (phone.isEmpty) return null;
    return PickedContact(name: name, phone: phone);
  }

  Stream<ActivityReading> activityStream() => _activity.receiveBroadcastStream().map((e) {
        final m = (e as Map).cast<String, Object?>();
        final type = switch (m['type']) {
          'vehicle' => ActivityType.inVehicle,
          'bicycle' => ActivityType.onBicycle,
          'foot' => ActivityType.onFoot,
          'still' => ActivityType.still,
          _ => ActivityType.unknown,
        };
        return ActivityReading(type, (m['confidence'] as num?)?.toInt() ?? 0,
            DateTime.fromMillisecondsSinceEpoch((m['time'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch));
      });
}

/// Native confirmation of an alert: what was really played/vibrated.
class AlarmReport {
  const AlarmReport({
    this.soundRequested = false,
    this.soundPlaying = false,
    this.vibrationRequested = false,
    this.vibrating = false,
    this.alarmVolume,
    this.alarmVolumeMax,
    this.ringerMode,
    this.error,
  });

  factory AlarmReport.fromMap(Map<Object?, Object?> m) => AlarmReport(
        soundRequested: m['soundRequested'] == true,
        soundPlaying: m['soundPlaying'] == true,
        vibrationRequested: m['vibrationRequested'] == true,
        vibrating: m['vibrating'] == true,
        alarmVolume: (m['alarmVolume'] as num?)?.toInt(),
        alarmVolumeMax: (m['alarmVolumeMax'] as num?)?.toInt(),
        ringerMode: (m['ringerMode'] as num?)?.toInt(),
        error: [m['soundError'], m['vibrationError']].whereType<String>().join(',').ifEmptyNull,
      );

  final bool soundRequested;
  final bool soundPlaying;
  final bool vibrationRequested;
  final bool vibrating;
  final int? alarmVolume;
  final int? alarmVolumeMax;
  final int? ringerMode;
  final String? error;

  /// Sound playing on a stream whose volume is 0 is not audible.
  bool get audible => soundPlaying && (alarmVolume ?? 1) > 0;

  @override
  String toString() => 'sound=${soundRequested ? (soundPlaying ? 'playing' : 'NOT playing') : 'off'} '
      'alarmVol=${alarmVolume ?? '?'}/${alarmVolumeMax ?? '?'} '
      'vibration=${vibrationRequested ? (vibrating ? 'on' : 'NOT started') : 'off'}'
      '${error == null ? '' : ' error=$error'}';
}

extension on String {
  String? get ifEmptyNull => isEmpty ? null : this;
}

class PickedContact {
  const PickedContact({required this.name, required this.phone});
  final String name;
  final String phone;
}
