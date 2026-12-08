import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/routing/app_scope.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/glow_widgets.dart';
import '../../../shared/widgets/illustrations.dart';
import '../domain/emergency_models.dart';
import '../domain/emergency_workflow.dart';

String statusText(AppLocalizations l, ActionStatus s) => switch (s) {
      ActionStatus.pending => l.statusPending,
      ActionStatus.inProgress => l.statusInProgress,
      ActionStatus.success => l.statusSuccess,
      ActionStatus.failed => l.statusFailed,
      ActionStatus.unavailable => l.statusUnavailable,
      ActionStatus.needsUser => l.statusNeedsUser,
      ActionStatus.skipped => l.statusSkipped,
    };

/// Crash confirmation: big countdown, "I'm OK" / "Request help".
class CrashScreen extends StatelessWidget {
  const CrashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final em = context.scope.emergency;
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: GlowBackground(
          color: AppColors.red,
          intensity: 0.35,
          child: SafeArea(
            child: ListenableBuilder(
              listenable: em,
              builder: (context, _) {
                final total = em.config.crashCountdownSec;
                final rem = em.remainingSeconds;
                final mm = (rem ~/ 60).toString().padLeft(2, '0');
                final ss = (rem % 60).toString().padLeft(2, '0');
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: Column(children: [
                    const SizedBox(height: 18),
                    const GlowIcon(Icons.warning_amber_rounded, color: AppColors.red, size: 88),
                    Text(l.crashTitle,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w700, color: AppColors.amber)),
                    Text(l.crashAreYouOk, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                    const Spacer(),
                    const CrashIllustration(height: 150),
                    const Spacer(),
                    Semantics(
                      liveRegion: true,
                      label: '$rem',
                      child: NeonRing(
                        size: 150,
                        color: AppColors.red,
                        progress: total == 0 ? 0 : rem / total,
                        stroke: 8,
                        child: Text('$mm:$ss',
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w700)),
                      ),
                    ),
                    const Spacer(),
                    GlowButton(
                      label: l.crashImOk,
                      color: AppColors.green,
                      colorEnd: AppColors.greenDeep,
                      icon: Icons.check_circle_rounded,
                      height: 66,
                      fontSize: 23,
                      onPressed: em.cancel,
                    ),
                    const SizedBox(height: 14),
                    GlowButton(
                      label: l.crashHelp,
                      color: AppColors.red,
                      colorEnd: AppColors.redDeep,
                      icon: Icons.phone_rounded,
                      height: 66,
                      fontSize: 23,
                      onPressed: em.requestHelpNow,
                    ),
                    const SizedBox(height: 16),
                    Text(l.crashWillCall(rem),
                        textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, height: 1.4)),
                    const SizedBox(height: 18),
                  ]),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Emergency assistance (SOS) progress: real per-step status.
class SosScreen extends StatelessWidget {
  const SosScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final sc = context.scope;
    final em = sc.emergency;
    return PopScope(
      canPop: !em.isActive,
      child: Scaffold(
        body: GlowBackground(
          color: AppColors.red,
          intensity: 0.22,
          child: SafeArea(
            child: ListenableBuilder(
              listenable: em,
              builder: (context, _) {
                final phase = em.phase;
                final status = switch (phase) {
                  EmergencyPhase.countdown => l.sosCountdown(em.remainingSeconds),
                  EmergencyPhase.locating => l.sosLocating,
                  EmergencyPhase.notifying => l.sosSending,
                  EmergencyPhase.calling => l.sosCalling,
                  EmergencyPhase.completed => l.sosCompleted,
                  EmergencyPhase.cancelled => l.sosCancelled,
                  EmergencyPhase.idle => '',
                };
                final loc = em.location;
                final locStatus = switch (phase) {
                  EmergencyPhase.countdown => ActionStatus.pending,
                  EmergencyPhase.locating => ActionStatus.inProgress,
                  EmergencyPhase.cancelled when loc == null => ActionStatus.skipped,
                  _ => loc != null ? ActionStatus.success : ActionStatus.failed,
                };
                final smsStatuses = em.results.map((r) => r.sms).toList();
                final notifyStatus = _aggregate(smsStatuses, phase);
                final callStatus = em.results.isEmpty ? ActionStatus.skipped : em.results.first.call;

                return ListView(padding: const EdgeInsets.symmetric(horizontal: 18), children: [
                  ScreenHeader(title: l.sosTitle, showBack: !em.isActive),
                  const SizedBox(height: 10),
                  Center(
                    child: Pulse(
                      enabled: em.isActive,
                      min: 0.92,
                      period: 1000,
                      child: Container(
                        width: 150,
                        height: 150,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const RadialGradient(colors: [Color(0xFFFF5A5A), AppColors.redDeep]),
                          border: Border.all(color: const Color(0xFFFF8A8A), width: 3),
                          boxShadow: [BoxShadow(color: AppColors.red.withValues(alpha: 0.7), blurRadius: 40, spreadRadius: 4)],
                        ),
                        child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Icon(Icons.phone_rounded, size: 46, color: Colors.white),
                          Text('SOS',
                              textDirection: TextDirection.ltr,
                              style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700, color: Colors.white)),
                        ]),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(status,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600, height: 1.4)),
                  if (em.noContacts)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(l.sosNoContacts, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.amber)),
                    ),
                  const SizedBox(height: 14),
                  _MapPreview(loc: loc, tiles: sc.app.settings.loadMapTiles),
                  const SizedBox(height: 14),
                  _Step(label: l.sosStepLocation, status: locStatus, l: l),
                  _Step(label: l.sosStepCall, status: callStatus, l: l),
                  _Step(label: l.sosStepNotify, status: notifyStatus, l: l),
                  if (em.results.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    for (final r in em.results) ...[
                      _Detail(text: l.sosSmsTo(r.contact.name), status: r.sms, l: l),
                      if (r.call != ActionStatus.skipped) _Detail(text: l.sosCallTo(r.contact.name), status: r.call, l: l),
                    ],
                  ],
                  const SizedBox(height: 16),
                  GlowButton(
                    label: l.sosCallNumber(sc.app.settings.emergencyNumber),
                    color: AppColors.red,
                    colorEnd: AppColors.redDeep,
                    icon: Icons.local_hospital_rounded,
                    onPressed: () => launchUrl(Uri(scheme: 'tel', path: sc.app.settings.emergencyNumber)),
                  ),
                  const SizedBox(height: 12),
                  if (em.isActive)
                    GlowButton(
                      label: l.sosCancel,
                      color: AppColors.red,
                      filled: false,
                      icon: Icons.close_rounded,
                      onPressed: em.cancel,
                    )
                  else
                    GlowButton(
                      label: l.sosClose,
                      color: AppColors.textMuted,
                      filled: false,
                      onPressed: () {
                        em.dismiss();
                      },
                    ),
                  if (phase != EmergencyPhase.countdown && smsStatuses.contains(ActionStatus.success))
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(l.sosSentNote,
                          textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textFaint, fontSize: 12)),
                    ),
                  const SizedBox(height: 20),
                ]);
              },
            ),
          ),
        ),
      ),
    );
  }

  static ActionStatus _aggregate(List<ActionStatus> l, EmergencyPhase p) {
    if (l.isEmpty) {
      return p == EmergencyPhase.countdown || p == EmergencyPhase.locating ? ActionStatus.pending : ActionStatus.skipped;
    }
    if (l.contains(ActionStatus.inProgress)) return ActionStatus.inProgress;
    if (l.every((s) => s == ActionStatus.success)) return ActionStatus.success;
    if (l.contains(ActionStatus.needsUser)) return ActionStatus.needsUser;
    if (l.contains(ActionStatus.pending)) return ActionStatus.pending;
    if (l.any((s) => s == ActionStatus.success)) return ActionStatus.failed; // partial
    return l.first;
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.label, required this.status, required this.l});
  final String label;
  final ActionStatus status;
  final AppLocalizations l;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (status) {
      ActionStatus.success => (Icons.check_circle_rounded, AppColors.green),
      ActionStatus.failed => (Icons.cancel_rounded, AppColors.red),
      ActionStatus.inProgress => (Icons.sync_rounded, AppColors.cyan),
      ActionStatus.needsUser => (Icons.touch_app_rounded, AppColors.amber),
      ActionStatus.unavailable => (Icons.block_rounded, AppColors.textFaint),
      ActionStatus.skipped => (Icons.remove_circle_outline_rounded, AppColors.textFaint),
      ActionStatus.pending => (Icons.radio_button_unchecked_rounded, AppColors.textMuted),
    };
    return Semantics(
      label: '$label: ${statusText(l, status)}',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(width: 12),
          Expanded(child: Text(label, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600))),
          Text(statusText(l, status), style: TextStyle(color: color, fontSize: 13)),
        ]),
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.text, required this.status, required this.l});
  final String text;
  final ActionStatus status;
  final AppLocalizations l;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.only(start: 40, top: 2, bottom: 2),
        child: Row(children: [
          Expanded(child: Text(text, style: const TextStyle(color: AppColors.textMuted, fontSize: 13))),
          Text(statusText(l, status), style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
        ]),
      );
}

