import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart' show PermissionStatusGetters;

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
import 'ring_label.dart';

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
              _ =>
                '${l.drvProgress('${(ds.progress * 100).floor().clamp(0, 99)}')}\n'
                    '${ds.confidence >= 0.75
                        ? l.drvEvidenceHigh
                        : ds.confidence >= 0.4
                        ? l.drvEvidenceMedium
                        : l.drvEvidenceLow}',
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

        // Center ring = the start button: tap to start monitoring, or to
        // open the camera view while a session runs.
        // Bright hint when idle (the idle ring is grey).
        final hint = active ? ring : AppColors.cyan;
        final ringButton = Semantics(
          button: true,
          label: '$title. $subtitle. ${active ? l.ringTapToEnd : l.ringTapToStart}',
          child: Material(
            key: const ValueKey('ring-button'),
            type: MaterialType.circle,
            color: Colors.transparent,
            child: InkWell(
              customBorder: const CircleBorder(),
              // One tap starts; during a session a tap asks to confirm the end.
              onTap: active ? () => _confirmEnd(context) : () => _start(context),
              // No endless pulse on the blurred ring: redrawing it 60 times a
              // second for a whole trip heated the phone. RepaintBoundary
              // keeps the static ring from repainting with the screen.
              child: RepaintBoundary(
                child: DecoratedBox(
                  // Filled, raised disc so the ring reads as a button.
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(colors: [ring.withValues(alpha: 0.30), ring.withValues(alpha: 0.08)]),
                    boxShadow: [BoxShadow(color: ring.withValues(alpha: 0.35), blurRadius: 26, spreadRadius: 1)],
                  ),
                  child: NeonRing(
                    size: 196,
                    color: ring,
                    stroke: 7,
                    child: RingLabel(
                      ringSize: 196,
                      stroke: 7,
                      title: title,
                      subtitle: subtitle,
                      color: ring,
                      // Small hint only (no separate start/stop button).
                      leading: Row(
                        key: ValueKey(active ? 'ring-hint-end' : 'ring-hint-start'),
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            active ? Icons.stop_circle_outlined : Icons.play_circle_fill_rounded,
                            color: ring,
                            size: 22,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            active ? l.ringTapToEnd : l.ringTapToStart,
                            style: TextStyle(color: hint, fontWeight: FontWeight.w700, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        return LayoutBuilder(
          builder: (context, c) {
            // One fixed screen, no scrolling: every part gets a share of the
            // height and is scaled down (never cut) if it does not fit, so
            // nothing moves and nothing is hidden at any text size.
            final top = MediaQuery.paddingOf(context).top;
            final h = c.maxHeight - top;
            final w = c.maxWidth;
            // Skyline just under the title.
            final horizonAt = ((top + h * 0.21) / c.maxHeight).clamp(0.15, 0.6);
            Widget fit(Widget child) => FittedBox(fit: BoxFit.scaleDown, child: child);
            final header = SizedBox(
              width: w - 72,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const ShieldLogo(size: 76),
                  const SizedBox(height: 6),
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
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.3,
                      color: _onHero,
                      shadows: _heroShadow,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l.tagline,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      height: 1.3,
                      color: _onHero,
                      shadows: _heroShadow,
                    ),
                  ),
                ],
              ),
            );
            final tiles = SizedBox(
              width: w - 32,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (s.device.isHot)
                    _Banner(text: l.thermalWarning, color: AppColors.orange, icon: Icons.thermostat_rounded),
                  if (s.device.isLowBattery)
                    _Banner(text: l.batteryLow, color: AppColors.orange, icon: Icons.battery_alert_rounded),
                  // Emergency SMS must work without the driver: warn
                  // before the trip if Android does not allow it.
                  if (hasContacts && s.smsReady == false)
                    _Banner(
                      text: l.smsNotAllowed,
                      color: AppColors.red,
                      icon: Icons.sms_failed_rounded,
                      onTap: () => _allowSms(sc),
                    ),
                  if (active && !gps)
                    _Banner(text: l.gpsUnavailable, color: AppColors.amber, icon: Icons.location_off_rounded),
                  Row(
                    children: [
                      Expanded(
                        child: StatTile(
                          icon: Icons.sos,
                          iconWidget: const _SosBadge(),
                          label: l.tileSos,
                          value: !hasContacts
                              ? l.tileSosNoContacts
                              : s.smsReady == false
                              ? l.tileSosNoSms
                              : l.tileSosReady,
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
                ],
              ),
            );
            final page = Column(
              children: [
                Expanded(
                  flex: 26,
                  child: Padding(padding: const EdgeInsets.only(top: 4), child: fit(header)),
                ),
                // The car on the road, between the title and the ring.
                Expanded(
                  flex: 13,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: fit(const RoadCar(width: 132)),
                  ),
                ),
                Expanded(
                  flex: 33,
                  child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: fit(ringButton)),
                ),
                Expanded(
                  flex: 20,
                  child: Padding(padding: const EdgeInsets.only(top: 6), child: fit(tiles)),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                  child: fit(
                    Text(
                      s.settings.autoDetectDriving ? l.autoDetectOn : l.autoDetectOff,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textFaint, fontSize: 13),
                    ),
                  ),
                ),
              ],
            );
            final settingsButton = IconButton(
              tooltip: l.settingsTitle,
              onPressed: onOpenSettings,
              icon: const Icon(Icons.settings_rounded, color: _onHeroAccent, size: 30),
            );
            return Stack(
              children: [
                // Road over the whole screen, under the status bar too.
                Positioned.fill(child: RoadScene(showCar: false, horizonAt: horizonAt)),
                // Content (settings button included) stays below the status bar.
                SafeArea(
                  bottom: false,
                  child: Stack(
                    children: [
                      Positioned.fill(child: page),
                      PositionedDirectional(top: 0, start: 4, child: settingsButton),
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

  /// Second tap on the ring: confirm before ending the session.
  Future<void> _confirmEnd(BuildContext context) async {
    final l = context.l10n;
    final session = context.scope.session;
    final end = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const ValueKey('end-confirm'),
        title: Text(l.endSessionTitle),
        content: Text(l.endSessionText),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.cancel)),
          FilledButton(
            key: const ValueKey('end-confirm-yes'),
            style: FilledButton.styleFrom(backgroundColor: AppColors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l.endSessionConfirm),
          ),
        ],
      ),
    );
    if (end == true) await session.stopSession();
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

Future<void> _allowSms(AppScope sc) async {
  final ps = PermissionService();
  final st = await ps.request(AppPermission.sms);
  if (st.isPermanentlyDenied || st.isRestricted) await ps.openSystemSettings();
  await sc.session.refreshReadiness();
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
    padding: const EdgeInsets.symmetric(horizontal: 3),
    // Fits the badge at any system text size.
    child: const FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        'SOS',
        textDirection: TextDirection.ltr,
        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: Colors.white),
      ),
    ),
  );
}

class _Banner extends StatelessWidget {
  const _Banner({required this.text, required this.color, required this.icon, this.onTap});
  final String text;
  final Color color;
  final IconData icon;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: GlowCard(
      onTap: onTap,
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
