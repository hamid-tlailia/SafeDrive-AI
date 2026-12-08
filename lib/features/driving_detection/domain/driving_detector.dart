enum ActivityType { inVehicle, onBicycle, onFoot, still, unknown }

/// idle: no driving evidence. candidate: possible vehicle activity, still
/// verifying. driving: session confirmed. stopping: temporary stop (light,
/// jam, GPS-confirmed standstill) inside a session. ended: the session has
/// just ended (shown briefly, then idle).
enum DrivingState { idle, candidate, driving, stopping, ended }

enum DrivingEvent { none, started, ended }

/// What the current start evidence consists of (for UI and diagnostics).
enum DrivingEvidence {
  none,

  /// Activity recognition says "in vehicle" but no reliable speed yet:
  /// never enough to start a session.
  vehicleActivityOnly,

  /// "In vehicle" activity plus reliable GPS speed >= [DrivingDetectorConfig.vehicleSpeedKmh].
  activityAndSpeed,

  /// Activity recognition unavailable/silent, reliable GPS speed >=
  /// [DrivingDetectorConfig.speedOnlyKmh] (needs a longer persistence).
  speedOnly,

  /// Recent walking/running or cycling blocks a start below
  /// [DrivingDetectorConfig.footOverrideKmh].
  blockedByFootOrBike,
}

class DrivingDetectorConfig {
  const DrivingDetectorConfig({
    this.minActivityConf = 60,
    this.vehicleSpeedKmh = 15,
    this.speedOnlyKmh = 25,
    this.footOverrideKmh = 35,
    this.startPersistenceSec = 30,
    this.speedOnlyPersistenceSec = 60,
    this.evidenceGapSec = 10,
    this.activityFreshSec = 60,
    this.speedFreshSec = 5,
    this.maxSpeedAccuracyMps = 3,
    this.footBlockSec = 30,
    this.stopSpeedKmh = 6,
    this.resumeSpeedKmh = 10,
    this.endTimeoutSec = 300,
    this.jamEndTimeoutSec = 900,
    this.walkEndSec = 45,
    this.gpsLostEndSec = 600,
    this.endedHoldSec = 60,
  });

  /// Activity-recognition confidence needed to count "in vehicle".
  final int minActivityConf;

  /// Speed that, together with "in vehicle", is driving evidence. Faster
  /// than walking/running for most people.
  final double vehicleSpeedKmh;

  /// Speed needed when activity recognition gives no vehicle signal.
  final double speedOnlyKmh;

  /// Recent walking/cycling only gives way above this speed.
  final double footOverrideKmh;

  /// Continuous evidence time required before a session is confirmed.
  final int startPersistenceSec;
  final int speedOnlyPersistenceSec;

  /// Evidence gap tolerated during verification (GPS hiccup); a longer gap
  /// restarts verification.
  final int evidenceGapSec;
  final int activityFreshSec;
  final int speedFreshSec;

  /// GPS speed readings with worse speed accuracy are ignored. Readings
  /// without a reported accuracy are accepted (older devices).
  final double maxSpeedAccuracyMps;
  final int footBlockSec;

  /// Below this reliable speed the vehicle counts as stopped.
  final double stopSpeedKmh;

  /// A stop ends (back to driving) above this speed (hysteresis).
  final double resumeSpeedKmh;

  /// Stopped (no vehicle activity) this long: parked, session ends.
  final int endTimeoutSec;

  /// Stopped but activity recognition still reports "in vehicle" (traffic
  /// jam, engine running): longer tolerance.
  final int jamEndTimeoutSec;

  /// Confirmed walking this long: the driver left the car, session ends.
  final int walkEndSec;

  /// No reliable speed and no vehicle activity this long (GPS lost, e.g.
  /// underground car park): session ends. In a tunnel the vehicle activity
  /// usually continues, which keeps the session.
  final int gpsLostEndSec;
  final int endedHoldSec;
}

