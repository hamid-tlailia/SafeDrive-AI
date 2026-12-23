import 'dart:async';
import 'dart:io' show Platform;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../../../core/diagnostics/diag_log.dart';
import '../../settings/domain/app_settings.dart';
import '../domain/face_metrics.dart';
import 'image_convert.dart';

enum CameraState { off, starting, running, permissionDenied, noCamera, error }

/// Face geometry for the preview overlay, normalised to 0..1 in the upright
/// (rotated) image, not yet mirrored.
class FaceOverlay {
  const FaceOverlay({required this.box, required this.points});
  final Rect box;
  final List<P2> points;
}

/// Measured runtime values of the camera → ML Kit stage. Real values only;
/// null means "not measured yet".
class CameraStats {
  int framesReceived = 0;
  int framesProcessed = 0;
  int framesWithFace = 0;
  int conversionFailures = 0;
  int detectorErrors = 0;
  int consecutiveErrors = 0;
  int consecutiveNoFace = 0;

  String? formatGroup;
  int? formatRaw;
  int? planeCount;
  int? width;
  int? height;
  int? bytes;
  int? sensorOrientation;
  int? rotationUsed;
  bool rotationLocked = false;
  int? lastLatencyMs;
  int? facesInLastFrame;
  double? faceWidthRatio;
  double? leftEyeOpen;
  double? rightEyeOpen;
  double? leftEar;
  double? rightEar;
  double? mar;
  double? yaw;
  double? pitch;
  double? roll;
  double? quality;
  String? lastError;
  DateTime? lastErrorAt;
  DateTime? lastFaceAt;
  String? previewSize;

  void reset() => this
    ..framesReceived = 0
    ..framesProcessed = 0
    ..framesWithFace = 0
    ..conversionFailures = 0
    ..detectorErrors = 0
    ..consecutiveErrors = 0
    ..consecutiveNoFace = 0
    ..formatGroup = null
    ..formatRaw = null
    ..planeCount = null
    ..width = null
    ..height = null
    ..bytes = null
    ..rotationUsed = null
    ..rotationLocked = false
    ..lastLatencyMs = null
    ..facesInLastFrame = null
    ..clearFace()
    ..lastError = null
    ..lastErrorAt = null
    ..lastFaceAt = null;

  void clearFace() {
    faceWidthRatio = leftEyeOpen = rightEyeOpen = leftEar = rightEar = mar = yaw = pitch = roll = quality = null;
  }
}

/// Runs the camera and Google ML Kit face detection fully on-device.
/// Frames are processed in memory and discarded: nothing is saved or sent.
class CameraFaceAnalyzer extends ChangeNotifier {
  CameraFaceAnalyzer({DiagLog? log}) : _log = log ?? diagLog;

  final DiagLog _log;
  CameraController? _controller;
  FaceDetector? _detector;
  bool _busy = false;
  DateTime _lastProcessed = DateTime.fromMillisecondsSinceEpoch(0);
  CameraLensDirection _lens = CameraLensDirection.front;
  int _cameraCount = 0;
  List<int> _rotations = const [0];
  int _rotationIdx = 0;
  bool _faceEverFound = false;

  CameraState state = CameraState.off;
  String? errorCode;
  FaceOverlay? overlay;
  double fps = 0;
  final _fpsWindow = <DateTime>[];
  final stats = CameraStats();

  /// Throttle: analyse at most ~12 frames per second to save battery/heat.
  /// Gap between analysed frames. ~12 fps normally; fewer when Android
  /// reports the phone is warm (face detection is the main heat source).
  /// Eye-closure needs ~1.5 s of evidence, so 5 fps still gives 7+ frames.
  static Duration frameGapFor(int? thermal) {
    if (thermal == null) return const Duration(milliseconds: 80);
    if (thermal >= 3) return const Duration(milliseconds: 200);
    if (thermal >= 2) return const Duration(milliseconds: 125);
    return const Duration(milliseconds: 80);
  }

  int? _thermal;
  Duration _minFrameGap = frameGapFor(null);

  /// Android thermal status 0..6 (null when unknown).
  int? get thermalStatus => _thermal;
  set thermalStatus(int? t) {
    if (t == _thermal) return;
    _thermal = t;
    final gap = frameGapFor(t);
    if (gap != _minFrameGap) {
      _minFrameGap = gap;
      _log.add('camera: thermal $t, analysing every ${gap.inMilliseconds} ms');
    }
  }

  /// ~3 s of consecutive failures at 12 fps before the camera is declared
  /// broken (a single bad frame is not).
  static const _maxConsecutiveErrors = 36;

