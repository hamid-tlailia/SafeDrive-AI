import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

import 'package:sensors_plus/sensors_plus.dart';

/// Accelerometer + gyroscope streams. ~50 Hz while a driving session is
/// active (crash detection needs it); ~16 Hz otherwise, which is enough to
/// sense vehicle vibration and uses less battery and heat.
class MotionService {
  bool _fast = false;
  bool get fastRate => _fast;
  StreamSubscription<AccelerometerEvent>? _acc;
  StreamSubscription<GyroscopeEvent>? _gyro;
  bool accelerometerAvailable = true;
  bool gyroscopeAvailable = true;
  DateTime? _lastAcc;

  final _window = Queue<double>();
  final _windowAt = Queue<DateTime>();

  void Function(double x, double y, double z, DateTime t)? onAccel;
  void Function(double x, double y, double z, DateTime t)? onGyro;

  /// Std-dev of |a| over ~2 s window, a weak "vehicle vibration" signal.
  double get vibrationStdDev {
    if (_window.length < _minSamples) return 0;
    final m = _window.reduce((a, b) => a + b) / _window.length;
    final v = _window.map((x) => (x - m) * (x - m)).reduce((a, b) => a + b) / _window.length;
    return math.sqrt(v);
  }

  /// Sensors are considered stalled if no sample arrived for 3 s.
  bool get stalled => _lastAcc != null && DateTime.now().difference(_lastAcc!).inSeconds > 3;

  /// Minimum samples for a vibration reading (fewer arrive at the slow rate).
  int get _minSamples => _fast ? 10 : 6;

  Duration get _interval => _fast ? SensorInterval.gameInterval : SensorInterval.uiInterval;

  /// Switches the sampling rate. Restarts running streams only when the rate
  /// actually changes.
  void setFastRate(bool fast) {
    if (_fast == fast) return;
    _fast = fast;
    if (_acc == null && _gyro == null) return;
    unawaited(_restart());
  }

  Future<void> _restart() async {
    await _acc?.cancel();
    await _gyro?.cancel();
    _acc = null;
    _gyro = null;
    start(fast: _fast);
  }

  void start({bool? fast}) {
    if (fast != null) _fast = fast;
    _acc ??= accelerometerEventStream(samplingPeriod: _interval).listen((e) {
      // Use wall-clock receipt time: plugin timestamps are uptime-based on
      // Android and cannot be compared with GPS timestamps.
      final now = DateTime.now();
      _lastAcc = now;
      _window.add(math.sqrt(e.x * e.x + e.y * e.y + e.z * e.z));
      _windowAt.add(now);
      // Keep ~2 s of samples whatever the rate.
      while (_windowAt.isNotEmpty && now.difference(_windowAt.first) > const Duration(seconds: 2)) {
        _windowAt.removeFirst();
        _window.removeFirst();
      }
      while (_window.length > 100) {
        _window.removeFirst();
        _windowAt.removeFirst();
      }
      onAccel?.call(e.x, e.y, e.z, now);
    }, onError: (Object _) => accelerometerAvailable = false, cancelOnError: true);
    _gyro ??= gyroscopeEventStream(samplingPeriod: _interval).listen(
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
    _windowAt.clear();
    _lastAcc = null;
  }
}
