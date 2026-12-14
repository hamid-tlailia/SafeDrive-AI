import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/routing/app_scope.dart';
import '../../../core/theme/app_theme.dart';

/// Non-blocking card shown above the app when driving was detected
/// automatically and attention tracking is off. Never covers an alert or
/// the emergency screens (AlertHost shows it only when no overlay is up).
class DrivePromptCard extends StatelessWidget {
  const DrivePromptCard({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final session = context.scope.session;
    return SafeArea(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          // Clear of the bottom navigation bar.
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 76),
          child: Material(
            key: const ValueKey('drive-prompt'),
            color: AppColors.bgElevated,
            elevation: 8,
            borderRadius: BorderRadius.circular(18),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.cyan.withValues(alpha: 0.6)),
              ),
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(Icons.directions_car_rounded, color: AppColors.cyan),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(l.drivePromptTitle, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      Text(l.drivePromptText, style: TextStyle(color: AppColors.textMuted)),
                    ]),
                  ),
                ]),
                const SizedBox(height: 10),
                // Two equal buttons: long Arabic labels never overflow.
                Row(children: [
                  Expanded(
                    child: TextButton(
                      key: const ValueKey('drive-prompt-no'),
                      onPressed: session.dismissDrivePrompt,
                      child: Text(l.drivePromptNo, textAlign: TextAlign.center),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      key: const ValueKey('drive-prompt-yes'),
                      onPressed: session.acceptDrivePrompt,
                      child: Text(l.drivePromptYes, textAlign: TextAlign.center),
                    ),
                  ),
                ]),
                const SizedBox(height: 4),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
