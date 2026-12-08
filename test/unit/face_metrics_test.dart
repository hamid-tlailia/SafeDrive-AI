import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:safedrive_ai/features/driver_monitoring/domain/face_metrics.dart';

/// Builds a 16-point elliptical eye contour with given width and height.
List<P2> eye(double w, double h) => List.generate(16, (i) {
      final a = math.pi * i / 8; // 0..2π, index 0 and 8 are corners
      return P2(w / 2 * math.cos(a), -h / 2 * math.sin(a));
    });

void main() {
  test('EAR is higher for an open eye than a closed eye', () {
    final open = eyeAspectRatio(eye(30, 12))!;
    final closed = eyeAspectRatio(eye(30, 2))!;
    expect(open, greaterThan(0.3));
    expect(closed, lessThan(0.08));
  });

  test('EAR rejects malformed contours', () {
    expect(eyeAspectRatio(const []), isNull);
    expect(eyeAspectRatio(List.filled(16, const P2(0, 0))), isNull);
  });

  test('MAR grows when mouth opens', () {
    List<P2> lip(double y) => List.generate(9, (i) => P2(i * 5.0, y));
    final closed = mouthAspectRatio(lip(0), lip(1))!;
    final open = mouthAspectRatio(lip(0), lip(30))!;
    expect(closed, lessThan(0.1));
    expect(open, greaterThan(0.6));
  });
}
