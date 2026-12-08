import 'dart:math' as math;

enum ActivityType { inVehicle, onBicycle, onFoot, still, unknown }

enum DrivingState { idle, candidate, driving, stopping }

enum DrivingEvent { none, started, ended }

class DrivingDetectorConfig {
  const DrivingDetectorConfig({
    this.startThreshold = 0.6,
    this.startPersistenceSec = 20,
    this.speedOnlyPersistenceSec = 45,
    this.stopSpeedKmh = 6,
    this.endTimeoutSec = 180,
    this.activityFreshSec = 120,
    this.speedFreshSec = 15,
    this.maxSpeedAccuracyMps = 5,
    this.footBlockSec = 30,
  });

  final double startThreshold;
  final int startPersistenceSec;

  /// When activity recognition is unavailable, speed alone must persist
  /// longer before a trip is assumed.
  final int speedOnlyPersistenceSec;
  final double stopSpeedKmh;

  /// Stationary time (e.g. traffic lights, parking) before a trip ends.
  final int endTimeoutSec;
  final int activityFreshSec;
  final int speedFreshSec;

  /// GPS speed readings with worse speed accuracy are ignored.
  final double maxSpeedAccuracyMps;
  final int footBlockSec;
}

class DrivingStatus {
  const DrivingStatus({
    required this.state,
    required this.confidence,
    required this.manual,
    this.event = DrivingEvent.none,
    this.speedKmh,
    this.activity = ActivityType.unknown,
  });

  final DrivingState state;
  final double confidence;
  final bool manual;
  final DrivingEvent event;
  final double? speedKmh;
  final ActivityType activity;

  bool get isDriving => state == DrivingState.driving || state == DrivingState.stopping;
}

/// Fuses activity recognition, GPS speed and vibration into a driving
/// decision with hysteresis. No single reading can start or end a trip.
class DrivingDetector {
  DrivingDetector({this.config = const DrivingDetectorConfig()});

  DrivingDetectorConfig config;

  ActivityType _activity = ActivityType.unknown;
  int _activityConf = 0;
  DateTime? _activityAt;
  DateTime? _lastFootAt;
  double? _speedKmh;
  DateTime? _speedAt;
  double _vibration = 0;
  DateTime? _vibrationAt;

  DrivingState _state = DrivingState.idle;
  bool _manual = false;
  DateTime? _candidateSince;
  DateTime? _stoppingSince;
  double _confidence = 0;

  /// After a manual stop, auto-start is suppressed until the vehicle has
  /// been stationary for [suppressClearSec] (the driver chose to stop
  /// monitoring this trip).
  bool _suppressed = false;
  DateTime? _stillSince;
  static const suppressClearSec = 60;
  bool get suppressed => _suppressed;

  DrivingState get state => _state;
  bool get manual => _manual;

  void onActivity(ActivityType type, int confidence, DateTime t) {
    _activity = type;
    _activityConf = confidence.clamp(0, 100);
    _activityAt = t;
    if (type == ActivityType.onFoot && confidence >= 70) _lastFootAt = t;
  }

  /// [accuracyMps] is the reported speed accuracy if the platform provides
  /// it (Android 8+), otherwise null.
  void onSpeed(double speedMps, double? accuracyMps, DateTime t) {
    if (speedMps < 0) return; // invalid reading
    if (accuracyMps != null && accuracyMps > config.maxSpeedAccuracyMps) return;
    _speedKmh = speedMps * 3.6;
    _speedAt = t;
  }

  /// Standard deviation of acceleration magnitude (m/s²) over a short window.
  void onVibration(double stdDev, DateTime t) {
    _vibration = stdDev;
    _vibrationAt = t;
  }

  DrivingStatus startManual(DateTime t) {
    _manual = true;
    _suppressed = false;
    final wasDriving = _state == DrivingState.driving || _state == DrivingState.stopping;
    _state = DrivingState.driving;
    return _status(wasDriving ? DrivingEvent.none : DrivingEvent.started);
  }

  DrivingStatus stopManual(DateTime t) {
    final was = _state == DrivingState.driving || _state == DrivingState.stopping;
    _manual = false;
    _state = DrivingState.idle;
    _candidateSince = _stoppingSince = null;
    if (was) {
      _suppressed = true;
      _stillSince = null;
    }
    return _status(was ? DrivingEvent.ended : DrivingEvent.none);
  }

