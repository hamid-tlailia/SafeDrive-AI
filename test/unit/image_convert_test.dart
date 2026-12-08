import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:safedrive_ai/features/driver_monitoring/data/image_convert.dart';

void main() {
  test('YUV_420_888 with row padding and interleaved chroma converts to packed NV21', () {
    const w = 4, h = 2, yStride = 6, uvStride = 8, px = 2;
    // Y rows: [1 2 3 4 _ _][5 6 7 8 _ _]
    final y = Uint8List.fromList([1, 2, 3, 4, 0, 0, 5, 6, 7, 8, 0, 0]);
    // Chroma 2x1, pixel stride 2 (semi-planar view): U at 0,2 ; V at 0,2
    final u = Uint8List.fromList([10, 0, 11, 0, 0, 0, 0, 0]);
    final v = Uint8List.fromList([20, 0, 21, 0, 0, 0, 0, 0]);
    final out = yuv420ToNv21(
        width: w, height: h, y: y, yRowStride: yStride, u: u, v: v, uvRowStride: uvStride, uvPixelStride: px)!;
    expect(out, [1, 2, 3, 4, 5, 6, 7, 8, 20, 10, 21, 11]);
    expect(out.length, w * h * 3 ~/ 2);
  });

  test('truncated planes are rejected instead of producing a corrupt frame', () {
    final r = yuv420ToNv21(
        width: 4, height: 2, y: Uint8List(5), yRowStride: 4, u: Uint8List(2), v: Uint8List(2), uvRowStride: 2, uvPixelStride: 1);
    expect(r, isNull);
  });

  test('rotation candidates start with the sensor orientation and cover all angles once', () {
    expect(rotationCandidates(270), [270, 90, 0, 180]);
    expect(rotationCandidates(90), [90, 270, 0, 180]);
    expect(rotationCandidates(0), [0, 180, 90, 270]);
  });
}
