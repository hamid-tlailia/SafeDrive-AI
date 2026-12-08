import '../../driver_monitoring/domain/attention_tracker.dart';
import 'drowsiness_config.dart';
import 'motion_context.dart';

enum DrowsinessLevel { unavailable, normal, early, critical }

/// Whether drowsiness-driving alerts may be raised right now. Alerts are
/// authorized only during a confirmed (automatic or manual) driving session.
enum AlertGate {
  /// No active driving session: no early or critical alert, no evidence kept.
  noSession,

  /// Session active but the face/eyes cannot be measured: never treated as
  /// drowsiness.
  trackingUnavailable,

  /// Session active and tracking OK: the policy below applies.
  authorized,
}

enum DrowsinessReason { prolongedClosure, repeatedClosures, perclos, yawning, nodding, headDown, distraction, combined }

/// Output of the engine after each attention snapshot.
class DrowsinessState {
  const DrowsinessState({
    required this.level,
    required this.activeAlert,
    this.reasons = const {},
    this.escalationStage = 0,
    this.alertStartedAt,
    this.newAlert = false,
    this.escalated = false,
    this.motion = MotionContext.unknown,
    this.gate = AlertGate.noSession,
  });

  static const initial = DrowsinessState(
    level: DrowsinessLevel.unavailable,
    activeAlert: DrowsinessLevel.normal,
  );

  /// Current measured level (what the indicators show right now).
  final DrowsinessLevel level;

  /// Alert currently presented to the driver: normal (none), early or
  /// critical. Unlike [level], alerts persist until acknowledged/cleared.
  final DrowsinessLevel activeAlert;
  final Set<DrowsinessReason> reasons;

  /// For critical alerts: 0 on first trigger, +1 every repeat interval
  /// while unacknowledged (drives louder/stronger alarm).
  final int escalationStage;
  final DateTime? alertStartedAt;

  /// True only on the update where an alert was (re)raised.
  final bool newAlert;

  /// True only on the update where a critical alert escalated.
  final bool escalated;

  /// Vehicle motion context used for this decision.
  final MotionContext motion;

  /// Alert authorization decision for this update.
  final AlertGate gate;
}

/// Multi-signal, persistence-based drowsiness classifier with cooldowns and
/// escalation. Pure logic: feed it [AttentionSnapshot]s, act on the result.
class DrowsinessEngine {
  DrowsinessEngine({DrowsinessConfig config = const DrowsinessConfig()}) : _cfg = config;

  DrowsinessConfig _cfg;
  set config(DrowsinessConfig c) => _cfg = c;

  DrowsinessState _state = DrowsinessState.initial;
  DrowsinessState get state => _state;

  DateTime? _earlySince;
  DateTime? _earlyCooldownUntil;
  DateTime? _criticalSuppressedUntil;
  DateTime? _calmSince;
  DateTime? _lastEscalation;

  void reset() {
    _state = DrowsinessState.initial;
    _earlySince = _earlyCooldownUntil = _criticalSuppressedUntil = _calmSince = _lastEscalation = null;
  }

