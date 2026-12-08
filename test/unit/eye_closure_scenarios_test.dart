import 'package:flutter_test/flutter_test.dart';
import 'package:safedrive_ai/features/driver_monitoring/domain/attention_tracker.dart';
import 'package:safedrive_ai/features/driver_monitoring/domain/face_metrics.dart';
import 'package:safedrive_ai/features/drowsiness/domain/drowsiness_config.dart';
import 'package:safedrive_ai/features/drowsiness/domain/drowsiness_engine.dart';
import 'package:safedrive_ai/features/drowsiness/domain/motion_context.dart';

import 'test_helpers.dart';

/// End-to-end scenarios through AttentionTracker + DrowsinessEngine at the
/// camera's real processing rate (~12 fps). Frames are synthetic model output
/// (test-only); thresholds are the shipped defaults, unchanged.
const fps = 12;

FaceSample face(
  DateTime t, {
  double left = 0.95,
  double right = 0.95,
  double ear = 0.30,
  double quality = 0.9,
  double mar = 0.1,
  double pitch = 0,
  double yaw = 0,
  bool probAvailable = true,
}) =>
    FaceSample(
      time: t,
      facePresent: true,
      quality: quality,
      ear: ear,
      eyeOpenProbability: probAvailable ? (left + right) / 2 : null,
      leftEyeOpenProbability: probAvailable ? left : null,
      rightEyeOpenProbability: probAvailable ? right : null,
      mar: mar,
      pitch: pitch,
      yaw: yaw,
      roll: 0,
    );

/// ML Kit output observed for shut eyes: the classifier is confident the eyes
/// are closed, but the eye *contour* does not fully collapse (EAR ratio stays
/// ~0.7 of the open baseline).
FaceSample shutEyesContourLag(DateTime t) => face(t, left: 0.04, right: 0.06, ear: 0.21);

class Run {
  Run({this.motion = MotionContext.unknown, this.session = true})
      : tracker = AttentionTracker(),
        engine = DrowsinessEngine();
  MotionContext motion;

  /// Confirmed driving session (automatic or manual).
  bool session;
  final AttentionTracker tracker;
  final DrowsinessEngine engine;
  final levels = <DrowsinessLevel>[];
  final raised = <DrowsinessLevel>[];
  late AttentionSnapshot snap;
  late DrowsinessState state;
  double sec = 0;

  void play(double seconds, FaceSample Function(DateTime t) f) {
    final n = (seconds * fps).round();
    for (var i = 0; i < n; i++) {
      final t = t0.add(Duration(milliseconds: (sec * 1000).round()));
      snap = tracker.add(f(t));
      state = engine.update(snap, motion: motion, sessionActive: session);
      levels.add(state.level);
      if (state.newAlert) raised.add(state.activeAlert);
      sec += 1 / fps;
    }
  }
}

/// Natural blinking: 150 ms closures every 4 s.
FaceSample Function(DateTime) blinking(Run r) => (t) {
      final phase = (r.sec % 4.0);
      return phase < 0.15 ? face(t, left: 0.03, right: 0.03, ear: 0.08) : face(t);
    };

