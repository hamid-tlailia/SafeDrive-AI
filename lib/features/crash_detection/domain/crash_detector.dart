import 'dart:collection';
import 'dart:math' as math;

const double kG = 9.80665;

class CrashConfig {
  const CrashConfig({
    this.impactG = 4.0,
    this.minSpeedBeforeKmh = 20,
    this.freefallG = 0.35,
    this.freefallMinMs = 120,
    this.evaluationSec = 10,
    this.stoppedKmh = 8,
    this.confirmThreshold = 0.6,
    this.cooldownSec = 60,
  });

  /// Peak acceleration magnitude (in g) that opens a candidate. Many phone
  /// IMUs saturate at 8–16 g, so real crash peaks may be clipped.
  final double impactG;
  final double minSpeedBeforeKmh;

  /// A free-fall phase before the spike indicates a dropped phone.
  final double freefallG;
  final int freefallMinMs;

  /// Time after impact used to observe the vehicle's behaviour.
  final int evaluationSec;
  final double stoppedKmh;
  final double confirmThreshold;
  final int cooldownSec;
}

enum CrashPhase { idle, evaluating }

class CrashAssessment {
  const CrashAssessment({
    required this.confidence,
    required this.peakG,
    required this.speedBeforeKmh,
    required this.speedAfterKmh,
    required this.peakRotationDps,
    required this.rejectedReason,
    required this.time,
  });

  final double confidence;
  final double peakG;
  final double? speedBeforeKmh;
  final double? speedAfterKmh;
  final double peakRotationDps;

  /// Non-null when the candidate was rejected as a false positive.
  final String? rejectedReason;
  final DateTime time;

  bool get confirmed => rejectedReason == null;
}

class _Acc {
  _Acc(this.t, this.g);
  final DateTime t;
  final double g;
}

/// Multi-stage crash candidate detector:
/// 1. impact spike  2. reject drops / low-speed events
/// 3. observe post-impact speed & stillness  4. score.
///
/// It only produces *candidates* for user confirmation; it never contacts
/// anyone by itself.
class CrashDetector {
  CrashDetector({this.config = const CrashConfig()});

  CrashConfig config;

  final _acc = Queue<_Acc>();
  final _speeds = Queue<(DateTime, double)>();
  CrashPhase _phase = CrashPhase.idle;
  DateTime? _impactAt;
  double _peakG = 0;
  double _peakRot = 0;
  double? _speedBefore;
  bool _freefall = false;
  DateTime? _cooldownUntil;
  final _postAcc = <double>[];

  CrashPhase get phase => _phase;

  void reset() {
    _acc.clear();
    _speeds.clear();
    _phase = CrashPhase.idle;
    _impactAt = null;
    _postAcc.clear();
    _cooldownUntil = null;
  }

  /// Raw accelerometer incl. gravity, m/s².
  void onAccelerometer(double x, double y, double z, DateTime t) {
    final g = math.sqrt(x * x + y * y + z * z) / kG;
    _acc.add(_Acc(t, g));
    while (_acc.isNotEmpty && t.difference(_acc.first.t).inMilliseconds > 2000) {
      _acc.removeFirst();
    }
    if (_phase == CrashPhase.idle) {
      final cooling = _cooldownUntil != null && t.isBefore(_cooldownUntil!);
      if (g >= config.impactG && !cooling) {
        _phase = CrashPhase.evaluating;
        _impactAt = t;
        _peakG = g;
        _peakRot = 0;
        _speedBefore = _speedAround(t, before: true);
        _freefall = _hadFreefall(t);
        _postAcc.clear();
      }
    } else {
      if (t.difference(_impactAt!).inMilliseconds < 500) {
        _peakG = math.max(_peakG, g);
      } else {
        _postAcc.add(g);
      }
    }
  }

  /// Gyroscope rad/s.
  void onGyroscope(double x, double y, double z, DateTime t) {
    if (_phase != CrashPhase.evaluating) return;
    if (t.difference(_impactAt!).inMilliseconds > 2000) return;
    final dps = math.sqrt(x * x + y * y + z * z) * 180 / math.pi;
    _peakRot = math.max(_peakRot, dps);
  }

