import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Title/subtitle shown inside the dashboard [NeonRing].
///
/// Containment is guaranteed geometrically, for any language and any system
/// text size: the content is laid out in the square inscribed in the ring's
/// inner circle and scaled down (never clipped or ellipsised) if it is taller
/// than that square. Every corner of the square lies inside the circle, so no
/// glyph can cross the ring.
class RingLabel extends StatelessWidget {
  const RingLabel({
    super.key,
    required this.ringSize,
    required this.stroke,
    required this.title,
    required this.subtitle,
    required this.color,
    this.showIcon = true,
  });

  final double ringSize;
  final double stroke;
  final String title;
  final String subtitle;
  final Color color;
  final bool showIcon;

  /// Side of the square inscribed in the inner circle, with a 4 px margin.
  static double boxSide(double ringSize, double stroke) => (ringSize - 2 * stroke) / math.sqrt2 - 4;

  static const _titleStyle = TextStyle(fontSize: 17, fontWeight: FontWeight.w700, height: 1.15);
  static const _subStyle = TextStyle(fontSize: 14, height: 1.25, fontWeight: FontWeight.w600);

  /// Widest unbreakable word, so a long word never sticks out sideways:
  /// the layout widens to it and the whole block is then scaled down.
  static double _longestWord(String text, TextStyle style, TextScaler scaler, TextDirection dir) {
    var w = 0.0;
    for (final word in text.split(RegExp(r'\s+'))) {
      if (word.isEmpty) continue;
      final tp = TextPainter(
        text: TextSpan(text: word, style: style),
        textDirection: dir,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      w = math.max(w, tp.width);
      tp.dispose();
    }
    return w;
  }

  @override
  Widget build(BuildContext context) {
    final side = boxSide(ringSize, stroke);
    final scaler = MediaQuery.textScalerOf(context);
    final dir = Directionality.of(context);
    // Measure with the same font the Text widgets will use.
    final base = DefaultTextStyle.of(context).style;
    final layoutWidth = math.max(
      side,
      math.max(
            _longestWord(title, base.merge(_titleStyle), scaler, dir),
            _longestWord(subtitle, base.merge(_subStyle), scaler, dir),
          ) +
          1,
    );
    return SizedBox.square(
      dimension: side,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: layoutWidth,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showIcon) ...[
                // Real car picture (see assets/images/LICENSE-car_side.md).
                // Falls back to the old icon if the image cannot load.
                Image.asset(
                  'assets/images/car_side.png',
                  key: const ValueKey('ring-car'),
                  height: 38,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.medium,
                  excludeFromSemantics: true,
                  errorBuilder: (_, _, _) =>
                      Icon(Icons.directions_car_rounded, size: 36, color: Colors.white.withValues(alpha: 0.95)),
                ),
                const SizedBox(height: 4),
              ],
              Text(
                title,
                textAlign: TextAlign.center,
                style: _titleStyle,
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: _subStyle.copyWith(color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
