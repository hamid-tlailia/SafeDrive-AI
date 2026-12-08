import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../../settings/domain/app_settings.dart';
import '../domain/face_metrics.dart';

enum CameraState { off, starting, running, permissionDenied, noCamera, error }

/// Face geometry for the preview overlay, normalised to 0..1 in the upright
/// (rotated) image, not yet mirrored.
class FaceOverlay {
  const FaceOverlay({required this.box, required this.points});
  final Rect box;
  final List<P2> points;
}

/// Runs the camera and Google ML Kit face detection fully on-device.
/// Frames are processed in memory and discarded: nothing is saved or sent.
class CameraFaceAnalyzer extends ChangeNotifier {
  CameraController? _controller;
  FaceDetector? _detector;
  bool _busy = false;
  DateTime _lastProcessed = DateTime.fromMillisecondsSinceEpoch(0);
  int _rotationDeg = 0;
  CameraLensDirection _lens = CameraLensDirection.front;
  int _cameraCount = 0;

  CameraState state = CameraState.off;
  String? errorCode;
  FaceOverlay? overlay;
  double fps = 0;
  final _fpsWindow = <DateTime>[];

  /// Throttle: analyse at most ~12 frames per second to save battery/heat.
  static const _minFrameGap = Duration(milliseconds: 80);

  CameraController? get controller => _controller;
  bool get isFront => _lens == CameraLensDirection.front;
  int get cameraCount => _cameraCount;

  void Function(FaceSample sample)? onSample;

  Future<void> start(CameraLens lens) async {
    if (state == CameraState.running || state == CameraState.starting) return;
    state = CameraState.starting;
    errorCode = null;
    notifyListeners();
    try {
      final cams = await availableCameras();
      _cameraCount = cams.length;
      if (cams.isEmpty) {
        state = CameraState.noCamera;
        notifyListeners();
        return;
      }
      final want = lens == CameraLens.front ? CameraLensDirection.front : CameraLensDirection.back;
      final desc = cams.firstWhere((c) => c.lensDirection == want, orElse: () => cams.first);
      _lens = desc.lensDirection;
      // App is locked to portrait, so device rotation is 0.
      _rotationDeg = desc.sensorOrientation;

      _detector ??= FaceDetector(
        options: FaceDetectorOptions(
          enableClassification: true,
          enableContours: true,
          performanceMode: FaceDetectorMode.fast,
          minFaceSize: 0.15,
        ),
      );
      final c = CameraController(
        desc,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid ? ImageFormatGroup.nv21 : ImageFormatGroup.bgra8888,
      );
      _controller = c;
      await c.initialize();
      await c.startImageStream(_onFrame);
      state = CameraState.running;
    } on CameraException catch (e) {
      final denied = e.code.contains('Denied') || e.code.contains('denied') || e.code == 'CameraAccessDenied';
      state = denied ? CameraState.permissionDenied : CameraState.error;
      errorCode = e.code;
      await _disposeController();
    } on PlatformException catch (e) {
      state = CameraState.error;
      errorCode = e.code;
      await _disposeController();
    }
    notifyListeners();
  }

  Future<void> stop() async {
    await _disposeController();
    overlay = null;
    fps = 0;
    _fpsWindow.clear();
    state = CameraState.off;
    notifyListeners();
  }

  Future<void> _disposeController() async {
    final c = _controller;
    _controller = null;
    if (c == null) return;
    try {
      if (c.value.isStreamingImages) await c.stopImageStream();
    } catch (_) {}
    try {
      await c.dispose();
    } catch (_) {}
  }

  @override
  void dispose() {
    _disposeController();
    _detector?.close();
    super.dispose();
  }