  /// ~2 s without any face before trying the next rotation (only until the
  /// first face is found in this camera session).
  static const _rotationProbeFrames = 24;

  CameraController? get controller => _controller;
  bool get isFront => _lens == CameraLensDirection.front;
  int get cameraCount => _cameraCount;
  int get _rotationDeg => _rotations[_rotationIdx];

  void Function(FaceSample sample)? onSample;

  Future<void> start(CameraLens lens) async {
    if (state == CameraState.running || state == CameraState.starting) return;
    state = CameraState.starting;
    errorCode = null;
    stats.reset();
    _faceEverFound = false;
    _rotationIdx = 0;
    notifyListeners();
    try {
      final cams = await availableCameras();
      _cameraCount = cams.length;
      if (cams.isEmpty) {
        state = CameraState.noCamera;
        _log.add('camera: no camera available');
        notifyListeners();
        return;
      }
      final want = lens == CameraLens.front ? CameraLensDirection.front : CameraLensDirection.back;
      final desc = cams.firstWhere((c) => c.lensDirection == want, orElse: () => cams.first);
      _lens = desc.lensDirection;
      // App is locked to portrait, so the device rotation is 0 and the
      // frame rotation ML Kit needs equals the sensor orientation.
      stats.sensorOrientation = desc.sensorOrientation;
      _rotations = rotationCandidates(desc.sensorOrientation);
      stats.rotationUsed = _rotationDeg;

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
      final ps = c.value.previewSize;
      stats.previewSize = ps == null ? null : '${ps.width.toInt()}x${ps.height.toInt()}';
      await c.startImageStream(_onFrame);
      state = CameraState.running;
      _log.add('camera: started lens=${_lens.name} sensor=${desc.sensorOrientation} '
          'rotations=$_rotations preview=${stats.previewSize}');
    } on CameraException catch (e) {
      final denied = e.code.contains('Denied') || e.code.contains('denied') || e.code == 'CameraAccessDenied';
      state = denied ? CameraState.permissionDenied : CameraState.error;
      errorCode = e.code;
      _recordError('start CameraException ${e.code}: ${e.description}');
      await _disposeController();
    } on PlatformException catch (e) {
      state = CameraState.error;
      errorCode = e.code;
      _recordError('start PlatformException ${e.code}: ${e.message}');
      await _disposeController();
    } catch (e) {
      // Any other failure: report "camera unavailable" rather than letting
      // the error abort the session start that requested the camera.
      state = CameraState.error;
      errorCode = 'unexpected';
      _recordError('start error: $e');
      await _disposeController();
    }
    notifyListeners();
  }

