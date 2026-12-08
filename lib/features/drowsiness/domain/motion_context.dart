/// Whether the vehicle is moving, for deciding if an eye closure is an
/// immediate danger. Unknown is treated like moving (fail-safe).
enum MotionContext { unknown, stationary, moving }

/// Derives [MotionContext] from GPS speed readings.
///
/// - moving: a reliable reading >= [movingMps] within [holdMoving]
/// - stationary: reliable readings have stayed <= [stationaryMps] for at
///   least [stationaryAfter] and the latest one is fresh
/// - unknown: no fresh reliable reading (GPS lost, indoors, inaccurate)
class MotionContextEstimator {
  MotionContextEstimator({
    this.movingMps = 2.8, // ~10 km/h
    this.stationaryMps = 1.5, // ~5 km/h
    this.maxAccuracyMps = 2.0,
    this.stationaryAfter = const Duration(seconds: 8),
    this.holdMoving = const Duration(seconds: 8),
    this.staleAfter = const Duration(seconds: 10),
  });

  final double movingMps;
  final double stationaryMps;
  final double maxAccuracyMps;
  final Duration stationaryAfter;
  final Duration holdMoving;
  final Duration staleAfter;

  DateTime? _lastReliable;
  DateTime? _lastMoving;
  DateTime? _slowSince;

  void reset() => _lastReliable = _lastMoving = _slowSince = null;

  void onSpeed(double mps, double? accuracyMps, DateTime t) {
    if (mps.isNaN || mps < 0) return;
    // Unreliable readings can never prove the car is stopped.
    if (accuracyMps != null && accuracyMps > maxAccuracyMps) return;
    _lastReliable = t;
    if (mps >= movingMps) {
      _lastMoving = t;
      _slowSince = null;
    } else if (mps <= stationaryMps) {
      _slowSince ??= t;
    } else {
      _slowSince = null; // creeping: neither clearly moving nor stopped
    }
  }

  MotionContext at(DateTime now) {
    if (_lastMoving != null && now.difference(_lastMoving!) <= holdMoving) return MotionContext.moving;
    if (_lastReliable == null || now.difference(_lastReliable!) > staleAfter) return MotionContext.unknown;
    if (_slowSince != null && now.difference(_slowSince!) >= stationaryAfter) return MotionContext.stationary;
    // Fresh readings but not yet proven stopped: be conservative.
    return MotionContext.moving;
  }
}
