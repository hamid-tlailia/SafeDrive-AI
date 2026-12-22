import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/routing/app_scope.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/glow_widgets.dart';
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

/// Compact alert window: anchored at the bottom, above the navigation bar,
/// so the rest of the screen (camera preview, map) stays visible. It never
/// covers the whole screen; the alarm sound and vibration carry the urgency.
class _AlertPanel extends StatelessWidget {
  const _AlertPanel({required this.color, required this.panelKey, required this.children});
  final Color color;
  final Key panelKey;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final maxH = MediaQuery.sizeOf(context).height * 0.55;
    return SafeArea(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 76),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxH, maxWidth: 560),
            child: Material(
              key: panelKey,
              color: AppColors.bgElevated,
              elevation: 12,
              shadowColor: color,
              borderRadius: BorderRadius.circular(22),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: color, width: 2.5),
                  boxShadow: [BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 24)],
                ),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, children: children),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Level 2 — early drowsiness warning (orange), as a compact window.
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
    return _AlertPanel(
      color: AppColors.orange,
      panelKey: const ValueKey('early-panel'),
      children: [
        Row(children: [
          Pulse(min: 0.9, child: Icon(Icons.coffee_rounded, size: 44, color: AppColors.orange)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.earlyTitle,
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.orange)),
              Text(l.earlySubtitle, style: const TextStyle(fontSize: 15)),
              if (reasons.isNotEmpty)
                Text(reasons.map((r) => reasonText(l, r)).join(' • '),
                    style: TextStyle(fontSize: 13, color: AppColors.amber)),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        Text(l.earlyAdvice,
            textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, height: 1.3)),
        const SizedBox(height: 12),
        // Two equal buttons: long Arabic labels wrap instead of overflowing.
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: GlowButton(
              label: _ignoreIn > 0 ? l.earlyIgnoreIn(_ignoreIn) : l.earlyIgnore,
              color: AppColors.textMuted,
              filled: false,
              height: 56,
              fontSize: 15,
              onPressed: _ignoreIn > 0 ? null : _ack,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: GlowButton(
              label: l.earlyOk,
              color: AppColors.orange,
              colorEnd: AppColors.orangeDeep,
              height: 56,
              fontSize: 17,
              onPressed: _ack,
            ),
          ),
        ]),
      ],
    );
  }
}

/// Level 3 — critical danger (red), as a compact window with one large
/// button. The alarm keeps sounding until it is pressed.
class CriticalAlertScreen extends StatelessWidget {
  const CriticalAlertScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final sc = context.scope;
    return ListenableBuilder(
      listenable: sc.session,
      builder: (context, _) {
        final st = sc.session.alertState;
        final reasons = st.reasons.toList();
        final started = st.alertStartedAt;
        final remaining = started == null
            ? sc.session.settings.criticalToSosSec
            : (sc.session.settings.criticalToSosSec - DateTime.now().difference(started).inSeconds).clamp(0, 999);
        return _AlertPanel(
          color: AppColors.red,
          panelKey: const ValueKey('critical-panel'),
          children: [
            Row(children: [
              Pulse(min: 0.85, period: 700, child: Icon(Icons.warning_amber_rounded, size: 52, color: AppColors.red)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(l.criticalTitle,
                      style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.red)),
                  Text(reasons.isEmpty ? l.reasonPerclos : reasonText(l, reasons.first),
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  Text(l.criticalStopNow, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                ]),
              ),
            ]),
            const SizedBox(height: 14),
            GlowButton(
              label: l.criticalStopButton,
              color: AppColors.red,
              colorEnd: AppColors.redDeep,
              height: 68,
              fontSize: 24,
              onPressed: sc.session.acknowledgeAlert,
            ),
            if (sc.session.settings.criticalToSos)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Flexible(
                    child: Text(l.criticalWillCall(remaining),
                        textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, height: 1.35)),
                  ),
                  const SizedBox(width: 8),
                  Icon(Icons.phone_in_talk_rounded, color: AppColors.red, size: 24),
                ]),
              ),
          ],
        );
      },
    );
  }
}
