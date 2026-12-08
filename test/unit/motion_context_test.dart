import 'package:flutter_test/flutter_test.dart';
import 'package:safedrive_ai/features/drowsiness/domain/motion_context.dart';

import 'test_helpers.dart';

DateTime at(double s) => t0.add(Duration(milliseconds: (s * 1000).round()));

void main() {
  test('no GPS => unknown (treated as moving by the engine)', () {
    expect(MotionContextEstimator().at(t0), MotionContext.unknown);
  });

  test('driving speed => moving, held briefly through a single slow reading', () {
    final m = MotionContextEstimator()..onSpeed(15, 0.5, at(0));
    expect(m.at(at(0)), MotionContext.moving);
    m.onSpeed(0.5, 0.5, at(1));
    expect(m.at(at(2)), MotionContext.moving);
  });

  test('stationary only after 8 s of reliable low speed', () {
    final m = MotionContextEstimator();
    for (var s = 0.0; s <= 7; s += 1) {
      m.onSpeed(0.2, 0.3, at(s));
    }
    expect(m.at(at(7)), MotionContext.moving); // not yet proven stopped
    m.onSpeed(0.2, 0.3, at(8.5));
    expect(m.at(at(8.5)), MotionContext.stationary);
  });

  test('inaccurate readings can never prove the car is stopped', () {
    final m = MotionContextEstimator();
    for (var s = 0.0; s <= 20; s += 1) {
      m.onSpeed(0, 5, at(s));
    }
    expect(m.at(at(20)), MotionContext.unknown);
  });

  test('stale GPS => unknown', () {
    final m = MotionContextEstimator();
    for (var s = 0.0; s <= 10; s += 1) {
      m.onSpeed(0, 0.3, at(s));
    }
    expect(m.at(at(10)), MotionContext.stationary);
    expect(m.at(at(25)), MotionContext.unknown);
  });

  test('pulling away from a stop => moving immediately', () {
    final m = MotionContextEstimator();
    for (var s = 0.0; s <= 10; s += 1) {
      m.onSpeed(0, 0.3, at(s));
    }
    m.onSpeed(4, 0.5, at(11));
    expect(m.at(at(11)), MotionContext.moving);
  });
}
