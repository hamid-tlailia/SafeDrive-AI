import 'dart:async';

import 'package:flutter/foundation.dart';

/// Build-time switch for the developer diagnostics UI. Production builds
/// leave it false, so the diagnostics screen and its entry points are
/// compiled out. Build the diagnostic APK with:
///   flutter build apk --release --dart-define=SAFEDRIVE_DIAGNOSTICS=true
const bool kDiagnosticsBuild = bool.fromEnvironment('SAFEDRIVE_DIAGNOSTICS');

/// In-memory ring buffer of technical pipeline events (camera, ML Kit,
/// tracker, engine, alarm). Never contains images, names, phone numbers,
/// locations or message text — only states and numbers. Not persisted.
class DiagLog extends ChangeNotifier {
  DiagLog({this.capacity = 400});
  final int capacity;
  final List<String> _lines = [];
  final DateTime started = DateTime.now();

  List<String> get lines => List.unmodifiable(_lines);

  void add(String event) {
    final t = DateTime.now().difference(started);
    final s = (t.inMilliseconds / 1000).toStringAsFixed(2).padLeft(8);
    _lines.add('$s  $event');
    if (_lines.length > capacity) _lines.removeRange(0, _lines.length - capacity);
    // May be called during a widget build: notify asynchronously.
    if (!_pending) {
      _pending = true;
      scheduleMicrotask(() {
        _pending = false;
        notifyListeners();
      });
    }
  }

  bool _pending = false;

  void clear() {
    _lines.clear();
    notifyListeners();
  }
}

/// Process-wide diagnostic log (cheap when nobody listens).
final diagLog = DiagLog();

/// Which alert overlay the UI is actually showing (set by AlertHost when it
/// builds), so diagnostics can confirm delivery to the screen.
class UiAlertTrace {
  String shown = 'none';
  DateTime? changedAt;

  void report(String key) {
    if (key == shown) return;
    diagLog.add('ui: overlay $shown -> $key');
    shown = key;
    changedAt = DateTime.now();
  }
}

final uiAlertTrace = UiAlertTrace();
