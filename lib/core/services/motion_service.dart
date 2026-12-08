import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

import 'package:sensors_plus/sensors_plus.dart';

/// Accelerometer + gyroscope streams at ~50 Hz while a session is active.
class MotionService {
  StreamSubscription<AccelerometerEvent>? _acc;
  StreamSubscription<GyroscopeEvent>? _gyro;
  bool accelerometerAvailable = true;
  bool gyroscopeAvailable = true;
  DateTime? _lastAcc;

  final _window = Queue<double>();

  void Function(double x, double y, double z, DateTime t)? onAccel;
  void Function(double x, double y, double z, DateTime t)? onGyro;

  /// Std-dev of |a| over ~2 s window, a weak "vehicle vibration" signal.
  double get vibrationStdDev {
    if (_window.length < 10) return 0;
    final m = _window.reduce((a, b) => a + b) / _window.length;
    final v = _window.map((x) => (x - m) * (x - m)).reduce((a, b) => a + b) / _window.length;
    return math.sqrt(v);
  }

  /// Sensors are considered stalled if no sample arrived for 3 s.
  bool get stalled => _lastAcc != null && DateTime.now().difference(_lastAcc!).inSeconds > 3;

  void start() {
    _acc ??= accelerometerEventStream(samplingPeriod: SensorInterval.gameInterval).listen((e) {
      // Use wall-clock receipt time: plugin timestamps are uptime-based on
      // Android and cannot be compared with GPS timestamps.
      final now = DateTime.now();
      _lastAcc = now;
      _window.add(math.sqrt(e.x * e.x + e.y * e.y + e.z * e.z));
      while (_window.length > 100) {
        _window.removeFirst();
      }
      onAccel?.call(e.x, e.y, e.z, now);
    }, onError: (Object _) => accelerometerAvailable = false, cancelOnError: true);
    _gyro ??= gyroscopeEventStream(samplingPeriod: SensorInterval.gameInterval).listen(
      (e) => onGyro?.call(e.x, e.y, e.z, DateTime.now()),
      onError: (Object _) => gyroscopeAvailable = false,
      cancelOnError: true,
    );
  }

  Future<void> stop() async {
    await _acc?.cancel();
    await _gyro?.cancel();
    _acc = null;
    _gyro = null;
    _window.clear();
    _lastAcc = null;
  }
}