  InputImage? _toInputImage(CameraImage img) {
    final rotation = InputImageRotationValue.fromRawValue(_rotationDeg);
    final format = InputImageFormatValue.fromRawValue(img.format.raw as int);
    if (rotation == null || format == null) return null;
    if (Platform.isAndroid && format != InputImageFormat.nv21) return null;
    if (Platform.isIOS && format != InputImageFormat.bgra8888) return null;
    if (img.planes.length != 1) return null;
    final plane = img.planes.first;
    return InputImage.fromBytes(
      bytes: plane.bytes,
      metadata: InputImageMetadata(
        size: Size(img.width.toDouble(), img.height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: plane.bytesPerRow,
      ),
    );
  }

  Future<void> _onFrame(CameraImage img) async {
    final now = DateTime.now();
    if (_busy || now.difference(_lastProcessed) < _minFrameGap) return;
    _busy = true;
    _lastProcessed = now;
    try {
      final input = _toInputImage(img);
      if (input == null) {
        state = CameraState.error;
        errorCode = 'unsupported_image_format';
        notifyListeners();
        return;
      }
      final faces = await _detector!.processImage(input);
      final rotated = _rotationDeg == 90 || _rotationDeg == 270;
      final w = (rotated ? img.height : img.width).toDouble();
      final h = (rotated ? img.width : img.height).toDouble();
      if (faces.isEmpty) overlay = null;
      final sample = faces.isEmpty ? FaceSample.noFace(now) : _toSample(_largest(faces), now, w, h);
      _trackFps(now);
      onSample?.call(sample);
      notifyListeners();
    } catch (_) {
      // A single failed frame is not fatal; tracking status will degrade
      // naturally if failures persist.
    } finally {
      _busy = false;
    }
  }

  void _trackFps(DateTime now) {
    _fpsWindow.add(now);
    _fpsWindow.removeWhere((t) => now.difference(t).inMilliseconds > 2000);
    fps = _fpsWindow.length / 2.0;
  }

  static Face _largest(List<Face> f) =>
      f.reduce((a, b) => a.boundingBox.width * a.boundingBox.height >= b.boundingBox.width * b.boundingBox.height ? a : b);

  static List<P2> _pts(Face f, FaceContourType t) =>
      f.contours[t]?.points.map((p) => P2(p.x.toDouble(), p.y.toDouble())).toList() ?? const [];

  FaceSample _toSample(Face f, DateTime now, double w, double h) {
    final le = eyeAspectRatio(_pts(f, FaceContourType.leftEye));
    final re = eyeAspectRatio(_pts(f, FaceContourType.rightEye));
    final ears = [le, re].whereType<double>().toList();
    final ear = ears.isEmpty ? null : ears.reduce((a, b) => a + b) / ears.length;
    final probs = [f.leftEyeOpenProbability, f.rightEyeOpenProbability].whereType<double>().toList();
    final prob = probs.isEmpty ? null : probs.reduce((a, b) => a + b) / probs.length;
    final mar = mouthAspectRatio(_pts(f, FaceContourType.upperLipBottom), _pts(f, FaceContourType.lowerLipTop));

    // Quality: face size, frontal pose and availability of eye data.
    final sizeRatio = f.boundingBox.width / w;
    final sizeQ = ((sizeRatio - 0.12) / (0.28 - 0.12)).clamp(0.0, 1.0);
    final yaw = (f.headEulerAngleY ?? 0).abs();
    final poseQ = (1 - math.max(0.0, yaw - 25) / 25).clamp(0.0, 1.0);
    final eyeQ = (ear != null || prob != null) ? 1.0 : 0.0;
    final quality = (0.2 + 0.8 * sizeQ) * poseQ * eyeQ;

    final pts = <P2>[
      ..._pts(f, FaceContourType.face),
      ..._pts(f, FaceContourType.leftEye),
      ..._pts(f, FaceContourType.rightEye),
      ..._pts(f, FaceContourType.noseBridge),
      ..._pts(f, FaceContourType.upperLipTop),
      ..._pts(f, FaceContourType.lowerLipBottom),
    ].map((p) => P2(p.x / w, p.y / h)).toList();
    final b = f.boundingBox;
    overlay = FaceOverlay(box: Rect.fromLTRB(b.left / w, b.top / h, b.right / w, b.bottom / h), points: pts);

    return FaceSample(
      time: now,
      facePresent: true,
      quality: quality,
      ear: ear,
      eyeOpenProbability: prob,
      mar: mar,
      pitch: f.headEulerAngleX,
      yaw: f.headEulerAngleY,
      roll: f.headEulerAngleZ,
    );
  }
}
