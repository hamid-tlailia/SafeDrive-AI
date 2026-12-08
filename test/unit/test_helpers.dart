import 'package:safedrive_ai/features/driver_monitoring/domain/attention_tracker.dart';
import 'package:safedrive_ai/features/driver_monitoring/domain/face_metrics.dart';

final t0 = DateTime(2026, 1, 1, 8);

/// Feeds [seconds] of synthetic frames at [fps] produced by [frame].
/// Test-only simulation of model output.
AttentionSnapshot feed(AttentionTracker tr, double fromSec, double seconds,
    FaceSample Function(DateTime t, double sec) frame, {int fps = 10}) {
  late AttentionSnapshot s;
  final n = (seconds * fps).round();
  for (var i = 0; i < n; i++) {
    final sec = fromSec + i / fps;
    final t = t0.add(Duration(milliseconds: (sec * 1000).round()));
    s = tr.add(frame(t, sec));
  }
  return s;
}

FaceSample openFace(DateTime t, [double sec = 0]) => FaceSample(
    time: t, facePresent: true, quality: 0.9, ear: 0.3, eyeOpenProbability: 0.95, mar: 0.1, pitch: 0, yaw: 0, roll: 0);

FaceSample closedFace(DateTime t, [double sec = 0]) => FaceSample(
    time: t, facePresent: true, quality: 0.9, ear: 0.05, eyeOpenProbability: 0.02, mar: 0.1, pitch: 0, yaw: 0, roll: 0);
