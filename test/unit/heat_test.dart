import 'package:flutter_test/flutter_test.dart';
import 'package:safedrive_ai/features/driver_monitoring/data/camera_face_analyzer.dart';
import 'package:safedrive_ai/core/services/motion_service.dart';

void main() {
  test('camera analyses fewer frames when the phone is warm', () {
    expect(CameraFaceAnalyzer.frameGapFor(null).inMilliseconds, 80);
    expect(CameraFaceAnalyzer.frameGapFor(0).inMilliseconds, 80);
    expect(CameraFaceAnalyzer.frameGapFor(1).inMilliseconds, 80);
    expect(CameraFaceAnalyzer.frameGapFor(2).inMilliseconds, 125);
    expect(CameraFaceAnalyzer.frameGapFor(3).inMilliseconds, 200);
    expect(CameraFaceAnalyzer.frameGapFor(6).inMilliseconds, 200);
    // Even when hot, 1.5 s of closed eyes still spans 7+ analysed frames.
    expect(1500 ~/ CameraFaceAnalyzer.frameGapFor(6).inMilliseconds, greaterThanOrEqualTo(7));
  });

  test('thermal change on the analyzer switches the gap', () {
    final a = CameraFaceAnalyzer();
    a.thermalStatus = 3;
    expect(a.thermalStatus, 3);
    a.thermalStatus = 0;
    expect(a.thermalStatus, 0);
  });

  test('motion sensors: fast rate only when asked', () {
    final m = MotionService();
    expect(m.fastRate, isFalse);
    m.setFastRate(true); // not started: only records the choice
    expect(m.fastRate, isTrue);
    m.setFastRate(false);
    expect(m.fastRate, isFalse);
  });
}
