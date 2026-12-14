import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/diagnostics/diag_log.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/routing/routes.dart';
import '../../../core/routing/app_scope.dart';
import '../../../core/services/permission_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/attention_chart.dart';
import '../../../shared/widgets/glow_widgets.dart';
import '../data/camera_face_analyzer.dart';
import '../../drowsiness/domain/motion_context.dart';
import '../domain/attention_tracker.dart';

class MonitoringScreen extends StatelessWidget {
  const MonitoringScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final sc = context.scope;
    final l = context.l10n;
    return Scaffold(
      body: GlowBackground(
        color: AppColors.blue,
        intensity: 0.18,
        child: SafeArea(
          child: ListenableBuilder(
            listenable: Listenable.merge([sc.session, sc.session.camera]),
            builder: (context, _) {
              final s = sc.session;
              final cam = s.camera;
              final a = s.attention;
              final tracking = cam.state == CameraState.running && a.isTracking;

              final (chipText, chipColor, chipIcon) = _chip(context, cam.state, a);

              final list = ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  ScreenHeader(
                    title: l.monTitle,
                    trailing: kDiagnosticsBuild
                        ? IconButton(
                            tooltip: 'Diagnostics',
                            icon: Icon(Icons.bug_report_rounded, color: AppColors.orange),
                            onPressed: () => Navigator.of(context).pushNamed(Routes.diagnostics),
                          )
                        // Static icon: an endless animation next to the camera
                        // preview kept the GPU busy for the whole trip.
                        : Icon(
                            Icons.monitor_heart_rounded,
                            color: tracking ? AppColors.cyan : AppColors.textFaint,
                            size: 28,
                          ),
                  ),
                  const SizedBox(height: 6),
                  AspectRatio(
                    aspectRatio: 0.92,
                    child: GlowCard(
                      padding: EdgeInsets.zero,
                      glow: tracking ? AppColors.green : null,
                      child: ClipRRect(borderRadius: BorderRadius.circular(18), child: _CameraArea()),
                    ),
                  ),
                  Transform.translate(
                    offset: const Offset(0, -22),
                    child: Center(
                      child: StatusChip(label: chipText, color: chipColor, icon: chipIcon),
                    ),
                  ),
                  if (cam.state == CameraState.running && !s.isSessionActive)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          Icon(Icons.notifications_paused_rounded, color: AppColors.textMuted, size: 18),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(l.monAlertsNeedTrip, style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
                          ),
                        ],
                      ),
                    ),
                  if (tracking && s.isSessionActive && s.alertState.motion == MotionContext.stationary)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          Icon(Icons.local_parking_rounded, color: AppColors.textMuted, size: 18),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              l.monStationaryPaused,
                              style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: StatTile(
                          icon: Icons.face_retouching_natural,
                          iconColor: AppColors.cyan,
                          label: l.monHeadPosition,
                          value: !tracking
                              ? '—'
                              : switch (a.headState) {
                                  HeadState.down => l.monHeadDown,
                                  HeadState.away => l.monHeadAway,
                                  HeadState.centered => l.monHeadStable,
                                  HeadState.unknown => '—',
                                },
                          valueColor: a.headState == HeadState.centered ? AppColors.cyan : AppColors.orange,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: StatTile(
                          icon: Icons.remove_red_eye_outlined,
                          iconColor: AppColors.cyan,
                          label: l.monBlinkRate,
                          value: tracking && a.blinksPerMinute != null
                              ? l.monPerMinute(a.blinksPerMinute!.round().toString())
                              : '—',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: StatTile(
                          icon: Icons.visibility_rounded,
                          iconColor: AppColors.cyan,
                          label: l.monEyeOpen,
                          value: tracking && a.openness != null ? '${(a.openness! * 100).round()}%' : '—',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  GlowCard(
                    padding: const EdgeInsets.fromLTRB(10, 12, 10, 8),
                    child: Column(
                      children: [
                        AttentionChart(
                          points: List.of(s.liveChart),
                          color: AppColors.green,
                          height: 80,
                          window: const Duration(seconds: 60),
                          emptyLabel: l.monCalibrating,
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _Mini(
                              label: l.monPerclos,
                              value: a.perclos == null ? '—' : '${(a.perclos! * 100).toStringAsFixed(0)}%',
                            ),
                            _Mini(label: l.monYawns, value: tracking ? '${a.yawnsInWindow}' : '—'),
                            _Mini(label: l.monNods, value: tracking ? '${a.nodsInWindow}' : '—'),
                            _Mini(
                              label: 'FPS',
                              value: cam.state == CameraState.running ? cam.fps.toStringAsFixed(0) : '—',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  GlowCard(
                    child: Row(
                      children: [
                        Icon(Icons.verified_user_rounded, color: AppColors.green, size: 30),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(l.monContinuous, style: const TextStyle(fontSize: 15, height: 1.3)),
                              const SizedBox(height: 4),
                              Text(l.monLocalOnly, style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              );
              return Column(
                children: [
                  Expanded(child: list),
                  PinnedActionBar(
                    child: (cam.state != CameraState.running && cam.state != CameraState.starting)
                        ? GlowButton(
                            label: l.startMonitoring,
                            color: AppColors.cyan,
                            colorEnd: AppColors.blue,
                            textColor: AppColors.bgDeep,
                            icon: Icons.videocam_rounded,
                            onPressed: () async {
                              await PermissionService().requestSessionPermissions();
                              if (!s.isSessionActive) await s.startManualSession();
                              await s.startMonitoring();
                            },
                          )
                        : GlowButton(
                            label: l.stopMonitoring,
                            color: AppColors.red,
                            filled: false,
                            icon: Icons.videocam_off_rounded,
                            onPressed: () => s.stopMonitoring(),
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  (String, Color, IconData) _chip(BuildContext context, CameraState cs, AttentionSnapshot a) {
    final l = context.l10n;
    if (cs != CameraState.running) return (l.monCameraOff, AppColors.textMuted, Icons.videocam_off_rounded);
    if (a.tracking == TrackingStatus.notStarted) return (l.monCalibrating, AppColors.cyan, Icons.hourglass_top_rounded);
    if (!a.isTracking) return (l.monTrackingUnavailable, AppColors.orange, Icons.error_outline_rounded);
    final sc = a.attentionScore;
    if (sc == null) return (l.monCalibrating, AppColors.cyan, Icons.hourglass_top_rounded);
    if (sc >= 75) return (l.monAttentionGood, AppColors.green, Icons.check_circle_rounded);
    if (sc >= 50) return (l.monAttentionModerate, AppColors.orange, Icons.warning_amber_rounded);
    return (l.monAttentionLow, AppColors.red, Icons.warning_rounded);
  }
}

class _Mini extends StatelessWidget {
  const _Mini({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        value,
        style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.cyan),
      ),
      Text(label, style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
    ],
  );
}

class _CameraArea extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final sc = context.scope;
    final l = context.l10n;
    final cam = sc.session.camera;
    final c = cam.controller;

    Widget message(IconData icon, String title, String hint, {Widget? action}) => Container(
      color: AppColors.bgDeep,
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 56, color: AppColors.textMuted),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            hint,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textMuted),
          ),
          if (action != null) ...[const SizedBox(height: 14), action],
        ],
      ),
    );

    switch (cam.state) {
      case CameraState.off:
        return message(Icons.videocam_off_rounded, l.monCameraOff, l.monCameraOffHint);
      case CameraState.starting:
        return Container(
          color: AppColors.bgDeep,
          child: const Center(child: CircularProgressIndicator()),
        );
      case CameraState.permissionDenied:
        return message(
          Icons.no_photography_rounded,
          l.monCameraPermission,
          '',
          action: TextButton(
            onPressed: () => PermissionService().openSystemSettings(),
            child: Text(l.monGrantPermission),
          ),
        );
      case CameraState.noCamera:
      case CameraState.error:
        return message(Icons.error_outline_rounded, l.monCameraError, cam.errorCode ?? '');
      case CameraState.running:
        if (c == null || !c.value.isInitialized) {
          return Container(color: AppColors.bgDeep);
        }
    }
    final a = sc.session.attention;
    final ok = a.isTracking;
    final noFace = a.tracking == TrackingStatus.noFace;
    return Stack(
      fit: StackFit.expand,
      children: [
        FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            // Preview size is landscape-oriented; swap for portrait.
            width: c.value.previewSize?.height ?? 480,
            height: c.value.previewSize?.width ?? 640,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CameraPreview(c),
                CustomPaint(
                  painter: _OverlayPainter(cam.overlay, mirror: cam.isFront, ok: ok),
                ),
              ],
            ),
          ),
        ),
        if (!ok && a.tracking != TrackingStatus.notStarted)
          Container(
            color: Colors.black.withValues(alpha: 0.45),
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(noFace ? Icons.face_retouching_off : Icons.light_mode_outlined, color: AppColors.orange, size: 44),
                const SizedBox(height: 8),
                Text(
                  noFace ? l.monNoFace : l.monLowQuality,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
                ),
                Text(
                  noFace ? l.monNoFaceHint : l.monLowQualityHint,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textMuted),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Draws the real ML Kit face box (as corner brackets) and contour points.
class _OverlayPainter extends CustomPainter {
  _OverlayPainter(this.o, {required this.mirror, required this.ok});
  final FaceOverlay? o;
  final bool mirror;
  final bool ok;

  @override
  void paint(Canvas canvas, Size s) {
    final ov = o;
    if (ov == null) return;
    double x(double v) => (mirror ? 1 - v : v) * s.width;
    final color = ok ? AppColors.green : AppColors.orange;
    final left = x(mirror ? ov.box.right : ov.box.left);
    final right = x(mirror ? ov.box.left : ov.box.right);
    final r = Rect.fromLTRB(left, ov.box.top * s.height, right, ov.box.bottom * s.height).inflate(18);
    final len = r.width * 0.18;
    final glow = Paint()
      ..color = color.withValues(alpha: 0.5)
      ..strokeWidth = 8
      ..style = PaintingStyle.stroke
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    final p = Paint()
      ..color = color
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final path = Path()
      ..moveTo(r.left, r.top + len)
      ..lineTo(r.left, r.top)
      ..lineTo(r.left + len, r.top)
      ..moveTo(r.right - len, r.top)
      ..lineTo(r.right, r.top)
      ..lineTo(r.right, r.top + len)
      ..moveTo(r.right, r.bottom - len)
      ..lineTo(r.right, r.bottom)
      ..lineTo(r.right - len, r.bottom)
      ..moveTo(r.left + len, r.bottom)
      ..lineTo(r.left, r.bottom)
      ..lineTo(r.left, r.bottom - len);
    canvas.drawPath(path, glow);
    canvas.drawPath(path, p);

    final dot = Paint()..color = Colors.white.withValues(alpha: 0.85);
    for (final pt in ov.points) {
      canvas.drawCircle(Offset(x(pt.x), pt.y * s.height), 1.8, dot);
    }
  }

  @override
  bool shouldRepaint(_OverlayPainter old) => true;
}
