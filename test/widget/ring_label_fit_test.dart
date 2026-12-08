import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safedrive_ai/core/l10n/l10n.dart';
import 'package:safedrive_ai/features/dashboard/presentation/ring_label.dart';
import 'package:safedrive_ai/shared/widgets/glow_widgets.dart';

/// Every text the dashboard ring can show must stay inside the circle, in
/// Arabic and English, at any system text size. The test font draws every
/// glyph as a full em square (wider than real fonts), so this is a
/// worst-case check.
void main() {
  const ringSize = 196.0, stroke = 7.0;
  const innerRadius = ringSize / 2 - stroke;

  List<String> titles(AppLocalizations l) =>
      [l.drvIdle, l.drvEnded, l.drvVerifying, l.drvStopped, l.drvManual, l.drvConfirmed];
  List<String> subtitles(AppLocalizations l) => [
        l.dashWaitingDrive,
        l.autoDetectOff,
        l.drvWaitingSpeed,
        l.drvBlockedFoot,
        for (final e in [l.drvEvidenceLow, l.drvEvidenceMedium, l.drvEvidenceHigh]) '${l.drvProgress('99')}\n$e',
        l.dashAttentionLow,
        l.drvSessionContinues,
        l.dashSafeDriving,
        l.monCalibrating,
        l.monTrackingUnavailable,
        l.monCamStarting,
        l.monCameraError,
        l.monCameraOff,
      ];

  for (final locale in const [Locale('ar'), Locale('en')]) {
    for (final scale in const [1.0, 1.3, 1.5, 2.0]) {
      testWidgets('ring text stays inside the circle: ${locale.languageCode} @ ${(scale * 100).round()}%',
          (tester) async {
        final l = lookupAppLocalizations(locale);
        var minScale = double.infinity;
        var cases = 0;
        for (final t in titles(l)) {
          for (final sub in subtitles(l)) {
            for (final icon in const [true, false]) {
              await tester.pumpWidget(
                Directionality(
                  textDirection: locale.languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
                  child: MediaQuery(
                    data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                    child: Center(
                      child: NeonRing(
                        size: ringSize,
                        stroke: stroke,
                        color: const Color(0xFF00FFFF),
                        child: RingLabel(
                          ringSize: ringSize,
                          stroke: stroke,
                          title: t,
                          subtitle: sub,
                          color: const Color(0xFF00FFFF),
                          showIcon: icon,
                        ),
                      ),
                    ),
                  ),
                ),
              );
              final center = tester.getCenter(find.byType(NeonRing));
              for (final p in tester.renderObjectList<RenderParagraph>(find.byType(RichText))) {
                // Visible glyphs only: trailing spaces at a line break hang
                // past the line width by design and draw nothing.
                final plain = p.text.toPlainText();
                final boxes = <TextBox>[
                  for (var i = 0; i < plain.length; i++)
                    if (plain[i].trim().isNotEmpty)
                      ...p.getBoxesForSelection(TextSelection(baseOffset: i, extentOffset: i + 1)),
                ];
                expect(boxes, isNotEmpty);
                for (final b in boxes) {
                  for (final c in [
                    Offset(b.left, b.top),
                    Offset(b.right, b.top),
                    Offset(b.left, b.bottom),
                    Offset(b.right, b.bottom),
                  ]) {
                    final g = p.localToGlobal(c);
                    final d = (g - center).distance;
                    expect(d, lessThanOrEqualTo(innerRadius),
                        reason: '"$t" / "$sub" (icon=$icon): glyph corner at ${d.toStringAsFixed(1)} px '
                            '> radius $innerRadius');
                  }
                }
                final shown = p.localToGlobal(Offset(0, p.size.height)).dy - p.localToGlobal(Offset.zero).dy;
                if (p.size.height > 0) minScale = math.min(minScale, shown / p.size.height);
              }
              cases++;
            }
          }
        }
        // ignore: avoid_print
        print('${locale.languageCode} @ $scale: $cases layouts, smallest shrink factor ${minScale.toStringAsFixed(2)}');
      });
    }
  }
}
