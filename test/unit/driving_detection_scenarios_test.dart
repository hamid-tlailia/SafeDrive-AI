import 'package:flutter_test/flutter_test.dart';
import 'package:safedrive_ai/features/driving_detection/domain/driving_detector.dart';

import 'test_helpers.dart';

DateTime at(int s) => t0.add(Duration(seconds: s));

/// Feeds one reading per second; returns the seconds at which events fired.
class Sim {
  final d = DrivingDetector();
  int sec = 0;
  final started = <int>[];
  final ended = <int>[];
  late DrivingStatus last;

  void run(int seconds, {ActivityType? act, int conf = 90, double? kmh, double acc = 1, double vib = 0}) {
    for (var i = 0; i < seconds; i++, sec++) {
      if (act != null) d.onActivity(act, conf, at(sec));
      if (kmh != null) d.onSpeed(kmh / 3.6, acc, at(sec));
      d.onVibration(vib, at(sec));
      last = d.tick(at(sec));
      if (last.event == DrivingEvent.started) started.add(sec);
      if (last.event == DrivingEvent.ended) ended.add(sec);
      // A candidate is never presented as confirmed.
      if (last.state == DrivingState.candidate) {
        expect(last.progress, lessThan(1.0));
        expect(last.isDriving, isFalse);
      }
    }
  }

  void drive() => run(40, act: ActivityType.inVehicle, kmh: 50);
}

void main() {
  test('REGRESSION: IN_VEHICLE activity + strong vibration alone never starts a session', () {
    final s = Sim()..run(600, act: ActivityType.inVehicle, conf: 100, vib: 3.0);
    expect(s.started, isEmpty);
    expect(s.last.state, DrivingState.candidate);
    expect(s.last.evidence, DrivingEvidence.vehicleActivityOnly);
    expect(s.last.progress, 0);
  });

  test('sitting in a stationary car (vehicle activity, GPS 0 km/h): no session', () {
    final s = Sim()..run(600, act: ActivityType.inVehicle, kmh: 0);
    expect(s.started, isEmpty);
  });

  test('walking and running never start a session', () {
    final s = Sim()
      ..run(300, act: ActivityType.onFoot, kmh: 5)
      ..run(300, act: ActivityType.onFoot, kmh: 14);
    expect(s.started, isEmpty);
  });

  test('running fast with a noisy vehicle guess is blocked by recent foot activity', () {
    final s = Sim()..run(20, act: ActivityType.onFoot, kmh: 16);
    s.run(40, act: ActivityType.inVehicle, conf: 60, kmh: 18);
    // Foot block lasts 30 s after the last walking reading, then the vehicle
    // evidence needs a further 30 s: no start within the first 60 s.
    expect(s.started, isEmpty);
  });

  test('cycling at 25 km/h does not start a session', () {
    final s = Sim()..run(300, act: ActivityType.onBicycle, kmh: 25);
    expect(s.started, isEmpty);
  });

  test('inaccurate GPS cannot confirm driving', () {
    final s = Sim()..run(300, act: ActivityType.inVehicle, kmh: 60, acc: 8);
    expect(s.started, isEmpty);
  });

  test('vehicle activity + reliable speed confirms after 30 s; progress rises monotonically below 1', () {
    final s = Sim();
    final progress = <double>[];
    for (var i = 0; i < 40; i++) {
      s.run(1, act: ActivityType.inVehicle, kmh: 40);
      if (s.last.state == DrivingState.candidate) progress.add(s.last.progress);
    }
    expect(s.started, [30]);
    expect(progress.first, 0);
    expect(progress.last, greaterThan(0.9));
    expect(progress.last, lessThan(1));
    for (var i = 1; i < progress.length; i++) {
      expect(progress[i], greaterThanOrEqualTo(progress[i - 1]));
    }
  });

  test('a GPS gap longer than 10 s restarts verification', () {
    final s = Sim()..run(20, act: ActivityType.inVehicle, kmh: 40);
    s.run(6, act: ActivityType.inVehicle); // last reading stays fresh 5 s
    final held = s.last.progress;
    s.run(3, act: ActivityType.inVehicle); // stale, gap < 10 s: held, not advanced
    expect(s.last.progress, held);
    s.run(8, act: ActivityType.inVehicle); // gap now > 10 s: restart
    expect(s.last.progress, 0);
    expect(s.started, isEmpty);
    s.run(29, act: ActivityType.inVehicle, kmh: 40);
    expect(s.started, isEmpty);
    s.run(2, act: ActivityType.inVehicle, kmh: 40);
    expect(s.started, isNotEmpty);
  });

  test('traffic light and 10 min traffic jam keep the session (stopping, not ended)', () {
    final s = Sim()..drive();
    s.run(90, act: ActivityType.still, kmh: 0);
    expect(s.last.state, DrivingState.stopping);
    expect(s.last.isDriving, isTrue);
    s.run(20, act: ActivityType.inVehicle, kmh: 30);
    expect(s.last.state, DrivingState.driving);
    s.run(600, act: ActivityType.inVehicle, kmh: 2); // jam, vehicle activity
    expect(s.ended, isEmpty);
  });

  test('parking then walking away ends the session quickly', () {
    final s = Sim()..drive();
    s.run(30, act: ActivityType.still, kmh: 0);
    s.run(60, act: ActivityType.onFoot, kmh: 4);
    expect(s.ended, hasLength(1));
    expect(s.last.state, DrivingState.ended);
    s.run(70);
    expect(s.last.state, DrivingState.idle);
  });

  test('parked with the engine off (still, 0 km/h) ends after 5 min', () {
    final s = Sim()..drive();
    s.run(310, act: ActivityType.still, kmh: 0);
    expect(s.ended, hasLength(1));
  });

  test('tunnel: GPS lost while activity says in-vehicle keeps the session', () {
    final s = Sim()..drive();
    s.run(400, act: ActivityType.inVehicle);
    expect(s.ended, isEmpty);
    expect(s.last.isDriving, isTrue);
  });

  test('activity recognition temporarily silent while driving keeps the session', () {
    final s = Sim()..drive();
    s.run(300, kmh: 60);
    expect(s.ended, isEmpty);
    expect(s.last.state, DrivingState.driving);
  });

  test('GPS lost and no vehicle activity for 10 min ends the session', () {
    final s = Sim()..drive();
    s.run(590);
    expect(s.ended, isEmpty);
    s.run(120); // vehicle activity stale after 60 s + 600 s without GPS

    expect(s.ended, hasLength(1));
  });

  test('bus/taxi passenger: indistinguishable from driving (documented limit); manual stop suppresses restart', () {
    final s = Sim()..drive();
    expect(s.last.isDriving, isTrue); // the phone cannot know who drives
    s.d.stopManual(at(s.sec));
    s.run(300, act: ActivityType.inVehicle, kmh: 50);
    expect(s.started, hasLength(1));
  });

  test('vibration never affects confidence', () {
    final a = Sim()..run(5, act: ActivityType.inVehicle, kmh: 20, vib: 0);
    final b = Sim()..run(5, act: ActivityType.inVehicle, kmh: 20, vib: 5);
    expect(a.last.confidence, b.last.confidence);
  });
}
