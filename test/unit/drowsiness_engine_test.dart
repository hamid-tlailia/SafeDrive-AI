import 'package:flutter_test/flutter_test.dart';
import 'package:safedrive_ai/features/driver_monitoring/domain/attention_tracker.dart';
import 'package:safedrive_ai/features/drowsiness/domain/drowsiness_engine.dart';
import 'package:safedrive_ai/features/drowsiness/domain/motion_context.dart';

import 'test_helpers.dart';

AttentionSnapshot snap(double sec,
        {double? perclos = 0.02,
        int closure = 0,
        int yawns = 0,
        int nods = 0,
        int headDown = 0,
        int away = 0,
        int longWin = 0,
        TrackingStatus tracking = TrackingStatus.ok}) =>
    AttentionSnapshot(
      time: t0.add(Duration(milliseconds: (sec * 1000).round())),
      tracking: tracking,
      perclos: perclos,
      currentClosureMs: closure,
      yawnsInWindow: yawns,
      nodsInWindow: nods,
      headDownMs: headDown,
      awayMs: away,
      longClosuresInWindow: longWin,
    );

/// Existing policy tests run inside a confirmed driving session; the session
/// gate itself is covered in session_gate_test.dart.
extension on DrowsinessEngine {
  DrowsinessState inSession(AttentionSnapshot s, {MotionContext motion = MotionContext.unknown}) =>
      update(s, motion: motion, sessionActive: true);
}

void main() {
  test('normal readings never alert', () {
    final e = DrowsinessEngine();
    for (var i = 0; i < 100; i++) {
      final s = e.inSession(snap(i * 0.1));
      expect(s.activeAlert, DrowsinessLevel.normal);
      expect(s.level, DrowsinessLevel.normal);
    }
  });

  test('single blink does not alert', () {
    final e = DrowsinessEngine();
    e.inSession(snap(0, closure: 300));
    expect(e.inSession(snap(0.1, closure: 400)).newAlert, isFalse);
  });

  test('perclos early requires persistence', () {
    final e = DrowsinessEngine();
    expect(e.inSession(snap(0, perclos: 0.18)).newAlert, isFalse);
    expect(e.inSession(snap(1, perclos: 0.18)).newAlert, isFalse);
    final s = e.inSession(snap(3.1, perclos: 0.18));
    expect(s.newAlert, isTrue);
    expect(s.activeAlert, DrowsinessLevel.early);
    expect(s.reasons, contains(DrowsinessReason.perclos));
  });

  test('transient perclos spike does not alert', () {
    final e = DrowsinessEngine();
    e.inSession(snap(0, perclos: 0.18));
    e.inSession(snap(1, perclos: 0.05));
    expect(e.inSession(snap(3.5, perclos: 0.18)).newAlert, isFalse);
  });

  test('a single ongoing 1-2 s closure raises no warning by itself', () {
    final e = DrowsinessEngine();
    expect(e.inSession(snap(0, closure: 1100)).activeAlert, DrowsinessLevel.normal);
    expect(e.inSession(snap(0.8, closure: 1900)).activeAlert, DrowsinessLevel.normal);
  });

  test('closure >= 2 s while moving (or motion unknown) is critical', () {
    for (final m in [MotionContext.moving, MotionContext.unknown]) {
      final e = DrowsinessEngine();
      final b = e.inSession(snap(0, closure: 2100), motion: m);
      expect(b.activeAlert, DrowsinessLevel.critical, reason: m.name);
      expect(b.reasons, contains(DrowsinessReason.prolongedClosure));
    }
  });

  test('closure >= 2 s while confirmed stationary is not an immediate alarm', () {
    final e = DrowsinessEngine();
    final b = e.inSession(snap(0, closure: 3000), motion: MotionContext.stationary);
    expect(b.activeAlert, DrowsinessLevel.normal);
  });

  test('repeated long closures raise the early (fatigue) warning, even when stationary', () {
    final e = DrowsinessEngine();
    final b = e.inSession(snap(0, longWin: 2), motion: MotionContext.stationary);
    expect(b.activeAlert, DrowsinessLevel.early);
    expect(b.reasons, contains(DrowsinessReason.repeatedClosures));
  });

  test('strong drowsiness evidence is critical even when stationary', () {
    final e = DrowsinessEngine();
    final b = e.inSession(snap(0, perclos: 0.35), motion: MotionContext.stationary);
    expect(b.activeAlert, DrowsinessLevel.critical);
  });

  test('critical escalates while unacknowledged and persists through tracking loss', () {
    final e = DrowsinessEngine();
    e.inSession(snap(0, closure: 2500));
    final lost = e.inSession(snap(5, tracking: TrackingStatus.noFace, perclos: null));
    expect(lost.activeAlert, DrowsinessLevel.critical);
    expect(lost.level, DrowsinessLevel.unavailable);
    final esc = e.inSession(snap(10.5, tracking: TrackingStatus.noFace, perclos: null));
    expect(esc.escalated, isTrue);
    expect(esc.escalationStage, 1);
  });

  test('acknowledged early warning respects cooldown', () {
    final e = DrowsinessEngine();
    e.inSession(snap(0, yawns: 3, perclos: 0.16));
    expect(e.state.activeAlert, DrowsinessLevel.early);
    e.acknowledge(snap(1).time);
    expect(e.state.activeAlert, DrowsinessLevel.normal);
    for (var s = 2.0; s < 100; s += 1) {
      expect(e.inSession(snap(s, yawns: 3)).newAlert, isFalse);
    }
    // First reading after the 180 s cooldown re-raises (condition persisted).
    expect(e.inSession(snap(185, yawns: 3)).newAlert, isTrue);
  });

  test('critical is not suppressed by early cooldown', () {
    final e = DrowsinessEngine();
    e.inSession(snap(0, yawns: 3, perclos: 0.16));
    e.acknowledge(snap(1).time);
    final s = e.inSession(snap(5, closure: 2200));
    expect(s.activeAlert, DrowsinessLevel.critical);
  });

  test('three combined early signals escalate to critical', () {
    final e = DrowsinessEngine();
    final s = e.inSession(snap(0, perclos: 0.16, yawns: 3, nods: 2));
    expect(s.activeAlert, DrowsinessLevel.critical);
    expect(s.reasons, contains(DrowsinessReason.combined));
  });

  test('tracking unavailable => level unavailable, no alert', () {
    final e = DrowsinessEngine();
    final s = e.inSession(snap(0, tracking: TrackingStatus.noFace, perclos: null, closure: 3000));
    expect(s.level, DrowsinessLevel.unavailable);
    expect(s.activeAlert, DrowsinessLevel.normal);
  });

  test('early alert auto-clears after sustained normal readings', () {
    final e = DrowsinessEngine();
    e.inSession(snap(0, longWin: 2));
    expect(e.state.activeAlert, DrowsinessLevel.early);
    e.inSession(snap(1));
    final s = e.inSession(snap(11.5));
    expect(s.activeAlert, DrowsinessLevel.normal);
  });
}
