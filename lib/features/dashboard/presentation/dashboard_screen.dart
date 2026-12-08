import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/routing/app_scope.dart';
import '../../../core/routing/routes.dart';
import '../../../core/services/permission_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/glow_widgets.dart';
import '../../../shared/widgets/illustrations.dart';
import '../../driver_monitoring/data/camera_face_analyzer.dart';
import '../../driver_monitoring/domain/attention_tracker.dart';
import '../../drowsiness/domain/drowsiness_engine.dart';
import '../../driving_detection/domain/driving_detector.dart';
import '../../emergency/domain/emergency_models.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key, required this.onOpenSettings});
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final sc = context.scope;
    return ListenableBuilder(
      listenable: Listenable.merge([sc.session, sc.app, sc.session.camera]),
      builder: (context, _) {
        final l = context.l10n;
        final s = sc.session;
        final active = s.isSessionActive;
        final cam = s.camera.state;
        final tracking = s.attention.tracking;
        final alert = s.alertState.activeAlert;

        // Ring colour/status reflect real state only. Verification progress
        // and evidence strength are shown separately; a candidate is never
        // presented as confirmed driving.
        final ds = s.drivingStatus;
        Color ring = AppColors.textFaint;
        String title = l.drvIdle;
        String subtitle = s.settings.autoDetectDriving ? l.dashWaitingDrive : l.autoDetectOff;
        String monitoringSubtitle() => switch (cam) {
              CameraState.running => switch (tracking) {
                  TrackingStatus.ok => l.dashSafeDriving,
                  TrackingStatus.notStarted => l.monCalibrating,
                  _ => l.monTrackingUnavailable,
                },
              CameraState.starting => l.monCamStarting,
              CameraState.error || CameraState.noCamera || CameraState.permissionDenied => l.monCameraError,
              _ => l.monCameraOff,
            };
        switch (ds.state) {
          case DrivingState.idle:
            break;
          case DrivingState.ended:
            title = l.drvEnded;
          case DrivingState.candidate:
            ring = AppColors.blue;
            title = l.drvVerifying;
            subtitle = switch (ds.evidence) {
              DrivingEvidence.vehicleActivityOnly => l.drvWaitingSpeed,
              DrivingEvidence.blockedByFootOrBike => l.drvBlockedFoot,
              _ => '${l.drvProgress('${(ds.progress * 100).floor().clamp(0, 99)}')}\n'
                  '${ds.confidence >= 0.75 ? l.drvEvidenceHigh : ds.confidence >= 0.4 ? l.drvEvidenceMedium : l.drvEvidenceLow}',
            };
          case DrivingState.stopping:
            ring = AppColors.blue;
            title = l.drvStopped;
            subtitle = alert != DrowsinessLevel.normal ? l.dashAttentionLow : l.drvSessionContinues;
            if (alert == DrowsinessLevel.critical) ring = AppColors.red;
            if (alert == DrowsinessLevel.early) ring = AppColors.orange;
          case DrivingState.driving:
            title = ds.manual ? l.drvManual : l.drvConfirmed;
            if (alert == DrowsinessLevel.critical) {
              ring = AppColors.red;
              subtitle = l.dashAttentionLow;
            } else if (alert == DrowsinessLevel.early) {
              ring = AppColors.orange;
              subtitle = l.dashAttentionLow;
            } else if (cam == CameraState.running && tracking == TrackingStatus.ok) {
              ring = AppColors.turquoise;
              subtitle = l.dashSafeDriving;
            } else {
              ring = AppColors.cyan;
              subtitle = monitoringSubtitle();
            }
        }

        final hasContacts = sc.app.contacts.isNotEmpty;
        final gps = s.gpsAvailable && s.location.hasFix;
        // Monitoring tile: camera and tracking state, and whether alerts are
        // live (only during a confirmed session).
        final monValue = switch (cam) {
          CameraState.running => switch (tracking) {
              TrackingStatus.ok => active ? l.tileMonitoringActive : l.tileFaceNoTrip,
              TrackingStatus.notStarted => l.monCamActive,
              TrackingStatus.lowQuality => l.monTrackingUnavailable,
              TrackingStatus.noFace => l.tileMonitoringNoFace,
            },
          CameraState.starting => l.monCamStarting,
          CameraState.error || CameraState.noCamera || CameraState.permissionDenied => l.monCameraError,
          _ => l.tileMonitoringOff,
        };
        final monColor = cam == CameraState.running
            ? (tracking == TrackingStatus.ok ? (active ? AppColors.green : AppColors.cyan) : AppColors.orange)
            : (cam == CameraState.error ? AppColors.red : AppColors.textFaint);

        return LayoutBuilder(
          builder: (context, c) {
            final heroH = (c.maxHeight * 0.50).clamp(330.0, 470.0);
            final scroll = SingleChildScrollView(
              child: Column(
                children: [
                  // Header and ring are laid out in sequence (never overlapping);
                  // the hero keeps at least its design height on short screens.
                  ConstrainedBox(
                    constraints: BoxConstraints(minHeight: heroH + 70),
                    child: Stack(
                      children: [
                        Positioned(
                          left: 0,
                          right: 0,
                          top: 0,
                          height: heroH,
                          child: ShaderMask(
                            shaderCallback: (r) => const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Colors.white, Colors.white, Colors.transparent],
                              stops: [0, 0.75, 1],
                            ).createShader(r),
                            blendMode: BlendMode.dstIn,
                            child: const RoadScene(),
                          ),
                        ),
                        SafeArea(
                          bottom: false,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(minHeight: heroH + 70 - MediaQuery.paddingOf(context).top),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  children: [
                                    Align(
                                      alignment: AlignmentDirectional.topStart,
                                      child: IconButton(
                                        tooltip: l.settingsTitle,
                                        onPressed: onOpenSettings,
                                        icon: const Icon(Icons.settings_rounded, color: _onHeroAccent, size: 30),
                                      ),
                                    ),
                                    const ShieldLogo(size: 92),
                                    const SizedBox(height: 8),
                                    Text.rich(
                                      TextSpan(
                                        children: [
                                          TextSpan(text: 'SafeDrive '),
                                          TextSpan(
                                            text: 'AI',
                                            style: TextStyle(color: _onHeroAccent),
                                          ),
                                        ],
                                      ),
                                      textDirection: TextDirection.ltr,
                                      style: const TextStyle(
                                        fontSize: 30,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.3,
                                        color: _onHero,
                                        shadows: _heroShadow,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      l.tagline,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w600,
                                        height: 1.35,
                                        color: _onHero,
                                        shadows: _heroShadow,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                Center(
                                  child: GestureDetector(
                                    onTap: () => Navigator.of(context).pushNamed(Routes.monitoring),
                                    child: Semantics(
                                      button: true,
                                      label: '$title. $subtitle',
                                      child: Pulse(
                                        enabled: active && alert == DrowsinessLevel.normal,
                                        min: 0.97,
                                        period: 2200,
                                        child: NeonRing(
                                          size: 196,
                                          color: ring,
                                          stroke: 7,
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              // While verifying, the two-line progress text
                                              // needs the room: no icon.
                                              if (ds.state != DrivingState.candidate) ...[
                                                Icon(
                                                  Icons.directions_car_rounded,
                                                  size: 40,
                                                  color: Colors.white.withValues(alpha: 0.95),
                                                ),
                                                const SizedBox(height: 4),
                                              ],
                                              Padding(
                                                padding: const EdgeInsets.symmetric(horizontal: 18),
                                                child: Text(
                                                  title,
                                                  textAlign: TextAlign.center,
                                                  maxLines: 2,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, height: 1.15),
                                                ),
                                              ),
                                              Padding(
                                                padding: const EdgeInsets.symmetric(horizontal: 20),
                                                child: Text(
                                                  subtitle,
                                                  textAlign: TextAlign.center,
                                                  maxLines: 2,
                                                  style: TextStyle(
                                                    fontSize: 14,
                                                    height: 1.25,
                                                    fontWeight: FontWeight.w600,
                                                    color: ring,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                    child: Column(
                      children: [
                        if (s.device.isHot)
                          _Banner(text: l.thermalWarning, color: AppColors.orange, icon: Icons.thermostat_rounded),
                        if (s.device.isLowBattery)
                          _Banner(text: l.batteryLow, color: AppColors.orange, icon: Icons.battery_alert_rounded),
                        if (active && !gps)
                          _Banner(text: l.gpsUnavailable, color: AppColors.amber, icon: Icons.location_off_rounded),
                        Row(
                          children: [
                            Expanded(
                              child: StatTile(
                                icon: Icons.sos,
                                iconWidget: const _SosBadge(),
                                label: l.tileSos,
                                value: hasContacts ? l.tileSosReady : l.tileSosNoContacts,
                                valueColor: hasContacts ? AppColors.red : AppColors.textMuted,
                                onTap: () => _confirmSos(context),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: StatTile(
                                icon: Icons.location_on_rounded,
                                iconColor: AppColors.blue,
                                label: l.tileLocation,
                                value: gps ? l.tileLocationFixed : l.tileLocationUnavailable,
                                valueColor: gps ? AppColors.cyan : AppColors.textMuted,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: StatTile(
                                icon: Icons.photo_camera_rounded,
                                label: l.tileMonitoring,
                                value: monValue,
                                valueColor: monColor,
                                onTap: () => Navigator.of(context).pushNamed(Routes.monitoring),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                      ],
                    ),
                  ),
                ],
              ),
            );
            return Column(
              children: [
                Expanded(child: scroll),
                PinnedActionBar(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (active)
                        GlowButton(
                          label: l.stopMonitoring,
                          color: AppColors.red,
                          filled: false,
                          icon: Icons.stop_rounded,
                          onPressed: () => s.stopSession(),
                        )
                      else
                        GlowButton(
                          label: l.startMonitoring,
                          color: AppColors.cyan,
                          colorEnd: AppColors.blue,
                          icon: Icons.play_arrow_rounded,
                          textColor: AppColors.bgDeep,
                          onPressed: () => _start(context),
                        ),
                      const SizedBox(height: 6),
                      Text(
                        s.settings.autoDetectDriving ? l.autoDetectOn : l.autoDetectOff,
                        style: TextStyle(color: AppColors.textFaint, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _start(BuildContext context) async {
    final sc = context.scope;
    final perms = PermissionService();
    await perms.requestSessionPermissions();
    await sc.session.startManualSession();
    if (!sc.session.isMonitoring) await sc.session.startMonitoring();
    if (context.mounted) await Navigator.of(context).pushNamed(Routes.monitoring);
  }

  Future<void> _confirmSos(BuildContext context) async {
    final sc = context.scope;
    if (sc.app.contacts.isEmpty) {
      await Navigator.of(context).pushNamed(Routes.contacts);
      return;
    }
    sc.emergency.startCountdown(EmergencyTrigger.manualSos);
  }
}

class _SosBadge extends StatelessWidget {
  const _SosBadge();
  @override
  Widget build(BuildContext context) => Container(
    width: 34,
    height: 28,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: AppColors.red,
      borderRadius: BorderRadius.circular(9),
      boxShadow: [BoxShadow(color: AppColors.red.withValues(alpha: 0.6), blurRadius: 10)],
    ),
    child: const Text(
      'SOS',
      textDirection: TextDirection.ltr,
      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: Colors.white),
    ),
  );
}

class _Banner extends StatelessWidget {
  const _Banner({required this.text, required this.color, required this.icon});
  final String text;
  final Color color;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: GlowCard(
      glow: color,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: color, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    ),
  );
}

// The hero illustration is a night scene in both themes, so text drawn on it
// keeps the dark-theme colours for contrast.
const _onHero = Color(0xFFF4F8FF);
const _onHeroAccent = Color(0xFF22E4F2);
const _heroShadow = [Shadow(color: Color(0xCC040A18), blurRadius: 10)];
