import 'dart:collection';

import '../../drowsiness/domain/drowsiness_config.dart';
import 'face_metrics.dart';

enum TrackingStatus { notStarted, ok, noFace, lowQuality }

enum HeadState { unknown, centered, down, away }

/// Aggregated, real-time attention metrics derived from [FaceSample]s.
class AttentionSnapshot {
  const AttentionSnapshot({
    required this.time,
    required this.tracking,
    this.openness,
    this.perclos,
    this.blinksPerMinute,
    this.currentClosureMs = 0,
    this.yawnsInWindow = 0,
    this.nodsInWindow = 0,
    this.headDownMs = 0,
    this.awayMs = 0,
    this.headState = HeadState.unknown,
    this.attentionScore,
    this.longClosures = 0,
    this.yawning = false,
  });

  factory AttentionSnapshot.initial(DateTime t) =>
      AttentionSnapshot(time: t, tracking: TrackingStatus.notStarted);

  final DateTime time;
  final TrackingStatus tracking;

  /// Eye openness 0..1 relative to the driver's baseline. Null = unknown.
  final double? openness;

  /// Fraction of time eyes were closed in the PERCLOS window. Null until
  /// enough valid data exists.
  final double? perclos;
  final double? blinksPerMinute;
  final int currentClosureMs;
  final int yawnsInWindow;
  final int nodsInWindow;
  final int headDownMs;
  final int awayMs;
  final HeadState headState;

  /// Heuristic 0..100 attention score. Null when not measurable.
  final int? attentionScore;
  final int longClosures;
  final bool yawning;

  bool get isTracking => tracking == TrackingStatus.ok;
}

class _Frame {
  _Frame(this.t, this.valid, this.closed);
  final DateTime t;
  final bool valid;
  final bool closed;
}

/// Converts a stream of face samples into attention metrics: eye openness,
/// blinks, closure duration, PERCLOS, yawns, nods and head orientation.
///
/// The tracker self-calibrates: eye openness is measured relative to the
/// driver's own open-eye EAR (80th percentile of recent open-eye frames) and
/// head pose relative to a slowly adapting neutral pose.
class AttentionTracker {
  AttentionTracker({DrowsinessConfig config = const DrowsinessConfig()}) : _cfg = config;

  DrowsinessConfig _cfg;
  set config(DrowsinessConfig c) => _cfg = c;

  final _frames = Queue<_Frame>();
  final _earBaseline = Queue<(DateTime, double)>();
  final _blinks = Queue<DateTime>();
  final _yawns = Queue<DateTime>();
  final _nods = Queue<DateTime>();

  DateTime? _start;
  DateTime? _lastValid;
  bool _lastFacePresent = false;
  DateTime? _closureStart;
  DateTime? _yawnStart;
  DateTime? _headDownStart;
  DateTime? _awayStart;
  double? _basePitch;
  double? _baseYaw;
  double? _cachedBaseEar;
  int _baselineDirty = 0;
  int _longClosures = 0;

  void reset() {
    _frames.clear();
    _earBaseline.clear();
    _blinks.clear();
    _yawns.clear();
    _nods.clear();
    _start = _lastValid = _closureStart = _yawnStart = _headDownStart = _awayStart = null;
    _basePitch = _baseYaw = _cachedBaseEar = null;
    _lastFacePresent = false;
    _longClosures = 0;
  }

  double? get baselineEar => _cachedBaseEar;