  /// Policy:
  /// - EARLY (orange) = fatigue evidence accumulated over time: repeated long
  ///   eye closures, PERCLOS, yawns, nods, looking away while moving. A single
  ///   isolated eye closure does NOT raise an early warning by itself; it is
  ///   recorded and counts as evidence once it ends.
  /// - CRITICAL (red) = immediate danger: eyes closed >= criticalClosureMs or
  ///   head down while the vehicle is moving (or motion unknown: fail-safe),
  ///   or strong drowsiness evidence (PERCLOS critical, repeated nods, three
  ///   independent early signals) in any context.
  /// - Vehicle confirmed stationary DURING a session (traffic light, jam):
  ///   eye closures, head-down and looking away are not an immediate danger,
  ///   so no critical alarm for them; closures still count toward the fatigue
  ///   evidence (orange). Motion unknown during a session (GPS lost, tunnel)
  ///   is treated as moving: the session itself is the confirmation.
  /// - Levels name what is measured: early = possible fatigue, critical =
  ///   immediate driving danger. A prolonged closure is a danger while
  ///   driving whatever its cause; it is not a medical diagnosis.
  ///
  /// SESSION GATE: when [sessionActive] is false the engine raises nothing,
  /// clears any active alert and drops its persistence/cooldown state, so a
  /// stale alert can never survive into or out of a driving session.
  /// Sensitivity presets only change thresholds; they cannot bypass this.
  DrowsinessState update(AttentionSnapshot s, {required bool sessionActive, MotionContext motion = MotionContext.unknown}) {
    final now = s.time;
    if (!sessionActive) {
      reset();
      _state = DrowsinessState(
        level: s.isTracking ? DrowsinessLevel.normal : DrowsinessLevel.unavailable,
        activeAlert: DrowsinessLevel.normal,
        motion: motion,
        gate: AlertGate.noSession,
      );
      return _state;
    }
    final early = <DrowsinessReason>{};
    final critical = <DrowsinessReason>{};
    final moving = motion != MotionContext.stationary;

    if (s.isTracking) {
      if (moving && s.currentClosureMs >= _cfg.criticalClosureMs) critical.add(DrowsinessReason.prolongedClosure);
      if (s.perclos != null && s.perclos! >= _cfg.perclosCritical) critical.add(DrowsinessReason.perclos);
      if (s.nodsInWindow >= _cfg.nodsCritical) critical.add(DrowsinessReason.nodding);
      if (moving && s.headDownMs >= _cfg.headDownCriticalMs) critical.add(DrowsinessReason.headDown);

      if (s.longClosuresInWindow >= _cfg.longClosuresEarly) early.add(DrowsinessReason.repeatedClosures);
      if (s.perclos != null && s.perclos! >= _cfg.perclosEarly) early.add(DrowsinessReason.perclos);
      if (s.yawnsInWindow >= _cfg.yawnsEarly) early.add(DrowsinessReason.yawning);
      if (s.nodsInWindow >= _cfg.nodsEarly) early.add(DrowsinessReason.nodding);
      if (moving && s.awayMs >= _cfg.distractionMs) early.add(DrowsinessReason.distraction);

      // Three independent early signals together are treated as critical.
      if (early.length >= 3) critical.add(DrowsinessReason.combined);
    }

    // Measured level.
    final DrowsinessLevel level;
    if (!s.isTracking) {
      level = DrowsinessLevel.unavailable;
    } else if (critical.isNotEmpty) {
      level = DrowsinessLevel.critical;
    } else if (early.isNotEmpty) {
      level = DrowsinessLevel.early;
    } else {
      level = DrowsinessLevel.normal;
    }

    // Early persistence tracking.
    if (early.isNotEmpty) {
      _earlySince ??= now;
      _calmSince = null;
    } else {
      _earlySince = null;
      if (s.isTracking) _calmSince ??= now;
    }

    var active = _state.activeAlert;
    var reasons = _state.reasons;
    var stage = _state.escalationStage;
    var started = _state.alertStartedAt;
    var newAlert = false;
    var escalated = false;

    final criticalAllowed = _criticalSuppressedUntil == null || now.isAfter(_criticalSuppressedUntil!);

    if (critical.isNotEmpty && active != DrowsinessLevel.critical && criticalAllowed) {
      active = DrowsinessLevel.critical;
      reasons = {...critical, ...early};
      stage = 0;
      started = now;
      _lastEscalation = now;
      newAlert = true;
    } else if (active == DrowsinessLevel.critical) {
      // Critical persists until acknowledged — even if the face disappears
      // (a head drop can hide the face). Escalate while unacknowledged.
      if (critical.isNotEmpty) reasons = {...reasons, ...critical};
      if (_lastEscalation != null &&
          now.difference(_lastEscalation!).inSeconds >= _cfg.criticalRepeatSec) {
        stage += 1;
        _lastEscalation = now;
        escalated = true;
      }
    } else if (active == DrowsinessLevel.normal && early.isNotEmpty) {
      final persisted = now.difference(_earlySince!).inMilliseconds >= _cfg.earlyPersistenceMs;
      // Repeated closures and looking away are already time-qualified; two
      // distinct signals are corroborating evidence: none of these needs the
      // extra persistence wait.
      final immediate = early.contains(DrowsinessReason.repeatedClosures) ||
          early.contains(DrowsinessReason.distraction) ||
          early.length >= 2;
      final cooledDown = _earlyCooldownUntil == null || now.isAfter(_earlyCooldownUntil!);
      if ((persisted || immediate) && cooledDown) {
        active = DrowsinessLevel.early;
        reasons = early;
        stage = 0;
        started = now;
        newAlert = true;
      }
    } else if (active == DrowsinessLevel.early) {
      if (early.isNotEmpty) reasons = {...reasons, ...early};
      // Auto-clear an early alert after 10 s of normal, tracked readings.
      if (_calmSince != null && now.difference(_calmSince!).inSeconds >= 10) {
        active = DrowsinessLevel.normal;
        reasons = const {};
        started = null;
      }
    }

    _state = DrowsinessState(
      level: level,
      activeAlert: active,
      reasons: reasons,
      escalationStage: stage,
      alertStartedAt: started,
      newAlert: newAlert,
      escalated: escalated,
      motion: motion,
      gate: s.isTracking ? AlertGate.authorized : AlertGate.trackingUnavailable,
    );
    return _state;
  }

  /// Driver acknowledged the current alert.
  void acknowledge(DateTime now) {
    if (_state.activeAlert == DrowsinessLevel.early) {
      _earlyCooldownUntil = now.add(Duration(seconds: _cfg.earlyCooldownSec));
    } else if (_state.activeAlert == DrowsinessLevel.critical) {
      // Brief guard so the alarm does not instantly re-trigger on the same
      // stale window; it re-fires if the danger persists.
      _criticalSuppressedUntil = now.add(const Duration(seconds: 15));
      _earlyCooldownUntil = now.add(const Duration(seconds: 60));
    }
    _earlySince = null;
    _state = DrowsinessState(
        level: _state.level, activeAlert: DrowsinessLevel.normal, motion: _state.motion, gate: _state.gate);
  }
}