class _MapPreview extends StatelessWidget {
  const _MapPreview({required this.loc, required this.tiles});
  final LocationFix? loc;
  final bool tiles;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final fix = loc;
    return GlowCard(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: SizedBox(
          height: 170,
          child: fix == null
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.location_searching_rounded, color: AppColors.textMuted, size: 36),
                    const SizedBox(height: 6),
                    Text(l.sosLocationUnavailable, style: const TextStyle(color: AppColors.textMuted)),
                  ]),
                )
              : Stack(children: [
                  if (tiles)
                    FlutterMap(
                      options: MapOptions(
                        initialCenter: LatLng(fix.lat, fix.lon),
                        initialZoom: 15.5,
                        interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
                      ),
                      children: [
                        TileLayer(
                          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName: 'qa.safedrive.safedrive_ai',
                        ),
                        MarkerLayer(markers: [
                          Marker(
                            point: LatLng(fix.lat, fix.lon),
                            width: 44,
                            height: 44,
                            alignment: Alignment.topCenter,
                            child: const Icon(Icons.location_on_rounded, color: AppColors.red, size: 44),
                          ),
                        ]),
                      ],
                    )
                  else
                    const Center(child: Icon(Icons.location_on_rounded, color: AppColors.red, size: 52)),
                  PositionedDirectional(
                    start: 8,
                    bottom: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(color: AppColors.bgDeep.withValues(alpha: 0.85), borderRadius: BorderRadius.circular(10)),
                      child: Text(
                        '${fix.lat.toStringAsFixed(5)}, ${fix.lon.toStringAsFixed(5)}'
                        '${fix.accuracyM != null ? '  •  ${l.sosAccuracy(fix.accuracyM!.round())}' : ''}'
                        '${fix.lastKnown ? '  •  ${l.sosLastKnown}' : ''}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                  if (tiles)
                    const PositionedDirectional(
                      end: 6,
                      top: 4,
                      child: Text('© OpenStreetMap', style: TextStyle(fontSize: 9, color: Colors.black54)),
                    ),
                ]),
        ),
      ),
    );
  }
}
