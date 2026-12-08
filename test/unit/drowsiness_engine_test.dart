import 'package:flutter_test/flutter_test.dart';
import 'package:safedrive_ai/features/driver_monitoring/domain/attention_tracker.dart';
import 'package:safedrive_ai/features/drowsiness/domain/drowsiness_engine.dart';

import 'test_helpers.dart';

AttentionSnapshot snap(double sec,
        {double? perclos = 0.02,
        int closure = 0,
        int yawns = 0,
        int nods = 0,
        int headDown = 0,
        int away = 0,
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
    );

void main() {
  test('normal readings never alert', () {
    final e = DrowsinessEngine();
    for (var i = 0; i < 100; i++) {
      final s = e.update(snap(i * 0.1));
      expect(s.activeAlert, DrowsinessLevel.normal);
      expect(s.level, DrowsinessLevel.normal);
    }
  });

  test('single blink does not alert', () {
    final e = DrowsinessEngine();
    e.update(snap(0, closure: 300));
    expect(e.update(snap(0.1, closure: 400)).newAlert, isFalse);
  });

  test('perclos early requires persistence', () {
    final e = DrowsinessEngine();
    expect(e.update(snap(0, perclos: 0.18)).newAlert, isFalse);
    expect(e.update(snap(1, perclos: 0.18)).newAlert, isFalse);
    final s = e.update(snap(3.1, perclos: 0.18));
    expect(s.newAlert, isTrue);
    expect(s.activeAlert, DrowsinessLevel.early);
    expect(s.reasons, contains(DrowsinessReason.perclos));
  });

  test('transient perclos spike does not alert', () {
    final e = DrowsinessEngine();
    e.update(snap(0, perclos: 0.18));
    e.update(snap(1, perclos: 0.05));
    expect(e.update(snap(3.5, perclos: 0.18)).newAlert, isFalse);
  });

  test('long closure triggers early then critical', () {
    final e = DrowsinessEngine();
    final a = e.update(snap(0, closure: 1100));
    expect(a.activeAlert, DrowsinessLevel.early);
    final b = e.update(snap(1, closure: 2100));
    expect(b.activeAlert, DrowsinessLevel.critical);
    expect(b.newAlert, isTrue);
    expect(b.reasons, contains(DrowsinessReason.prolongedClosure));
  });

  test('critical escalates while unacknowledged and persists through tracking loss', () {
    final e = DrowsinessEngine();
    e.update(snap(0, closure: 2500));
    final lost = e.update(snap(5, tracking: TrackingStatus.noFace, perclos: null));
    expect(lost.activeAlert, DrowsinessLevel.critical);
    expect(lost.level, DrowsinessLevel.unavailable);
    final esc = e.update(snap(10.5, tracking: TrackingStatus.noFace, perclos: null));
    expect(esc.escalated, isTrue);
    expect(esc.escalationStage, 1);
  });

  test('acknowledged early warning respects cooldown', () {
    final e = DrowsinessEngine();
    e.update(snap(0, yawns: 3, perclos: 0.16));
    expect(e.state.activeAlert, DrowsinessLevel.early);
    e.acknowledge(snap(1).time);
    expect(e.state.activeAlert, DrowsinessLevel.normal);
    for (var s = 2.0; s < 100; s += 1) {
      expect(e.update(snap(s, yawns: 3)).newAlert, isFalse);
    }
    // First reading after the 180 s cooldown re-raises (condition persisted).
    expect(e.update(snap(185, yawns: 3)).newAlert, isTrue);
  });

  test('critical is not suppressed by early cooldown', () {
    final e = DrowsinessEngine();
    e.update(snap(0, yawns: 3, perclos: 0.16));
    e.acknowledge(snap(1).time);
    final s = e.update(snap(5, closure: 2200));
    expect(s.activeAlert, DrowsinessLevel.critical);
  });

  test('three combined early signals escalate to critical', () {
    final e = DrowsinessEngine();
    final s = e.update(snap(0, perclos: 0.16, yawns: 3, nods: 2));
    expect(s.activeAlert, DrowsinessLevel.critical);
    expect(s.reasons, contains(DrowsinessReason.combined));
  });

  test('tracking unavailable => level unavailable, no alert', () {
    final e = DrowsinessEngine();
    final s = e.update(snap(0, tracking: TrackingStatus.noFace, perclos: null, closure: 3000));
    expect(s.level, DrowsinessLevel.unavailable);
    expect(s.activeAlert, DrowsinessLevel.normal);
  });

  test('early alert auto-clears after sustained normal readings', () {
    final e = DrowsinessEngine();
    e.update(snap(0, closure: 1200));
    expect(e.state.activeAlert, DrowsinessLevel.early);
    e.update(snap(1));
    final s = e.update(snap(11.5));
    expect(s.activeAlert, DrowsinessLevel.normal);
  });
}
