import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// Rounded card with subtle gradient and luminous border, as in the design.
class GlowCard extends StatelessWidget {
  const GlowCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.glow,
    this.radius = 18,
    this.onTap,
    this.borderColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? glow;
  final double radius;
  final VoidCallback? onTap;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final b = borderColor ?? (glow?.withValues(alpha: 0.55) ?? AppColors.border);
    final content = Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.cardHi, AppColors.card],
        ),
        border: Border.all(color: b, width: 1),
        boxShadow: [
          if (glow != null) BoxShadow(color: glow!.withValues(alpha: 0.25), blurRadius: 18, spreadRadius: -2),
          const BoxShadow(color: Color(0x66000000), blurRadius: 12, offset: Offset(0, 6)),
        ],
      ),
      child: child,
    );
    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(radius),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap!();
        },
        child: content,
      ),
    );
  }
}

/// Large pill button. [filled] = gradient fill, otherwise luminous outline.
class GlowButton extends StatefulWidget {
  const GlowButton({
    super.key,
    required this.label,
    required this.color,
    this.onPressed,
    this.icon,
    this.filled = true,
    this.height = 58,
    this.fontSize = 20,
    this.colorEnd,
    this.textColor,
  });

  final String label;
  final Color color;
  final Color? colorEnd;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool filled;
  final double height;
  final double fontSize;
  final Color? textColor;

  @override
  State<GlowButton> createState() => _GlowButtonState();
}

class _GlowButtonState extends State<GlowButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final c = enabled ? widget.color : AppColors.textFaint;
    final end = widget.colorEnd ?? Color.lerp(c, Colors.black, 0.25)!;
    final fg = widget.textColor ?? (widget.filled ? Colors.white : AppColors.text);
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: enabled ? (_) => setState(() => _down = false) : null,
        onTap: enabled
            ? () {
                HapticFeedback.mediumImpact();
                widget.onPressed!();
              }
            : null,
        child: AnimatedScale(
          scale: _down ? 0.97 : 1,
          duration: const Duration(milliseconds: 90),
          child: Container(
            height: widget.height,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.height / 2),
              gradient: widget.filled
                  ? LinearGradient(colors: [Color.lerp(c, Colors.white, 0.12)!, end],
                      begin: Alignment.topCenter, end: Alignment.bottomCenter)
                  : null,
              color: widget.filled ? null : c.withValues(alpha: 0.06),
              border: Border.all(color: widget.filled ? Color.lerp(c, Colors.white, 0.35)! : c, width: widget.filled ? 1 : 2),
              boxShadow: [BoxShadow(color: c.withValues(alpha: enabled ? 0.45 : 0), blurRadius: 18, spreadRadius: -4)],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.icon != null) ...[
                  Icon(widget.icon, color: widget.filled ? fg : c, size: widget.fontSize + 6),
                  const SizedBox(width: 12),
                ],
                Flexible(
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: widget.fontSize, fontWeight: FontWeight.w700, color: fg),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Glowing circular ring with optional progress arc.
class NeonRing extends StatelessWidget {
  const NeonRing({
    super.key,
    required this.size,
    required this.color,
    this.child,
    this.progress,
    this.stroke = 7,
    this.trackColor,
    this.glow = 1,
  });

  final double size;
  final Color color;
  final Widget? child;

  /// 0..1 arc; null = full ring.
  final double? progress;
  final double stroke;
  final Color? trackColor;
  final double glow;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _RingPainter(color, progress, stroke, trackColor, glow),
          child: Center(child: child),
        ),
      );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.color, this.progress, this.stroke, this.track, this.glow);
  final Color color;
  final double? progress;
  final double stroke;
  final Color? track;
  final double glow;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - stroke * 1.6;
    // Inner fill.
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(colors: [
          color.withValues(alpha: 0.10),
          AppColors.bgDeep.withValues(alpha: 0.85),
        ]).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    final rect = Rect.fromCircle(center: c, radius: r);
    if (progress != null) {
      canvas.drawCircle(c, r, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = track ?? color.withValues(alpha: 0.15));
    }
    final sweep = 2 * math.pi * (progress ?? 1).clamp(0.0, 1.0);
    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke * 2.2
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: 0.35 * glow)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 10 * glow);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(rect, -math.pi / 2, sweep, false, glowPaint);
    canvas.drawArc(rect, -math.pi / 2, sweep, false, p);
    // Inner thin highlight ring.
    canvas.drawCircle(c, r - stroke * 1.4, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = color.withValues(alpha: 0.25));
  }

  @override
  bool shouldRepaint(_RingPainter o) =>
      o.color != color || o.progress != progress || o.stroke != stroke || o.glow != glow;
}

/// Repeating soft pulse (used by SOS, live indicators, rings).
class Pulse extends StatefulWidget {
  const Pulse({super.key, required this.child, this.enabled = true, this.min = 0.94, this.period = 1400});
  final Widget child;
  final bool enabled;
  final double min;
  final int period;

  @override
  State<Pulse> createState() => _PulseState();
}

class _PulseState extends State<Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: Duration(milliseconds: widget.period));

  @override
  void initState() {
    super.initState();
    if (widget.enabled) _c.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(Pulse old) {
    super.didUpdateWidget(old);
    if (widget.enabled && !_c.isAnimating) _c.repeat(reverse: true);
    if (!widget.enabled && _c.isAnimating) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return widget.child;
    return ScaleTransition(
      scale: Tween(begin: widget.min, end: 1.0).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
      child: widget.child,
    );
  }
}

