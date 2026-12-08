import 'dart:typed_data';

/// Converts three YUV_420_888 planes (any row/pixel stride) to a tightly
/// packed NV21 buffer (Y plane followed by interleaved V/U). Returns null if
/// the planes are too small for the stated geometry (corrupt frame).
Uint8List? yuv420ToNv21({
  required int width,
  required int height,
  required Uint8List y,
  required int yRowStride,
  required Uint8List u,
  required Uint8List v,
  required int uvRowStride,
  required int uvPixelStride,
}) {
  if (width <= 0 || height <= 0 || width.isOdd || height.isOdd) return null;
  final cw = width ~/ 2, ch = height ~/ 2;
  if (y.length < (height - 1) * yRowStride + width) return null;
  final uvNeed = (ch - 1) * uvRowStride + (cw - 1) * uvPixelStride + 1;
  if (u.length < uvNeed || v.length < uvNeed) return null;

  final out = Uint8List(width * height + 2 * cw * ch);
  var o = 0;
  for (var r = 0; r < height; r++) {
    out.setRange(o, o + width, y, r * yRowStride);
    o += width;
  }
  for (var r = 0; r < ch; r++) {
    final base = r * uvRowStride;
    for (var c = 0; c < cw; c++) {
      final i = base + c * uvPixelStride;
      out[o++] = v[i];
      out[o++] = u[i];
    }
  }
  return out;
}

/// Rotation candidates to try when no face is ever found with the sensor
/// orientation: sensor first, then the opposite, then the remaining angles.
List<int> rotationCandidates(int sensorDeg) {
  final s = ((sensorDeg % 360) + 360) % 360;
  final out = <int>[];
  for (final r in [s, (s + 180) % 360, (360 - s) % 360, 0, 90, 180, 270]) {
    if (!out.contains(r)) out.add(r);
  }
  return out;
}
