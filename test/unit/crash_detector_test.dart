import 'package:flutter_test/flutter_test.dart';
import 'package:safedrive_ai/features/crash_detection/domain/crash_detector.dart';

import 'test_helpers.dart';

DateTime ms(int m) => t0.add(Duration(milliseconds: m));

/// Simulated sensor trace (test-only).
CrashAssessment? run(CrashDetector d,
    {required double speedBefore,
    required double speedAfter,
    double peakG = 7,
    bool freefall = false,
    double rotation = 4}) {
  // 20 s of driving at speedBefore (m/s), 1g at 50 Hz.
  for (var i = 0; i < 1000; i++) {
    final t = ms(i * 20);
    d.onAccelerometer(0, 0, kG, t);
    if (i % 50 == 0) d.onSpeed(speedBefore, t);
  }
  var t = 20000;
  if (freefall) {
    for (var i = 0; i < 15; i++) {
      d.onAccelerometer(0, 0, 0.5, ms(t));
      t += 20;
    }
  }
  d.onAccelerometer(0, peakG * kG, 0, ms(t));
  d.onGyroscope(rotation, 0, 0, ms(t + 20));
  CrashAssessment? result;
  for (var i = 1; i <= 750 && result == null; i++) {
    final tt = ms(t + i * 20);
    d.onAccelerometer(0, 0, kG, tt);
    if (i % 50 == 0) d.onSpeed(speedAfter, tt);
    result = d.tick(tt);
  }
  return result;
}

void main() {
  test('high-speed impact followed by stop is confirmed', () {
    final r = run(CrashDetector(), speedBefore: 16.7, speedAfter: 0)!;
    expect(r.confirmed, isTrue);
    expect(r.confidence, greaterThan(0.6));
  });

  test('dropped phone (free-fall) is rejected', () {
    final r = run(CrashDetector(), speedBefore: 16.7, speedAfter: 0, freefall: true)!;
    expect(r.confirmed, isFalse);
    expect(r.rejectedReason, 'phone_drop');
  });

  test('pothole: vehicle keeps moving => rejected', () {
    final r = run(CrashDetector(), speedBefore: 16.7, speedAfter: 15)!;
    expect(r.rejectedReason, 'vehicle_kept_moving');
  });

  test('impact at walking/parking speed => rejected', () {
    final r = run(CrashDetector(), speedBefore: 2, speedAfter: 0)!;
    expect(r.rejectedReason, 'low_speed');
  });

  test('normal driving produces no candidate', () {
    final d = CrashDetector();
    for (var i = 0; i < 3000; i++) {
      final t = ms(i * 20);
      d.onAccelerometer(0.5, 0.3, kG + (i % 7) * 0.2, t);
      if (i % 50 == 0) d.onSpeed(20, t);
      expect(d.tick(t), isNull);
    }
    expect(d.phase, CrashPhase.idle);
  });
}