  Future<void> stop() async {
    await _disposeController();
    overlay = null;
    fps = 0;
    _fpsWindow.clear();
    if (state != CameraState.off) _log.add('camera: stopped');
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

  void _recordError(String msg) {
    final m = msg.length > 240 ? msg.substring(0, 240) : msg;
    stats.lastError = m;
    stats.lastErrorAt = DateTime.now();
    _log.add('ERROR $m');
  }

  /// Returns the ML Kit input, or null with a reason recorded.
  InputImage? _toInputImage(CameraImage img) {
    final rotation = InputImageRotationValue.fromRawValue(_rotationDeg);
    final raw = img.format.raw;
    final rawInt = raw is int ? raw : null;
    stats
      ..formatGroup = img.format.group.name
      ..formatRaw = rawInt
      ..planeCount = img.planes.length
      ..width = img.width
      ..height = img.height
      ..bytes = img.planes.fold<int>(0, (a, p) => a + p.bytes.length);
    if (rotation == null) {
      _recordError('unsupported rotation $_rotationDeg');
      return null;
    }

    if (Platform.isIOS) {
      if (img.format.group != ImageFormatGroup.bgra8888 || img.planes.length != 1) {
        _recordError('unsupported iOS format ${img.format.group.name} planes=${img.planes.length}');
        return null;
      }
      final p = img.planes.first;
      return InputImage.fromBytes(
        bytes: p.bytes,
        metadata: InputImageMetadata(
          size: Size(img.width.toDouble(), img.height.toDouble()),
          rotation: rotation,
          format: InputImageFormat.bgra8888,
          bytesPerRow: p.bytesPerRow,
        ),
      );
    }

    Uint8List? nv21;
    if (img.planes.length == 1 &&
        (img.format.group == ImageFormatGroup.nv21 || rawInt == 17)) {
      nv21 = img.planes.first.bytes;
    } else if (img.planes.length == 3) {
      // Some devices/plugins deliver YUV_420_888 planes even when NV21 was
      // requested: repack instead of dropping the frame.
      final y = img.planes[0], u = img.planes[1], v = img.planes[2];
      nv21 = yuv420ToNv21(
        width: img.width,
        height: img.height,
        y: y.bytes,
        yRowStride: y.bytesPerRow,
        u: u.bytes,
        v: v.bytes,
        uvRowStride: u.bytesPerRow,
        uvPixelStride: u.bytesPerPixel ?? 1,
      );
    }
    final expected = img.width * img.height * 3 ~/ 2;
    if (nv21 == null || nv21.length < expected) {
      _recordError('cannot convert frame: group=${img.format.group.name} raw=$raw '
          'planes=${img.planes.length} ${img.width}x${img.height} bytes=${nv21?.length ?? stats.bytes} need=$expected');
      return null;
    }
    return InputImage.fromBytes(
      bytes: nv21,
      metadata: InputImageMetadata(
        size: Size(img.width.toDouble(), img.height.toDouble()),
        rotation: rotation,
        format: InputImageFormat.nv21,
        bytesPerRow: img.width,
      ),
    );
  }

  Future<void> _onFrame(CameraImage img) async {
    stats.framesReceived++;
    final now = DateTime.now();
    if (_busy || now.difference(_lastProcessed) < _minFrameGap) return;
    if (state != CameraState.running && state != CameraState.starting) return;
    _busy = true;
    _lastProcessed = now;
    final sw = Stopwatch()..start();
    try {
      final input = _toInputImage(img);
      if (input == null) {
        stats.conversionFailures++;
        _onFrameError();
        return;
      }
      final faces = await _detector!.processImage(input);
      stats
        ..lastLatencyMs = sw.elapsedMilliseconds
        ..framesProcessed += 1
        ..facesInLastFrame = faces.length
        ..consecutiveErrors = 0;
      final rotated = _rotationDeg == 90 || _rotationDeg == 270;
      final w = (rotated ? img.height : img.width).toDouble();
      final h = (rotated ? img.width : img.height).toDouble();
      final FaceSample sample;
      if (faces.isEmpty) {
        overlay = null;
        stats
          ..consecutiveNoFace += 1
          ..clearFace();
        sample = FaceSample.noFace(now);
        _maybeProbeRotation();
      } else {
        if (!_faceEverFound) {
          _faceEverFound = true;
          stats.rotationLocked = true;
          _log.add('mlkit: first face found, rotation $_rotationDeg locked');
        }
        if (stats.consecutiveNoFace >= 12) _log.add('mlkit: face reacquired after ${stats.consecutiveNoFace} frames');
        stats
          ..consecutiveNoFace = 0
          ..framesWithFace += 1
          ..lastFaceAt = now;
        sample = _toSample(_largest(faces), now, w, h);
      }
      if (faces.isEmpty && stats.consecutiveNoFace == 12) _log.add('mlkit: face lost (12 frames)');
      _trackFps(now);
      onSample?.call(sample);
      notifyListeners();
    } catch (e) {
      stats.detectorErrors++;
      _recordError('process ${e.runtimeType}: ${e is PlatformException ? '${e.code} ${e.message}' : e}');
      _onFrameError();
    } finally {
      _busy = false;
    }
  }

  void _onFrameError() {
    stats.consecutiveErrors++;
    if (stats.consecutiveErrors >= _maxConsecutiveErrors && state == CameraState.running) {
      state = CameraState.error;
      errorCode = 'frame_processing_failed';
      _log.add('camera: $_maxConsecutiveErrors consecutive frame failures, stopping analysis');
      final c = _controller;
      if (c != null && c.value.isStreamingImages) unawaited(c.stopImageStream().catchError((_) {}));
    }
    notifyListeners();
  }

  void _maybeProbeRotation() {
    if (_faceEverFound || _rotations.length < 2) return;
    if (stats.consecutiveNoFace % _rotationProbeFrames != 0) return;
    _rotationIdx = (_rotationIdx + 1) % _rotations.length;
    stats.rotationUsed = _rotationDeg;
    _log.add('mlkit: no face for $_rotationProbeFrames frames, trying rotation $_rotationDeg');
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
    final sample = faceSampleFrom(
      time: now,
      imageWidth: w,
      faceWidth: f.boundingBox.width,
      leftEye: _pts(f, FaceContourType.leftEye),
      rightEye: _pts(f, FaceContourType.rightEye),
      upperLipBottom: _pts(f, FaceContourType.upperLipBottom),
      lowerLipTop: _pts(f, FaceContourType.lowerLipTop),
      leftEyeOpen: f.leftEyeOpenProbability,
      rightEyeOpen: f.rightEyeOpenProbability,
      pitch: f.headEulerAngleX,
      yaw: f.headEulerAngleY,
      roll: f.headEulerAngleZ,
    );
    final le = sample.leftEar, re = sample.rightEar, mar = sample.mar, quality = sample.quality;
    final lp = f.leftEyeOpenProbability, rp = f.rightEyeOpenProbability;
    final sizeRatio = f.boundingBox.width / w;

    stats
      ..faceWidthRatio = sizeRatio
      ..leftEyeOpen = lp
      ..rightEyeOpen = rp
      ..leftEar = le
      ..rightEar = re
      ..mar = mar
      ..yaw = f.headEulerAngleY
      ..pitch = f.headEulerAngleX
      ..roll = f.headEulerAngleZ
      ..quality = quality;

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

    return sample;
  }
}

/// One face measurement from raw detector values. Shared by the in-app
/// camera and the background camera (native, no preview), so the same
/// rules apply in both. Coordinates are in pixels of the upright image.
FaceSample faceSampleFrom({
  required DateTime time,
  required double imageWidth,
  required double faceWidth,
  required List<P2> leftEye,
  required List<P2> rightEye,
  required List<P2> upperLipBottom,
  required List<P2> lowerLipTop,
  double? leftEyeOpen,
  double? rightEyeOpen,
  double? pitch,
  double? yaw,
  double? roll,
}) {
  final le = eyeAspectRatio(leftEye);
  final re = eyeAspectRatio(rightEye);
  final ears = [le, re].whereType<double>().toList();
  final ear = ears.isEmpty ? null : ears.reduce((a, b) => a + b) / ears.length;
  final probs = [leftEyeOpen, rightEyeOpen].whereType<double>().toList();
  final prob = probs.isEmpty ? null : probs.reduce((a, b) => a + b) / probs.length;
  final mar = mouthAspectRatio(upperLipBottom, lowerLipTop);

  // Detection quality: face size and availability of eye data. Head pose is
  // NOT penalised here: looking away is itself a signal; the tracker decides
  // when the eyes are measurable.
  final sizeRatio = imageWidth <= 0 ? 0.0 : faceWidth / imageWidth;
  final sizeQ = ((sizeRatio - 0.12) / (0.28 - 0.12)).clamp(0.0, 1.0);
  final eyeQ = (ear != null || prob != null) ? 1.0 : 0.0;
  final quality = (0.2 + 0.8 * sizeQ) * eyeQ;

  return FaceSample(
    time: time,
    facePresent: true,
    quality: quality,
    ear: ear,
    eyeOpenProbability: prob,
    leftEyeOpenProbability: leftEyeOpen,
    rightEyeOpenProbability: rightEyeOpen,
    leftEar: le,
    rightEar: re,
    mar: mar,
    pitch: pitch,
    yaw: yaw,
    roll: roll,
  );
}

List<P2> _pairs(Object? flat) {
  if (flat is! List) return const [];
  final out = <P2>[];
  for (var i = 0; i + 1 < flat.length; i += 2) {
    final x = flat[i], y = flat[i + 1];
    if (x is num && y is num) out.add(P2(x.toDouble(), y.toDouble()));
  }
  return out;
}

double? _num(Object? v) => v is num ? v.toDouble() : null;

/// Face sample from one background-camera event (see BackgroundFaceCamera.kt).
/// Returns null for malformed events or detector errors.
FaceSample? faceSampleFromEvent(Map<Object?, Object?> e) {
  final t = e['time'];
  if (t is! int) return null;
  final time = DateTime.fromMillisecondsSinceEpoch(t);
  if (e['error'] == true) return null;
  if (e['face'] != true) return FaceSample.noFace(time);
  final w = _num(e['w']);
  final boxW = _num(e['boxW']);
  if (w == null || boxW == null) return null;
  return faceSampleFrom(
    time: time,
    imageWidth: w,
    faceWidth: boxW,
    leftEye: _pairs(e['leftEye']),
    rightEye: _pairs(e['rightEye']),
    upperLipBottom: _pairs(e['upperLipBottom']),
    lowerLipTop: _pairs(e['lowerLipTop']),
    leftEyeOpen: _num(e['lp']),
    rightEyeOpen: _num(e['rp']),
    pitch: _num(e['pitch']),
    yaw: _num(e['yaw']),
    roll: _num(e['roll']),
  );
}
