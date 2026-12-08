import 'package:intl/intl.dart' as intl;
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

class ChartPoint {
  const ChartPoint(this.time, this.value, {this.marker});
  final DateTime time;

  /// 0..1. NaN = gap (no data).
  final double value;

  /// Optional coloured marker (warning events).
  final Color? marker;
}

/// Glowing line chart for live attention and trip drowsiness index.
/// Always plots real data only; gaps (NaN) are drawn as breaks.
class AttentionChart extends StatelessWidget {
  const AttentionChart({
    super.key,
    required this.points,
    Color? color,
    this.height = 90,
    this.showTimeAxis = false,
    this.fill = true,
    this.colorForValue,
    this.window,
    this.emptyLabel,
  // ignore: prefer_initializing_formals
  }) : _color = color;

  final List<ChartPoint> points;
  final Color? _color;
  Color get color => _color ?? AppColors.green;
  final double height;
  final bool showTimeAxis;
  final bool fill;

  /// If set, each point is coloured by its value (e.g. orange for warning).
  final Color Function(double v)? colorForValue;

  /// Fixed time window ending at the last point (live chart).
  final Duration? window;
  final String? emptyLabel;

  @override
  Widget build(BuildContext context) {
    final valid = points.where((p) => !p.value.isNaN).length;
    return SizedBox(
      height: height + (showTimeAxis ? 22 : 0),
      child: valid < 2
          ? Center(
              child: Text(emptyLabel ?? '—', style: TextStyle(color: AppColors.textFaint)),
            )
          : CustomPaint(
              painter: _ChartPainter(points, color, showTimeAxis, fill, colorForValue, window,
                  Directionality.of(context)),
              size: Size.infinite,
            ),
    );
  }
}

class _ChartPainter extends CustomPainter {
  _ChartPainter(this.pts, this.color, this.axis, this.fill, this.colorFor, this.window, this.dir);
  final List<ChartPoint> pts;
  final Color color;
  final bool axis;
  final bool fill;
  final Color Function(double)? colorFor;
  final Duration? window;
  final TextDirection dir;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height - (axis ? 22 : 0);
    final end = pts.last.time;
    final start = window != null ? end.subtract(window!) : pts.first.time;
    final span = end.difference(start).inMilliseconds.clamp(1, 1 << 62);
    // Time flows left→right in both locales (standard for charts; the
    // reference design uses LTR time axis even in Arabic).
    double x(DateTime t) => (t.difference(start).inMilliseconds / span) * size.width;
    double y(double v) => h - v.clamp(0.0, 1.0) * (h - 8) - 4;

    // Grid.
    final grid = Paint()
      ..color = AppColors.borderSoft
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final gy = 4 + (h - 8) * i / 3;
      canvas.drawLine(Offset(0, gy), Offset(size.width, gy), grid);
    }

    // Build segments split at gaps.
    final segments = <List<Offset>>[];
    var cur = <Offset>[];
    final shown = <(Offset, double, Color?)>[];
    for (final p in pts) {
      if (p.time.isBefore(start)) continue;
      if (p.value.isNaN) {
        if (cur.isNotEmpty) segments.add(cur);
        cur = <Offset>[];
        continue;
      }
      final o = Offset(x(p.time), y(p.value));
      cur.add(o);
      shown.add((o, p.value, p.marker));
    }
    if (cur.isNotEmpty) segments.add(cur);

    for (final seg in segments) {
      if (seg.length < 2) continue;
      final path = Path()..moveTo(seg.first.dx, seg.first.dy);
      for (var i = 1; i < seg.length; i++) {
        final a = seg[i - 1], b = seg[i];
        final mx = (a.dx + b.dx) / 2;
        path.cubicTo(mx, a.dy, mx, b.dy, b.dx, b.dy);
      }
      if (fill) {
        final area = Path.from(path)
          ..lineTo(seg.last.dx, h)
          ..lineTo(seg.first.dx, h)
          ..close();
        canvas.drawPath(
          area,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [color.withValues(alpha: 0.28), color.withValues(alpha: 0)],
            ).createShader(Rect.fromLTWH(0, 0, size.width, h)),
        );
      }
      canvas.drawPath(path, Paint()
        ..color = color.withValues(alpha: 0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
      canvas.drawPath(path, Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2);
    }

    // Point dots coloured by value, and markers.
    if (colorFor != null) {
      final step = (shown.length / 24).ceil().clamp(1, 1000);
      for (var i = 0; i < shown.length; i += step) {
        canvas.drawCircle(shown[i].$1, 3.2, Paint()..color = colorFor!(shown[i].$2));
      }
    }
    for (final s in shown) {
      if (s.$3 != null) {
        canvas.drawCircle(s.$1, 7, Paint()
          ..color = s.$3!.withValues(alpha: 0.5)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
        canvas.drawCircle(s.$1, 4.5, Paint()..color = s.$3!);
      }
    }

    if (axis) {
      final f = intl.DateFormat('H:mm');
      for (var i = 0; i <= 3; i++) {
        final t = start.add(Duration(milliseconds: (span * i / 3).round()));
        final tp = TextPainter(
          text: TextSpan(text: f.format(t), style: TextStyle(color: AppColors.textMuted, fontSize: 11, fontFamily: AppTheme.fontFamily)),
          textDirection: TextDirection.ltr,
        )..layout();
        final tx = (size.width * i / 3 - tp.width / 2).clamp(0.0, size.width - tp.width);
        tp.paint(canvas, Offset(tx, h + 6));
      }
    }
  }

  @override
  bool shouldRepaint(_ChartPainter o) => true;
}
