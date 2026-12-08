import 'package:flutter_test/flutter_test.dart';
import 'package:safedrive_ai/features/driver_monitoring/domain/attention_tracker.dart';
import 'package:safedrive_ai/features/driver_monitoring/domain/face_metrics.dart';

import 'test_helpers.dart';

void main() {
  test('alert driver: tracking ok, low PERCLOS, high score', () {
    final tr = AttentionTracker();
    final s = feed(tr, 0, 60, openFace);
    expect(s.tracking, TrackingStatus.ok);
    expect(s.perclos, isNotNull);
    expect(s.perclos!, lessThan(0.01));
    expect(s.attentionScore, greaterThanOrEqualTo(95));
    expect(s.openness!, greaterThan(0.9));
  });

  test('PERCLOS is not reported before enough valid data exists', () {
    final tr = AttentionTracker();
    final s = feed(tr, 0, 10, openFace);
    expect(s.perclos, isNull);
    expect(s.attentionScore, isNull);
  });

  test('short closures are counted as blinks, not long closures', () {
    final tr = AttentionTracker();
    // Blink (0.2 s) every 4 s for 60 s => ~15 blinks/min.
    final s = feed(tr, 0, 60, (t, sec) => (sec % 4) < 0.2 ? closedFace(t) : openFace(t));
    expect(s.blinksPerMinute!, inInclusiveRange(13, 16));
    expect(s.longClosures, 0);
  });

  test('closure duration grows while eyes stay closed', () {
    final tr = AttentionTracker();
    feed(tr, 0, 30, openFace);
    final s = feed(tr, 30, 1.6, closedFace);
    expect(s.currentClosureMs, greaterThanOrEqualTo(1400));
  });

  test('no face => noFace status, no metrics invented', () {
    final tr = AttentionTracker();
    final s = feed(tr, 0, 5, (t, _) => FaceSample.noFace(t));
    expect(s.tracking, TrackingStatus.noFace);
    expect(s.openness, isNull);
    expect(s.attentionScore, isNull);
  });

  test('low quality face => lowQuality status', () {
    final tr = AttentionTracker();
    final s = feed(tr, 0, 5, (t, _) => FaceSample(time: t, facePresent: true, quality: 0.1));
    expect(s.tracking, TrackingStatus.lowQuality);
  });

  test('sustained mouth opening counts as yawn', () {
    final tr = AttentionTracker();
    feed(tr, 0, 10, openFace);
    feed(tr, 10, 2.5, (t, _) => FaceSample(
        time: t, facePresent: true, quality: 0.9, ear: 0.3, eyeOpenProbability: 0.9, mar: 0.8, pitch: 0, yaw: 0));
    final s = feed(tr, 12.5, 1, openFace);
    expect(s.yawnsInWindow, 1);
  });

  test('short mouth opening (talking) is not a yawn', () {
    final tr = AttentionTracker();
    feed(tr, 0, 10, openFace);
    feed(tr, 10, 0.5, (t, _) => FaceSample(
        time: t, facePresent: true, quality: 0.9, ear: 0.3, eyeOpenProbability: 0.9, mar: 0.8, pitch: 0, yaw: 0));
    final s = feed(tr, 10.5, 1, openFace);
    expect(s.yawnsInWindow, 0);
  });

  test('head drop and recovery counts as nod', () {
    final tr = AttentionTracker();
    feed(tr, 0, 10, openFace);
    feed(tr, 10, 0.8, (t, _) => FaceSample(
        time: t, facePresent: true, quality: 0.9, ear: 0.3, eyeOpenProbability: 0.9, mar: 0.1, pitch: -25, yaw: 0));
    final s = feed(tr, 10.8, 1, openFace);
    expect(s.nodsInWindow, 1);
  });
}