/// Small stat tile (icon, label, value) used on dashboard & monitoring.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    Color? valueColor,
    this.iconColor,
    this.onTap,
    this.iconWidget,
  // ignore: prefer_initializing_formals
  }) : _valueColor = valueColor;

  final IconData icon;
  final Widget? iconWidget;
  final String label;
  final String value;
  final Color? _valueColor;
  Color get valueColor => _valueColor ?? AppColors.cyan;
  final Color? iconColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GlowCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            iconWidget ?? Icon(icon, color: iconColor ?? AppColors.text, size: 28),
            const SizedBox(height: 6),
            Text(label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: TextStyle(fontSize: 13, color: AppColors.text, height: 1.2)),
            const SizedBox(height: 4),
            FittedBox(
              child: Text(value,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: valueColor)),
            ),
          ],
        ),
      );
}

/// Pill-shaped status chip ("الانتباه جيد").
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.label, required this.color, this.icon = Icons.check_circle});
  final String label;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: color.withValues(alpha: 0.8)),
          boxShadow: [BoxShadow(color: color.withValues(alpha: 0.3), blurRadius: 14, spreadRadius: -4)],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 8),
          Text(label, style: TextStyle(color: color, fontSize: 17, fontWeight: FontWeight.w700)),
        ]),
      );
}

/// Full-screen background with a coloured radial glow (blue/orange/red).
class GlowBackground extends StatelessWidget {
  // ignore: prefer_initializing_formals
  const GlowBackground({super.key, required this.child, Color? color, this.intensity = 0.25}) : _color = color;
  final Widget child;
  final Color? _color;
  Color get color => _color ?? AppColors.blue;
  final double intensity;

  @override
  Widget build(BuildContext context) {
    final bg = Theme.of(context).scaffoldBackgroundColor;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0, -0.55),
          radius: 1.15,
          colors: [color.withValues(alpha: intensity), bg, bg],
          stops: const [0, 0.65, 1],
        ),
      ),
      child: child,
    );
  }
}

/// Glowing warning triangle used by alert screens.
class GlowIcon extends StatelessWidget {
  const GlowIcon(this.icon, {super.key, required this.color, this.size = 96});
  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Stack(alignment: Alignment.center, children: [
        ImageFiltered(
          imageFilter: _blur(14),
          child: Icon(icon, size: size, color: color.withValues(alpha: 0.8)),
        ),
        Icon(icon, size: size, color: color),
      ]);
}

ImageFilter _blur(double s) => ImageFilter.blur(sigmaX: s, sigmaY: s);

/// Square corner brackets (face frame / eye frame).
class CornerBrackets extends StatelessWidget {
  const CornerBrackets({super.key, required this.color, this.child, this.length = 26, this.stroke = 3});
  final Color color;
  final Widget? child;
  final double length;
  final double stroke;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(foregroundPainter: _BracketPainter(color, length, stroke), child: child ?? const SizedBox.expand());
}

class _BracketPainter extends CustomPainter {
  _BracketPainter(this.color, this.len, this.stroke);
  final Color color;
  final double len;
  final double stroke;

  @override
  void paint(Canvas canvas, Size s) {
    final glow = Paint()
      ..color = color.withValues(alpha: 0.5)
      ..strokeWidth = stroke * 2.5
      ..style = PaintingStyle.stroke
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    final p = Paint()
      ..color = color
      ..strokeWidth = stroke
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final path = Path()
      ..moveTo(0, len)..lineTo(0, 0)..lineTo(len, 0)
      ..moveTo(s.width - len, 0)..lineTo(s.width, 0)..lineTo(s.width, len)
      ..moveTo(s.width, s.height - len)..lineTo(s.width, s.height)..lineTo(s.width - len, s.height)
      ..moveTo(len, s.height)..lineTo(0, s.height)..lineTo(0, s.height - len);
    canvas.drawPath(path, glow);
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(_BracketPainter o) => o.color != color;
}

/// Header row with back button, centered title and optional trailing icon.
class ScreenHeader extends StatelessWidget {
  const ScreenHeader({super.key, required this.title, this.trailing, this.showBack = true});
  final String title;
  final Widget? trailing;
  final bool showBack;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 56,
        child: Row(children: [
          SizedBox(
            width: 48,
            child: showBack && (Navigator.maybeOf(context)?.canPop() ?? false)
                ? IconButton(
                    tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                    icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 22),
                    onPressed: () => Navigator.of(context).maybePop(),
                  )
                : null,
          ),
          Expanded(
            child: Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
          ),
          SizedBox(width: 48, child: trailing),
        ]),
      );
}

/// Section title inside lists.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.only(start: 6, top: 18, bottom: 8),
        child: Text(text, style: TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.w600, fontSize: 14)),
      );
}

/// Primary action pinned above the bottom edge of a screen: it stays within
/// thumb reach while the content behind it scrolls.
class PinnedActionBar extends StatelessWidget {
  const PinnedActionBar({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bg = Theme.of(context).scaffoldBackgroundColor;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [bg.withValues(alpha: 0), bg.withValues(alpha: 0.92), bg],
          stops: const [0, 0.35, 1],
        ),
      ),
      child: Padding(padding: const EdgeInsets.fromLTRB(16, 18, 16, 12), child: child),
    );
  }
}