class DrivingStatus {
  const DrivingStatus({
    required this.state,
    required this.confidence,
    required this.manual,
    this.event = DrivingEvent.none,
    this.speedKmh,
    this.activity = ActivityType.unknown,
    this.progress = 0,
    this.evidence = DrivingEvidence.none,
    this.activityConfidence = 0,
    this.activityAgeSec,
    this.speedAccuracyMps,
    this.speedAgeSec,
  });

  final DrivingState state;

  /// Strength of the current driving evidence (0–1). This is NOT the
  /// verification progress and NOT a probability of being the driver.
  final double confidence;
  final bool manual;
  final DrivingEvent event;
  final double? speedKmh;
  final ActivityType activity;

  /// Verification progress towards a confirmed session (0–1). Below 1 while
  /// the state is still a candidate.
  final double progress;
  final DrivingEvidence evidence;
  final int activityConfidence;
  final int? activityAgeSec;
  final double? speedAccuracyMps;
  final int? speedAgeSec;

  bool get isDriving => state == DrivingState.driving || state == DrivingState.stopping;
}

/// Decides whether a driving session is confirmed. Rules:
/// - A session starts automatically only on reliable GPS speed (accuracy
///   gated) that persists: with "in vehicle" activity >= 15 km/h for 30 s,
///   or without it >= 25 km/h for 60 s. Activity recognition alone, and
///   vibration, never start a session.
/// - Recent walking/running/cycling blocks a start below 35 km/h.
/// - Stops (lights, jams) keep the session; it ends after confirmed walking,
///   a long standstill, or a long GPS loss without vehicle activity.
/// - Limitation: a phone cannot reliably tell the driver from a passenger
///   (bus, taxi, passenger seat). The driver can stop a session manually,
///   which suppresses auto-restart until the vehicle has stopped.
class DrivingDetector {
  DrivingDetector({this.config = const DrivingDetectorConfig()});

  DrivingDetectorConfig config;

  ActivityType _activity = ActivityType.unknown;
  int _activityConf = 0;
  DateTime? _activityAt;
  DateTime? _lastFootAt;
  double? _speedKmh;
  double? _speedAccuracy;
  DateTime? _speedAt;

  /// Vibration (acceleration std-dev) is kept for diagnostics only; it is
  /// not driving evidence.
  double vibration = 0;

  DrivingState _state = DrivingState.idle;
  bool _manual = false;
  DateTime? _evidenceSince;
  DateTime? _lastEvidenceAt;
  DateTime? _stoppingSince;
  DateTime? _walkingSince;
  DateTime? _noSpeedSince;
  DateTime? _endedAt;
  double _confidence = 0;
  double _progress = 0;
  DrivingEvidence _evidence = DrivingEvidence.none;