  AttentionSnapshot add(FaceSample s) {
    final t = s.time;
    _start ??= t;
    final valid = s.facePresent && s.quality >= _cfg.minQuality;
    _lastFacePresent = s.facePresent;
    if (valid) _lastValid = t;

    // --- Eye openness --------------------------------------------------
    if (valid && s.ear != null && (s.eyeOpenProbability == null || s.eyeOpenProbability! > 0.7)) {
      _earBaseline.add((t, s.ear!));
      _baselineDirty++;
    }
    while (_earBaseline.isNotEmpty && t.difference(_earBaseline.first.$1).inSeconds > 120) {
      _earBaseline.removeFirst();
      _baselineDirty++;
    }
    if (_baselineDirty > 10 || (_cachedBaseEar == null && _earBaseline.length >= 20)) {
      _cachedBaseEar = _percentile(_earBaseline.map((e) => e.$2).toList(), 0.8);
      if (_earBaseline.length < 20) _cachedBaseEar = null;
      _baselineDirty = 0;
    }

    double? openness;
    if (valid) {
      final parts = <double>[];
      if (s.ear != null && _cachedBaseEar != null && _cachedBaseEar! > 0) {
        parts.add((s.ear! / _cachedBaseEar!).clamp(0.0, 1.0));
      }
      if (s.eyeOpenProbability != null) parts.add(s.eyeOpenProbability!.clamp(0.0, 1.0));
      if (parts.isNotEmpty) openness = parts.reduce((a, b) => a + b) / parts.length;
    }
    final closed = openness != null && openness < _cfg.eyeClosedOpenness;

    // --- Closure episodes ---------------------------------------------
    if (closed) {
      _closureStart ??= t;
    } else if (valid && openness != null && _closureStart != null) {
      final d = t.difference(_closureStart!).inMilliseconds;
      if (d <= _cfg.blinkMaxMs) {
        _blinks.add(t);
      } else if (d >= _cfg.earlyClosureMs) {
        _longClosures++;
      }
      _closureStart = null;
    } else if (!valid && _closureStart != null && _lastValid != null &&
        t.difference(_lastValid!).inMilliseconds > _cfg.trackingLostMs) {
      // Cannot see the eyes any more: do not extrapolate a closure.
      _closureStart = null;
    }
    final closureMs = _closureStart == null ? 0 : t.difference(_closureStart!).inMilliseconds;

    // --- PERCLOS --------------------------------------------------------
    _frames.add(_Frame(t, valid && openness != null, closed));
    final window = Duration(seconds: _cfg.perclosWindowSec);
    while (_frames.isNotEmpty && t.difference(_frames.first.t) > window) {
      _frames.removeFirst();
    }
    double? perclos;
    final validCount = _frames.where((f) => f.valid).length;
    if (validCount > 0) {
      final span = t.difference(_frames.first.t).inMilliseconds / window.inMilliseconds;
      final coverage = (validCount / _frames.length) * span.clamp(0.0, 1.0);
      if (coverage >= _cfg.minValidCoverage) {
        perclos = _frames.where((f) => f.valid && f.closed).length / validCount;
      }
    }

    // --- Yawns ------------------------------------------------------------
    var yawning = false;
    if (valid && s.mar != null && s.mar! > _cfg.yawnMar) {
      _yawnStart ??= t;
      yawning = t.difference(_yawnStart!).inMilliseconds >= _cfg.yawnMinMs;
    } else if (_yawnStart != null && (valid || _lastValid == null ||
        t.difference(_lastValid!).inMilliseconds > _cfg.trackingLostMs)) {
      if (t.difference(_yawnStart!).inMilliseconds >= _cfg.yawnMinMs) _yawns.add(t);
      _yawnStart = null;
    }

    // --- Head pose ------------------------------------------------------
    var head = HeadState.unknown;
    if (valid && s.pitch != null && s.yaw != null) {
      _basePitch ??= s.pitch;
      _baseYaw ??= s.yaw;
      final dPitch = s.pitch! - _basePitch!;
      final dYaw = (s.yaw! - _baseYaw!).abs();
      if (dPitch <= -_cfg.nodPitchDeg) {
        _headDownStart ??= t;
      } else if (_headDownStart != null) {
        final d = t.difference(_headDownStart!).inMilliseconds;
        if (d >= _cfg.nodMinMs && d <= _cfg.nodMaxMs) _nods.add(t);
        _headDownStart = null;
      }
      if (dYaw >= _cfg.distractionYawDeg) {
        _awayStart ??= t;
      } else {
        _awayStart = null;
      }
      if (_headDownStart == null && _awayStart == null) {
        // Slowly adapt neutral pose (phone mount angle differs per car).
        const a = 0.01;
        _basePitch = _basePitch! * (1 - a) + s.pitch! * a;
        _baseYaw = _baseYaw! * (1 - a) + s.yaw! * a;
      }
      head = _headDownStart != null
          ? HeadState.down
          : _awayStart != null
              ? HeadState.away
              : HeadState.centered;
    } else if (!valid && _lastValid != null &&
        t.difference(_lastValid!).inMilliseconds > _cfg.trackingLostMs) {
      _headDownStart = null;
      _awayStart = null;
    }
    final headDownMs = _headDownStart == null ? 0 : t.difference(_headDownStart!).inMilliseconds;
    final awayMs = _awayStart == null ? 0 : t.difference(_awayStart!).inMilliseconds;

    // --- Windows --------------------------------------------------------
    _prune(_blinks, t, const Duration(seconds: 60));
    _prune(_yawns, t, Duration(minutes: _cfg.yawnWindowMin));
    _prune(_nods, t, Duration(minutes: _cfg.nodWindowMin));

    final elapsed = t.difference(_start!).inMilliseconds / 1000.0;
    double? bpm;
    if (perclos != null && elapsed >= 10) {
      bpm = elapsed >= 60 ? _blinks.length.toDouble() : _blinks.length * 60 / elapsed;
    }

    // --- Tracking status ------------------------------------------------
    TrackingStatus tracking;
    if (_lastValid == null || t.difference(_lastValid!).inMilliseconds > _cfg.trackingLostMs) {
      tracking = _lastFacePresent ? TrackingStatus.lowQuality : TrackingStatus.noFace;
    } else {
      tracking = TrackingStatus.ok;
    }

    int? score;
    if (perclos != null && tracking == TrackingStatus.ok) {
      var v = 100.0;
      v -= (perclos / _cfg.perclosCritical).clamp(0.0, 1.0) * 50;
      v -= (_yawns.length * 5).clamp(0, 15);
      v -= (_nods.length * 10).clamp(0, 20);
      if (closureMs >= _cfg.earlyClosureMs) v -= 15;
      if (awayMs >= _cfg.distractionMs) v -= 10;
      score = v.clamp(0, 100).round();
    }

    return AttentionSnapshot(
      time: t,
      tracking: tracking,
      openness: openness,
      perclos: perclos,
      blinksPerMinute: bpm,
      currentClosureMs: closureMs,
      yawnsInWindow: _yawns.length,
      nodsInWindow: _nods.length,
      headDownMs: headDownMs,
      awayMs: awayMs,
      headState: head,
      attentionScore: score,
      longClosures: _longClosures,
      yawning: yawning,
    );
  }

  static void _prune(Queue<DateTime> q, DateTime t, Duration d) {
    while (q.isNotEmpty && t.difference(q.first) > d) {
      q.removeFirst();
    }
  }

  static double _percentile(List<double> v, double p) {
    if (v.isEmpty) return 0;
    v.sort();
    final i = ((v.length - 1) * p).round();
    return v[i];
  }
}
