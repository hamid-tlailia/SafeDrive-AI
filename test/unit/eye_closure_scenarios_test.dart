import 'package:flutter_test/flutter_test.dart';
import 'package:safedrive_ai/features/driver_monitoring/domain/attention_tracker.dart';
import 'package:safedrive_ai/features/driver_monitoring/domain/face_metrics.dart';
import 'package:safedrive_ai/features/drowsiness/domain/drowsiness_engine.dart';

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
  Run() : tracker = AttentionTracker(), engine = DrowsinessEngine();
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
      state = engine.update(snap);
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

  for (final c in [(1.0, DrowsinessLevel.early), (2.0, DrowsinessLevel.critical), (3.0, DrowsinessLevel.critical)]) {
    test('eyes closed ${c.$1.toStringAsFixed(0)} s => ${c.$2.name} alert', () {
      final r = Run()..play(30, (t) => face(t));
      r.play(c.$1 + 0.1, (t) => face(t, left: 0.03, right: 0.03, ear: 0.06));
      expect(r.raised, contains(c.$2));
    });
  }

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
}