void main() {
  test('eyes open continuously: tracking ok, no alert', () {
    final r = Run()..play(90, (t) => face(t));
    expect(r.snap.tracking, TrackingStatus.ok);
    expect(r.raised, isEmpty);
    expect(r.state.level, DrowsinessLevel.normal);
  });

  test('natural blinking never raises an alert', () {
    final r = Run();
    r.play(120, blinking(r));
    expect(r.raised, isEmpty);
    expect(r.snap.blinksPerMinute, greaterThan(10));
  });

  test('repeated rapid blinking is not a critical alert', () {
    final r = Run()..play(30, (t) => face(t));
    // 10 quick blinks within 5 s (200 ms closed / 300 ms open).
    for (var i = 0; i < 10; i++) {
      r.play(0.2, (t) => face(t, left: 0.03, right: 0.03, ear: 0.08));
      r.play(0.3, (t) => face(t));
    }
    r.play(5, (t) => face(t));
    expect(r.raised.contains(DrowsinessLevel.critical), isFalse);
  });

  FaceSample closed(DateTime t) => face(t, left: 0.03, right: 0.03, ear: 0.06);

  test('a single 1 s eye closure is recorded but raises no warning', () {
    final r = Run()..play(30, (t) => face(t));
    r.play(1.2, closed);
    r.play(3, (t) => face(t));
    expect(r.raised, isEmpty);
    expect(r.snap.longClosuresInWindow, 1);
  });

  test('a single 1.5 s eye closure raises no warning and no orange-to-red jump', () {
    final r = Run()..play(30, (t) => face(t));
    r.play(1.6, closed);
    r.play(3, (t) => face(t));
    expect(r.raised, isEmpty);
  });

  test('two 1.2 s closures within 5 minutes => early (fatigue) warning', () {
    final r = Run()..play(30, (t) => face(t));
    r.play(1.3, closed);
    r.play(60, (t) => face(t));
    r.play(1.3, closed);
    r.play(1, (t) => face(t));
    expect(r.raised, [DrowsinessLevel.early]);
    expect(r.state.reasons, contains(DrowsinessReason.repeatedClosures));
  });

  test('two long closures 6 minutes apart are not repeated fatigue', () {
    final r = Run()..play(30, (t) => face(t));
    r.play(1.3, closed);
    r.play(360, blinking(r));
    r.play(1.3, closed);
    r.play(1, (t) => face(t));
    expect(r.raised, isEmpty);
  });

  for (final sec in [2.0, 3.0]) {
    test('eyes closed ${sec.toStringAsFixed(0)} s while moving => critical directly (no orange first)', () {
      final r = Run(motion: MotionContext.moving)..play(30, (t) => face(t));
      r.play(sec + 0.1, closed);
      expect(r.raised, [DrowsinessLevel.critical]);
    });
  }

  test('eyes closed 3 s with GPS unavailable (unknown) => critical (fail-safe)', () {
    final r = Run()..play(30, (t) => face(t));
    r.play(3.1, closed);
    expect(r.raised, [DrowsinessLevel.critical]);
  });

  test('eyes closed 3 s while confirmed stationary => no alarm, counted as evidence', () {
    final r = Run(motion: MotionContext.stationary)..play(30, (t) => face(t));
    r.play(3.1, closed);
    r.play(2, (t) => face(t));
    expect(r.raised, isEmpty);
    expect(r.snap.longClosuresInWindow, 1);
  });

  test('stationary: a second long closure soon after => early fatigue warning', () {
    final r = Run(motion: MotionContext.stationary)..play(30, (t) => face(t));
    r.play(3.1, closed);
    r.play(20, (t) => face(t));
    r.play(3.1, closed);
    r.play(1, (t) => face(t));
    expect(r.raised, [DrowsinessLevel.early]);
  });

  test('ROOT CAUSE: classifier says shut but contour lags => still detected as closure', () {
    final r = Run()..play(30, (t) => face(t));
    r.play(3.1, shutEyesContourLag);
    expect(r.snap.currentClosureMs, greaterThanOrEqualTo(2000));
    expect(r.raised, contains(DrowsinessLevel.critical));
  });

  test('eyes closed from the very first frame (no open-eye baseline) is detected', () {
    final r = Run()..play(3.1, shutEyesContourLag);
    expect(r.raised, contains(DrowsinessLevel.critical));
  });

  test('without classifier output, EAR against the baseline still detects closure', () {
    final r = Run()..play(30, (t) => face(t, probAvailable: false));
    r.play(2.2, (t) => face(t, ear: 0.05, probAvailable: false));
    expect(r.raised, contains(DrowsinessLevel.critical));
  });

  test('one eye closed (wink / occlusion) is not counted as eye closure', () {
    final r = Run()..play(30, (t) => face(t));
    r.play(3, (t) => face(t, left: 0.03, right: 0.95, ear: 0.18));
    expect(r.snap.currentClosureMs, 0);
    expect(r.raised, isEmpty);
  });

  test('face lost is never treated as eye closure', () {
    final r = Run()..play(30, (t) => face(t));
    r.play(5, FaceSample.noFace);
    expect(r.snap.tracking, TrackingStatus.noFace);
    expect(r.snap.currentClosureMs, 0);
    expect(r.state.level, DrowsinessLevel.unavailable);
    expect(r.raised, isEmpty);
  });

  test('poor tracking quality => explicit unavailable state, no alert', () {
    final r = Run()..play(30, (t) => face(t));
    r.play(5, (t) => face(t, quality: 0.2, left: 0.02, right: 0.02, ear: 0.05));
    expect(r.snap.tracking, TrackingStatus.lowQuality);
    expect(r.state.level, DrowsinessLevel.unavailable);
    expect(r.raised, isEmpty);
  });

  test('closure that starts while tracked, then face lost: no extrapolated critical', () {
    final r = Run()..play(30, (t) => face(t));
    r.play(0.5, (t) => face(t, left: 0.02, right: 0.02, ear: 0.05));
    r.play(4, FaceSample.noFace);
    expect(r.raised, isEmpty);
  });

  test('looking down for 3 s raises critical (head down)', () {
    final r = Run()..play(30, (t) => face(t));
    r.play(3, (t) => face(t, pitch: -25));
    expect(r.raised, contains(DrowsinessLevel.critical));
  });

  test('looking sideways for 4 s raises an early distraction alert', () {
    final r = Run()..play(30, (t) => face(t));
    r.play(4, (t) => face(t, yaw: 45));
    expect(r.raised, contains(DrowsinessLevel.early));
  });

  test('three yawns within the window raise an early alert', () {
    final r = Run()..play(30, (t) => face(t));
    for (var i = 0; i < 3; i++) {
      r.play(2, (t) => face(t, mar: 0.9));
      r.play(20, (t) => face(t));
    }
    expect(r.raised, contains(DrowsinessLevel.early));
  });

  group('driving-session gate', () {
    test('7: one isolated 3 s closure while parked, no session: no warning', () {
      final r = Run(session: false, motion: MotionContext.stationary)..play(30, (t) => face(t));
      r.play(3.1, closed);
      r.play(2, (t) => face(t));
      expect(r.raised, isEmpty);
      expect(r.state.gate, AlertGate.noSession);
    });

    test('4: GPS unknown and no session: long, repeated closures never alarm', () {
      final r = Run(session: false)..play(30, (t) => face(t));
      for (var i = 0; i < 5; i++) {
        r.play(3.1, closed);
        r.play(5, (t) => face(t));
      }
      expect(r.raised, isEmpty);
      expect(r.levels.where((l) => l == DrowsinessLevel.critical || l == DrowsinessLevel.early), isEmpty);
    });

    for (final sens in Sensitivity.values) {
      test('no sensitivity preset bypasses the gate (${sens.name})', () {
        final r = Run(session: false)..play(30, (t) => face(t));
        r.tracker.config = DrowsinessConfig.forSensitivity(sens);
        r.engine.config = DrowsinessConfig.forSensitivity(sens);
        r.play(4, closed);
        r.play(2, (t) => face(t, pitch: -30));
        r.play(4, (t) => face(t, pitch: -30));
        expect(r.raised, isEmpty);
      });
    }

    test('2: stationary inside a confirmed session (traffic light): documented policy', () {
      // One 3 s closure: no immediate alarm (vehicle confirmed stopped)...
      final r = Run(motion: MotionContext.stationary)..play(30, (t) => face(t));
      r.play(3.1, closed);
      r.play(2, (t) => face(t));
      expect(r.raised, isEmpty);
      // ...but it is fatigue evidence: a second one => early warning.
      r.play(1.5, closed);
      r.play(1, (t) => face(t));
      expect(r.raised, [DrowsinessLevel.early]);
    });

    test('5: GPS unknown inside a confirmed session: fail-safe critical', () {
      final r = Run(motion: MotionContext.unknown, session: true)..play(30, (t) => face(t));
      r.play(2.2, closed);
      expect(r.raised, [DrowsinessLevel.critical]);
    });

    test('6: natural blinking while driving never raises a critical warning', () {
      final r = Run(motion: MotionContext.moving);
      r.play(300, blinking(r));
      expect(r.raised, isEmpty);
    });

    test('8: repeated 1.3 s closures while driving => early warning (possible fatigue)', () {
      final r = Run(motion: MotionContext.moving)..play(30, (t) => face(t));
      r.play(1.3, closed);
      r.play(40, (t) => face(t));
      r.play(1.3, closed);
      r.play(1, (t) => face(t));
      expect(r.raised, [DrowsinessLevel.early]);
      expect(r.state.reasons, {DrowsinessReason.repeatedClosures});
    });

    test('session ending mid-alert clears the engine (no stale critical)', () {
      final r = Run(motion: MotionContext.moving)..play(30, (t) => face(t));
      r.play(2.2, closed);
      expect(r.state.activeAlert, DrowsinessLevel.critical);
      r.session = false;
      r.play(0.1, closed);
      expect(r.state.activeAlert, DrowsinessLevel.normal);
      r.session = true;
      r.play(1, (t) => face(t));
      expect(r.state.activeAlert, DrowsinessLevel.normal, reason: 'nothing carried over');
    });
  });
}

