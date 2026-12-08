import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:geolocator/geolocator.dart';

import '../../features/emergency/domain/emergency_models.dart';

class SpeedReading {
  const SpeedReading({
    required this.time,
    required this.lat,
    required this.lon,
    required this.speedMps,
    this.speedAccuracyMps,
    this.accuracyM,
  });
  final DateTime time;
  final double lat;
  final double lon;
  final double speedMps;
  final double? speedAccuracyMps;
  final double? accuracyM;
}

/// GPS access. Never fabricates a position: returns null / emits nothing
/// when the service or permission is unavailable.
class LocationService {
  StreamSubscription<Position>? _sub;
  final _ctrl = StreamController<SpeedReading>.broadcast();
  SpeedReading? _last;

  Stream<SpeedReading> get readings => _ctrl.stream;
  SpeedReading? get last => _last;

  /// Last reading is "fresh" if < 15 s old.
  bool get hasFix => _last != null && DateTime.now().difference(_last!.time).inSeconds < 15;

  Future<bool> serviceEnabled() => Geolocator.isLocationServiceEnabled();

  Future<bool> start() async {
    if (_sub != null) return true;
    if (!await Geolocator.isLocationServiceEnabled()) return false;
    final perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) return false;
    final LocationSettings settings = Platform.isAndroid
        ? AndroidSettings(accuracy: LocationAccuracy.best, distanceFilter: 0, intervalDuration: const Duration(seconds: 1))
        : AppleSettings(
            accuracy: LocationAccuracy.bestForNavigation,
            activityType: ActivityType.automotiveNavigation,
            distanceFilter: 0,
            pauseLocationUpdatesAutomatically: false,
            allowBackgroundLocationUpdates: true,
            showBackgroundLocationIndicator: true,
          );
    _sub = Geolocator.getPositionStream(locationSettings: settings).listen((p) {
      if (p.isMocked) return; // ignore mock locations for safety decisions
      final r = SpeedReading(
        time: DateTime.now(),
        lat: p.latitude,
        lon: p.longitude,
        speedMps: p.speed,
        speedAccuracyMps: p.speedAccuracy > 0 ? p.speedAccuracy : null,
        accuracyM: p.accuracy > 0 ? p.accuracy : null,
      );
      _last = r;
      _ctrl.add(r);
    }, onError: (Object _) {
      // Location turned off or permission revoked while running.
      _sub?.cancel();
      _sub = null;
    });
    return true;
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
  }

  /// Best-effort current fix for emergencies: fresh stream reading, then a
  /// one-shot request, then the OS last-known position (flagged as such).
  Future<LocationFix?> currentFix(Duration timeout) async {
    if (hasFix) {
      return LocationFix(lat: _last!.lat, lon: _last!.lon, time: _last!.time, accuracyM: _last!.accuracyM);
    }
    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(accuracy: LocationAccuracy.high, timeLimit: timeout),
      );
      return LocationFix(lat: p.latitude, lon: p.longitude, time: p.timestamp, accuracyM: p.accuracy);
    } catch (_) {
      try {
        final p = await Geolocator.getLastKnownPosition();
        if (p != null) {
          return LocationFix(lat: p.latitude, lon: p.longitude, time: p.timestamp, accuracyM: p.accuracy, lastKnown: true);
        }
      } catch (_) {}
    }
    if (_last != null) {
      return LocationFix(lat: _last!.lat, lon: _last!.lon, time: _last!.time, accuracyM: _last!.accuracyM, lastKnown: true);
    }
    return null;
  }

  @visibleForTesting
  void debugInject(SpeedReading r) {
    _last = r;
    _ctrl.add(r);
  }

  void dispose() {
    _sub?.cancel();
    _ctrl.close();
  }
}
