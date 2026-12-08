import 'dart:math' as math;

/// A 2D point in image coordinates. Kept independent from ML Kit types so the
/// maths can be unit-tested without the plugin.
class P2 {
  const P2(this.x, this.y);
  final double x;
  final double y;

  double dist(P2 o) => math.sqrt(math.pow(x - o.x, 2) + math.pow(y - o.y, 2));
}

/// Eye Aspect Ratio for a closed eye contour.
///
/// ML Kit returns 16 points per eye, going around the eyelid starting at one
/// corner. The opposite corner is at index n/2; vertical pairs are (k, n-k).
/// Returns null when the contour is unusable.
double? eyeAspectRatio(List<P2> contour) {
  final n = contour.length;
  if (n < 8 || n.isOdd) return null;
  final half = n ~/ 2;
  final width = contour[0].dist(contour[half]);
  if (width <= 1e-6) return null;
  // Use three evenly spaced vertical pairs (like the classic 6-point EAR).
  final ks = <int>[half ~/ 4 + 1, half ~/ 2, half - half ~/ 4 - 1];
  var sum = 0.0;
  for (final k in ks) {
    sum += contour[k].dist(contour[n - k]);
  }
  return sum / (ks.length * width);
}

/// Mouth Aspect Ratio: inner-lip opening divided by mouth width.
/// [upperLipBottom] and [lowerLipTop] are ML Kit inner-lip contours.
double? mouthAspectRatio(List<P2> upperLipBottom, List<P2> lowerLipTop) {
  if (upperLipBottom.length < 3 || lowerLipTop.length < 3) return null;
  final width = upperLipBottom.first.dist(upperLipBottom.last);
  if (width <= 1e-6) return null;
  final u = upperLipBottom[upperLipBottom.length ~/ 2];
  final l = lowerLipTop[lowerLipTop.length ~/ 2];
  return u.dist(l) / width;
}

/// One analysed camera frame. Every field is a real model output; nothing is
/// synthesised. [facePresent] false means no face was found in the frame.
class FaceSample {
  const FaceSample({
    required this.time,
    required this.facePresent,
    this.quality = 0,
    this.ear,
    this.eyeOpenProbability,
    this.leftEyeOpenProbability,
    this.rightEyeOpenProbability,
    this.leftEar,
    this.rightEar,
    this.mar,
    this.pitch,
    this.yaw,
    this.roll,
  });

  const FaceSample.noFace(this.time)
      : facePresent = false,
        quality = 0,
        ear = null,
        eyeOpenProbability = null,
        leftEyeOpenProbability = null,
        rightEyeOpenProbability = null,
        leftEar = null,
        rightEar = null,
        mar = null,
        pitch = null,
        yaw = null,
        roll = null;

  final DateTime time;
  final bool facePresent;

  /// 0..1 estimate of how trustworthy the measurement is (face size, pose,
  /// availability of contours).
  final double quality;

  /// Average EAR of both eyes, if contours were available.
  final double? ear;

  /// Average ML Kit eye-open probability of both eyes.
  final double? eyeOpenProbability;

  /// Per-eye ML Kit classifier output (subject's left/right), if available.
  final double? leftEyeOpenProbability;
  final double? rightEyeOpenProbability;

  /// Per-eye EAR from contours, if available (diagnostics).
  final double? leftEar;
  final double? rightEar;
  final double? mar;

  /// Head pitch in degrees (positive = looking up), yaw, roll.
  final double? pitch;
  final double? yaw;
  final double? roll;
}