  /// After a manual stop, auto-start is suppressed until the vehicle has
  /// been stationary for [suppressClearSec] (the driver chose to stop
  /// monitoring this trip, e.g. as a passenger).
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
    if (speedMps.isNaN || speedMps < 0) return; // invalid reading
    if (accuracyMps != null && accuracyMps > config.maxSpeedAccuracyMps) return;
    _speedKmh = speedMps * 3.6;
    _speedAccuracy = accuracyMps;
    _speedAt = t;
  }

  /// Standard deviation of acceleration magnitude (m/s²). Diagnostics only.
  void onVibration(double stdDev, DateTime t) => vibration = stdDev;

  DrivingStatus startManual(DateTime t) {
    _manual = true;
    _suppressed = false;
    final wasDriving = _state == DrivingState.driving || _state == DrivingState.stopping;
    _state = DrivingState.driving;
    _resetTimers();
    _progress = 1;
    return _status(wasDriving ? DrivingEvent.none : DrivingEvent.started, t);
  }

  DrivingStatus stopManual(DateTime t) {
    final was = _state == DrivingState.driving || _state == DrivingState.stopping;
    _manual = false;
    _resetTimers();
    _progress = 0;
    if (was) {
      _suppressed = true;
      _stillSince = null;
      _state = DrivingState.ended;
      _endedAt = t;
    } else {
      _state = DrivingState.idle;
    }
    return _status(was ? DrivingEvent.ended : DrivingEvent.none, t);
  }

  void _resetTimers() => _evidenceSince = _lastEvidenceAt = _stoppingSince = _walkingSince = _noSpeedSince = null;

  bool _speedFresh(DateTime t) => _speedAt != null && t.difference(_speedAt!).inSeconds <= config.speedFreshSec;
  bool _actFresh(DateTime t) => _activityAt != null && t.difference(_activityAt!).inSeconds <= config.activityFreshSec;
  bool _vehicleActivity(DateTime t) =>
      _actFresh(t) && _activity == ActivityType.inVehicle && _activityConf >= config.minActivityConf;
  bool _walking(DateTime t) => _actFresh(t) && _activity == ActivityType.onFoot && _activityConf >= 70;

  /// Classifies the current start evidence and its strength.
  DrivingEvidence _classify(DateTime t) {
    final speedFresh = _speedFresh(t);
    final v = speedFresh ? _speedKmh! : null;
    final vehicle = _vehicleActivity(t);
    final recentFoot = _lastFootAt != null && t.difference(_lastFootAt!).inSeconds <= config.footBlockSec;
    final bike = _actFresh(t) && _activity == ActivityType.onBicycle && _activityConf >= 70;

    // Confidence (display/diagnostics): evidence strength, not progress.
    final act = vehicle ? _activityConf / 100.0 : 0.0;
    final spd = v == null ? 0.0 : v >= 25 ? 1.0 : v >= 15 ? 0.6 : v >= 8 ? 0.3 : 0.0;
    _confidence = (0.5 * act + 0.5 * spd).clamp(0.0, 1.0);

    if ((recentFoot || bike) && !(v != null && v >= config.footOverrideKmh)) {
      _confidence = 0;
      return (vehicle || (v != null && v >= config.vehicleSpeedKmh))
          ? DrivingEvidence.blockedByFootOrBike
          : DrivingEvidence.none;
    }
    if (v != null && vehicle && v >= config.vehicleSpeedKmh) return DrivingEvidence.activityAndSpeed;
    if (v != null && v >= config.speedOnlyKmh) return DrivingEvidence.speedOnly;
    if (vehicle) return DrivingEvidence.vehicleActivityOnly;
    return DrivingEvidence.none;
  }

  /// Reliable evidence that the vehicle is not moving (for stops and for
  /// clearing the manual-stop suppression). GPS loss alone is NOT a stop.
  bool _stationary(DateTime t) =>
      (_speedFresh(t) && _speedKmh! < config.stopSpeedKmh) ||
      (!_speedFresh(t) && _walking(t)) ||
      (!_speedFresh(t) && _actFresh(t) && _activity == ActivityType.still && _activityConf >= 70);

  /// Re-evaluates the state. Call on every input and on a periodic timer.
  DrivingStatus tick(DateTime t) {
    _evidence = _classify(t);
    var event = DrivingEvent.none;

    switch (_state) {
      case DrivingState.idle:
      case DrivingState.candidate:
      case DrivingState.ended:
        event = _tickVerification(t);
      case DrivingState.driving:
      case DrivingState.stopping:
        if (_manual) {
          _state = DrivingState.driving; // manual sessions end only manually
          break;
        }
        event = _tickSession(t);
    }
    return _status(event, t);
  }

  DrivingEvent _tickVerification(DateTime t) {
    if (_suppressed) {
      if (_stationary(t)) {
        _stillSince ??= t;
        if (t.difference(_stillSince!).inSeconds >= suppressClearSec) _suppressed = false;
      } else {
        _stillSince = null;
      }
      _evidenceSince = _lastEvidenceAt = null;
      _progress = 0;
      if (_state != DrivingState.ended || t.difference(_endedAt!).inSeconds >= config.endedHoldSec) {
        _state = DrivingState.idle;
      }
      return DrivingEvent.none;
    }

    final strong = _evidence == DrivingEvidence.activityAndSpeed || _evidence == DrivingEvidence.speedOnly;
    if (strong) {
      _evidenceSince ??= t;
      _lastEvidenceAt = t;
    } else if (_lastEvidenceAt != null && t.difference(_lastEvidenceAt!).inSeconds > config.evidenceGapSec) {
      _evidenceSince = _lastEvidenceAt = null;
    }

    final need = _evidence == DrivingEvidence.activityAndSpeed || _vehicleActivity(t)
        ? config.startPersistenceSec
        : config.speedOnlyPersistenceSec;
    // Only time backed by evidence counts: a tolerated gap neither resets nor
    // advances verification, and a session starts only on a tick that has
    // strong evidence.
    final elapsed =
        _evidenceSince == null ? 0 : _lastEvidenceAt!.difference(_evidenceSince!).inMilliseconds / 1000.0;
    if (strong && elapsed >= need) {
      _state = DrivingState.driving;
      _resetTimers();
      _progress = 1;
      return DrivingEvent.started;
    }
    // Never 100 % while verifying.
    _progress = (elapsed / need).clamp(0.0, 0.99);

    final verifying = _evidenceSince != null ||
        _evidence == DrivingEvidence.vehicleActivityOnly ||
        _evidence == DrivingEvidence.blockedByFootOrBike;
    if (verifying) {
      _state = DrivingState.candidate;
    } else if (_state == DrivingState.ended && t.difference(_endedAt!).inSeconds < config.endedHoldSec) {
      // keep showing "trip ended" briefly
    } else {
      _state = DrivingState.idle;
    }
    return DrivingEvent.none;
  }

  DrivingEvent _tickSession(DateTime t) {
    final speedFresh = _speedFresh(t);

    // Walking away from the car.
    if (_walking(t) && !(speedFresh && _speedKmh! >= config.resumeSpeedKmh)) {
      _walkingSince ??= t;
      if (t.difference(_walkingSince!).inSeconds >= config.walkEndSec) return _end(t);
    } else {
      _walkingSince = null;
    }

    // Long GPS loss without vehicle activity (e.g. underground car park).
    if (!speedFresh && !_vehicleActivity(t)) {
      _noSpeedSince ??= t;
      if (t.difference(_noSpeedSince!).inSeconds >= config.gpsLostEndSec) return _end(t);
    } else {
      _noSpeedSince = null;
    }

    if (_state == DrivingState.driving) {
      if (_stationary(t)) {
        _stoppingSince = t;
        _state = DrivingState.stopping;
      }
    } else {
      if (speedFresh && _speedKmh! >= config.resumeSpeedKmh) {
        _state = DrivingState.driving;
        _stoppingSince = null;
      } else {
        final limit = _vehicleActivity(t) ? config.jamEndTimeoutSec : config.endTimeoutSec;
        if (t.difference(_stoppingSince!).inSeconds >= limit) return _end(t);
      }
    }
    return DrivingEvent.none;
  }

  DrivingEvent _end(DateTime t) {
    _state = DrivingState.ended;
    _endedAt = t;
    _resetTimers();
    _progress = 0;
    return DrivingEvent.ended;
  }

  DrivingStatus _status(DrivingEvent e, DateTime t) => DrivingStatus(
        state: _state,
        confidence: _confidence,
        manual: _manual,
        event: e,
        speedKmh: _speedKmh,
        activity: _activity,
        progress: _progress,
        evidence: _evidence,
        activityConfidence: _activityConf,
        activityAgeSec: _activityAt == null ? null : t.difference(_activityAt!).inSeconds,
        speedAccuracyMps: _speedAccuracy,
        speedAgeSec: _speedAt == null ? null : t.difference(_speedAt!).inSeconds,
      );
}