  double _fusedConfidence(DateTime t) {
    final actFresh = _activityAt != null && t.difference(_activityAt!).inSeconds <= config.activityFreshSec;
    final speedFresh = _speedAt != null && t.difference(_speedAt!).inSeconds <= config.speedFreshSec;
    final vibFresh = _vibrationAt != null && t.difference(_vibrationAt!).inSeconds <= 10;

    final act = actFresh && _activity == ActivityType.inVehicle ? _activityConf / 100.0 : 0.0;
    var spd = 0.0;
    if (speedFresh) {
      final v = _speedKmh!;
      spd = v >= 25 ? 1.0 : v >= 15 ? 0.6 : v >= 8 ? 0.3 : 0.0;
    }
    // Vibration is a weak corroborating signal only.
    final vib = vibFresh ? math.min(_vibration / 1.5, 1.0) * 0.1 : 0.0;

    var c = 0.55 * act + 0.45 * spd + vib;

    // Recent confident walking/cycling blocks a start unless clearly fast.
    final recentFoot = _lastFootAt != null && t.difference(_lastFootAt!).inSeconds <= config.footBlockSec;
    final bike = actFresh && _activity == ActivityType.onBicycle && _activityConf >= 70;
    if ((recentFoot || bike) && !(speedFresh && _speedKmh! >= 35)) c = 0;

    // Activity recognition unavailable: allow speed-only confidence, which
    // then needs a longer persistence period (see tick()).
    if (!actFresh && spd >= 1.0) c = math.max(c, 0.65);
    return c.clamp(0.0, 1.0);
  }

  bool _speedOnly(DateTime t) =>
      _activityAt == null || t.difference(_activityAt!).inSeconds > config.activityFreshSec;

  bool _isStationary(DateTime t) {
    final speedFresh = _speedAt != null && t.difference(_speedAt!).inSeconds <= config.speedFreshSec;
    final actFresh = _activityAt != null && t.difference(_activityAt!).inSeconds <= config.activityFreshSec;
    final slow = speedFresh ? _speedKmh! < config.stopSpeedKmh : true;
    final notVehicle = !actFresh || _activity != ActivityType.inVehicle || _activityConf < 50;
    // Walking away from the car is a strong end signal.
    final walking = actFresh && _activity == ActivityType.onFoot && _activityConf >= 70;
    return walking || (slow && notVehicle) || (speedFresh && _speedKmh! < 1 && slow);
  }

  /// Re-evaluates the state. Call on every input and on a periodic timer.
  DrivingStatus tick(DateTime t) {
    _confidence = _fusedConfidence(t);
    var event = DrivingEvent.none;

    switch (_state) {
      case DrivingState.idle:
      case DrivingState.candidate:
        if (_suppressed) {
          if (_isStationary(t)) {
            _stillSince ??= t;
            if (t.difference(_stillSince!).inSeconds >= suppressClearSec) _suppressed = false;
          } else {
            _stillSince = null;
          }
          _state = DrivingState.idle;
          _candidateSince = null;
        } else if (_confidence >= config.startThreshold) {
          _candidateSince ??= t;
          _state = DrivingState.candidate;
          final need = _speedOnly(t) ? config.speedOnlyPersistenceSec : config.startPersistenceSec;
          if (t.difference(_candidateSince!).inSeconds >= need) {
            _state = DrivingState.driving;
            _candidateSince = null;
            event = DrivingEvent.started;
          }
        } else {
          _candidateSince = null;
          _state = DrivingState.idle;
        }
      case DrivingState.driving:
        if (!_manual && _isStationary(t)) {
          _stoppingSince = t;
          _state = DrivingState.stopping;
        }
      case DrivingState.stopping:
        if (_manual) {
          _state = DrivingState.driving;
          _stoppingSince = null;
        } else if (!_isStationary(t) && _confidence >= 0.3) {
          _state = DrivingState.driving;
          _stoppingSince = null;
        } else if (t.difference(_stoppingSince!).inSeconds >= config.endTimeoutSec) {
          _state = DrivingState.idle;
          _stoppingSince = null;
          event = DrivingEvent.ended;
        }
    }
    return _status(event);
  }

  DrivingStatus _status(DrivingEvent e) => DrivingStatus(
        state: _state,
        confidence: _confidence,
        manual: _manual,
        event: e,
        speedKmh: _speedKmh,
        activity: _activity,
      );
}