  void onSpeed(double speedMps, DateTime t) {
    if (speedMps < 0) return;
    _speeds.add((t, speedMps * 3.6));
    while (_speeds.isNotEmpty && t.difference(_speeds.first.$1).inSeconds > 60) {
      _speeds.removeFirst();
    }
  }

  /// Call periodically. Returns an assessment once evaluation completes.
  CrashAssessment? tick(DateTime t) {
    if (_phase != CrashPhase.evaluating) return null;
    if (t.difference(_impactAt!).inSeconds < config.evaluationSec) return null;
    final a = _assess(t);
    _phase = CrashPhase.idle;
    _cooldownUntil = t.add(Duration(seconds: config.cooldownSec));
    return a;
  }

  double? _speedAround(DateTime t, {required bool before}) {
    // Max speed in the 10 s before impact (GPS lags ~1 s).
    final xs = _speeds.where((s) =>
        before ? !s.$1.isAfter(t) && t.difference(s.$1).inSeconds <= 10 : s.$1.isAfter(t));
    if (xs.isEmpty) return null;
    if (before) return xs.map((e) => e.$2).reduce(math.max);
    // After: average of readings in the last 4 s of the evaluation window.
    final last = xs.where((s) => s.$1.difference(t).inSeconds >= config.evaluationSec - 4).toList();
    final use = last.isEmpty ? xs.toList() : last;
    return use.map((e) => e.$2).reduce((a, b) => a + b) / use.length;
  }

  bool _hadFreefall(DateTime impact) {
    DateTime? start;
    for (final a in _acc) {
      if (impact.difference(a.t).inMilliseconds > 1500 || !a.t.isBefore(impact)) continue;
      if (a.g < config.freefallG) {
        start ??= a.t;
        if (a.t.difference(start).inMilliseconds >= config.freefallMinMs) return true;
      } else {
        start = null;
      }
    }
    return false;
  }

  CrashAssessment _assess(DateTime t) {
    final after = _speedAround(_impactAt!, before: false);
    String? reject;
    if (_freefall) reject = 'phone_drop';
    if (reject == null && _speedBefore != null && _speedBefore! < config.minSpeedBeforeKmh) {
      reject = 'low_speed';
    }
    if (reject == null && _speedBefore != null && after != null &&
        after > math.max(config.stoppedKmh, _speedBefore! * 0.6)) {
      reject = 'vehicle_kept_moving';
    }

    // Score components (0..1).
    final impact = ((_peakG - config.impactG) / (8 - config.impactG)).clamp(0.0, 1.0) * 0.5 + 0.5;
    double speedDrop = 0.4; // unknown speed: neutral-low evidence
    if (_speedBefore != null && after != null) {
      speedDrop = ((_speedBefore! - after) / math.max(_speedBefore!, 1)).clamp(0.0, 1.0);
    }
    final rotation = (_peakRot / 300).clamp(0.0, 1.0);
    double still = 0.5;
    if (_postAcc.length > 10) {
      final mean = _postAcc.reduce((a, b) => a + b) / _postAcc.length;
      final varc = _postAcc.map((g) => (g - mean) * (g - mean)).reduce((a, b) => a + b) / _postAcc.length;
      still = (1 - math.sqrt(varc) / 0.3).clamp(0.0, 1.0);
    }
    var conf = 0.35 * impact + 0.35 * speedDrop + 0.15 * rotation + 0.15 * still;
    if (reject != null) conf = math.min(conf, 0.2);
    if (reject == null && conf < config.confirmThreshold) reject = 'low_confidence';

    return CrashAssessment(
      confidence: conf,
      peakG: _peakG,
      speedBeforeKmh: _speedBefore,
      speedAfterKmh: after,
      peakRotationDps: _peakRot,
      rejectedReason: reject,
      time: _impactAt!,
    );
  }
}
