import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/routing/app_scope.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/glow_widgets.dart';
import '../../../shared/widgets/illustrations.dart';
import '../domain/drowsiness_engine.dart';

String reasonText(AppLocalizations l, DrowsinessReason r) => switch (r) {
      DrowsinessReason.prolongedClosure => l.reasonProlongedClosure,
      DrowsinessReason.repeatedClosures => l.reasonRepeatedClosures,
      DrowsinessReason.perclos => l.reasonPerclos,
      DrowsinessReason.yawning => l.reasonYawning,
      DrowsinessReason.nodding => l.reasonNodding,
      DrowsinessReason.headDown => l.reasonHeadDown,
      DrowsinessReason.distraction => l.reasonDistraction,
      DrowsinessReason.combined => l.reasonCombined,
    };

/// Level 2 — early drowsiness warning (orange).
class EarlyWarningScreen extends StatefulWidget {
  const EarlyWarningScreen({super.key});
  @override
  State<EarlyWarningScreen> createState() => _EarlyWarningScreenState();
}

class _EarlyWarningScreenState extends State<EarlyWarningScreen> {
  /// "Ignore" is enabled after a short delay to avoid reflex dismissal.
  int _ignoreIn = 5;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _ignoreIn = (_ignoreIn - 1).clamp(0, 5));
      if (_ignoreIn == 0) t.cancel();
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  void _ack() => context.scope.session.acknowledgeAlert();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final reasons = context.scope.session.alertState.reasons;
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: Stack(children: [
          const Positioned.fill(child: RoadScene(laneColor: AppColors.orange, showCar: false, tint: AppColors.orangeDeep)),
          Positioned.fill(child: Container(color: AppColors.bgDeep.withValues(alpha: 0.55))),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: Column(children: [
                const SizedBox(height: 24),
                const GlowIcon(Icons.warning_amber_rounded, color: AppColors.orange, size: 100),
                const SizedBox(height: 8),
                Text(l.earlyTitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: AppColors.orange)),
                const SizedBox(height: 6),
                Text(l.earlySubtitle, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17)),
                if (reasons.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(reasons.map((r) => reasonText(l, r)).join(' • '),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 14, color: AppColors.amber)),
                  ),
                const Spacer(),
                const Pulse(
                  min: 0.95,
                  child: NeonRing(
                    size: 210,
                    color: AppColors.orange,
                    stroke: 9,
                    child: Icon(Icons.coffee_rounded, size: 86, color: Color(0xFFF7E3C4)),
                  ),
                ),
                const Spacer(),
                Text(l.earlyAdvice,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, height: 1.4)),
                const SizedBox(height: 22),
                GlowButton(
                  label: l.earlyOk,
                  color: AppColors.orange,
                  colorEnd: AppColors.orangeDeep,
                  icon: Icons.pause_rounded,
                  height: 64,
                  fontSize: 22,
                  onPressed: _ack,
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: 220,
                  child: GlowButton(
                    label: _ignoreIn > 0 ? l.earlyIgnoreIn(_ignoreIn) : l.earlyIgnore,
                    color: AppColors.textMuted,
                    filled: false,
                    icon: Icons.hourglass_bottom_rounded,
                    height: 50,
                    fontSize: 16,
                    onPressed: _ignoreIn > 0 ? null : _ack,
                  ),
                ),
                const SizedBox(height: 24),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Level 3 — critical danger (red).
class CriticalAlertScreen extends StatelessWidget {
  const CriticalAlertScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final sc = context.scope;
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: GlowBackground(
          color: AppColors.red,
          intensity: 0.45,
          child: SafeArea(
            child: ListenableBuilder(
              listenable: sc.session,
              builder: (context, _) {
                final st = sc.session.alertState;
                final reasons = st.reasons.toList();
                final started = st.alertStartedAt;
                final remaining = started == null
                    ? sc.session.settings.criticalToSosSec
                    : (sc.session.settings.criticalToSosSec - DateTime.now().difference(started).inSeconds)
                        .clamp(0, 999);
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: Column(children: [
                    const SizedBox(height: 24),
                    const Pulse(min: 0.9, period: 700, child: GlowIcon(Icons.warning_amber_rounded, color: AppColors.red, size: 110)),
                    const SizedBox(height: 8),
                    Text(l.criticalTitle,
                        style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w700, color: AppColors.red)),
                    const SizedBox(height: 10),
                    Text(
                      reasons.isEmpty ? l.reasonPerclos : reasonText(l, reasons.first),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
                    ),
                    Text(l.criticalStopNow,
                        textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600)),
                    const Spacer(),
                    const SizedBox(
                      width: 190,
                      height: 150,
                      child: CornerBrackets(
                        color: AppColors.red,
                        length: 34,
                        stroke: 4,
                        child: Center(child: GlowIcon(Icons.visibility_rounded, color: Colors.white, size: 96)),
                      ),
                    ),
                    const Spacer(),
                    GlowButton(
                      label: l.criticalStopButton,
                      color: AppColors.red,
                      colorEnd: AppColors.redDeep,
                      height: 70,
                      fontSize: 26,
                      onPressed: sc.session.acknowledgeAlert,
                    ),
                    const SizedBox(height: 22),
                    if (sc.session.settings.criticalToSos)
                      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Flexible(
                          child: Text(l.criticalWillCall(remaining),
                              textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, height: 1.4)),
                        ),
                        const SizedBox(width: 12),
                        const Icon(Icons.phone_in_talk_rounded, color: AppColors.red, size: 30),
                      ]),
                    const SizedBox(height: 28),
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
