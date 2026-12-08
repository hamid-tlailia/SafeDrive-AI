import 'package:flutter_test/flutter_test.dart';
import 'package:safedrive_ai/features/driving_detection/domain/driving_detector.dart';

import 'test_helpers.dart';

DateTime at(int s) => t0.add(Duration(seconds: s));

void main() {
  test('single fast reading does not start a trip', () {
    final d = DrivingDetector();
    d.onSpeed(20, 2, at(0));
    final s = d.tick(at(0));
    expect(s.state, DrivingState.candidate);
    expect(s.event, DrivingEvent.none);
  });

  test('vehicle activity + speed sustained starts a trip', () {
    final d = DrivingDetector();
    DrivingStatus? started;
    for (var i = 0; i <= 35; i++) {
      d.onActivity(ActivityType.inVehicle, 90, at(i));
      d.onSpeed(12, 1, at(i));
      final s = d.tick(at(i));
      if (s.event == DrivingEvent.started) started = s;
    }
    expect(started, isNotNull);
    expect(d.state, DrivingState.driving);
  });

  test('walking never starts a trip', () {
    final d = DrivingDetector();
    for (var i = 0; i <= 120; i++) {
      d.onActivity(ActivityType.onFoot, 95, at(i));
      d.onSpeed(1.4, 1, at(i));
      expect(d.tick(at(i)).event, DrivingEvent.none);
    }
    expect(d.state, DrivingState.idle);
  });

  test('speed-only detection needs longer persistence', () {
    final d = DrivingDetector();
    var startedAt = -1;
    for (var i = 0; i <= 60; i++) {
      d.onSpeed(15, 1, at(i)); // 54 km/h, no activity recognition
      if (d.tick(at(i)).event == DrivingEvent.started) startedAt = i;
    }
    expect(startedAt, greaterThanOrEqualTo(45));
  });

  test('inaccurate GPS speed is ignored', () {
    final d = DrivingDetector();
    for (var i = 0; i <= 60; i++) {
      d.onSpeed(20, 30, at(i));
      expect(d.tick(at(i)).event, DrivingEvent.none);
    }
  });

  test('traffic light stop does not end trip; long stop does', () {
    final d = DrivingDetector();
    for (var i = 0; i <= 35; i++) {
      d.onActivity(ActivityType.inVehicle, 90, at(i));
      d.onSpeed(15, 1, at(i));
      d.tick(at(i));
    }
    expect(d.state, DrivingState.driving);
    // 90 s stop at a light.
    for (var i = 36; i <= 126; i++) {
      d.onActivity(ActivityType.still, 80, at(i));
      d.onSpeed(0, 1, at(i));
      expect(d.tick(at(i)).event, DrivingEvent.none);
    }
    expect(d.state, DrivingState.stopping);
    for (var i = 127; i <= 140; i++) {
      d.onActivity(ActivityType.inVehicle, 90, at(i));
      d.onSpeed(12, 1, at(i));
      d.tick(at(i));
    }
    expect(d.state, DrivingState.driving);
    DrivingEvent last = DrivingEvent.none;
    for (var i = 141; i <= 600 && last != DrivingEvent.ended; i++) {
      d.onActivity(ActivityType.still, 90, at(i));
      d.onSpeed(0, 1, at(i));
      last = d.tick(at(i)).event;
    }
    expect(last, DrivingEvent.ended);
    expect(d.state, DrivingState.ended);
  });

  test('manual session never auto-ends', () {
    final d = DrivingDetector();
    expect(d.startManual(at(0)).event, DrivingEvent.started);
    for (var i = 1; i < 600; i++) {
      d.onSpeed(0, 1, at(i));
      expect(d.tick(at(i)).event, DrivingEvent.none);
    }
    expect(d.stopManual(at(600)).event, DrivingEvent.ended);
  });

  test('manual stop suppresses auto-restart until vehicle has stopped', () {
    final d = DrivingDetector();
    for (var i = 0; i <= 35; i++) {
      d.onActivity(ActivityType.inVehicle, 90, at(i));
      d.onSpeed(15, 1, at(i));
      d.tick(at(i));
    }
    expect(d.state, DrivingState.driving);
    d.stopManual(at(36));
    for (var i = 37; i <= 120; i++) {
      d.onActivity(ActivityType.inVehicle, 90, at(i));
      d.onSpeed(15, 1, at(i));
      expect(d.tick(at(i)).event, DrivingEvent.none);
    }
    // Parked for > 60 s, then a new drive starts normally.
    for (var i = 121; i <= 190; i++) {
      d.onActivity(ActivityType.still, 90, at(i));
      d.onSpeed(0, 1, at(i));
      d.tick(at(i));
    }
    expect(d.suppressed, isFalse);
    DrivingEvent ev = DrivingEvent.none;
    for (var i = 191; i <= 240 && ev == DrivingEvent.none; i++) {
      d.onActivity(ActivityType.inVehicle, 90, at(i));
      d.onSpeed(15, 1, at(i));
      ev = d.tick(at(i)).event;
    }
    expect(ev, DrivingEvent.started);
  });
}
