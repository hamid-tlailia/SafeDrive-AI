import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// Vector night-highway scene (city skyline, glowing lanes, tail lights) that
/// recreates the photographic header of the reference without bundling
/// third-party imagery.
class RoadScene extends StatelessWidget {
  const RoadScene({super.key, Color? laneColor, this.showCar = true, this.tint, this.horizonAt = 0.52})
    // ignore: prefer_initializing_formals
    : _laneColor = laneColor;
  final Color? _laneColor;
  Color get laneColor => _laneColor ?? AppColors.cyan;
  final bool showCar;
  final Color? tint;

  /// Horizon height as a fraction of the scene (0.52 for a header; lower
  /// for a full-screen background, so the road runs down the whole page).
  final double horizonAt;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(painter: _RoadPainter(laneColor, showCar, tint, horizonAt), size: Size.infinite),
  );
}

/// The car on the dashboard road: the real car picture
/// (see assets/images/LICENSE-car_rear.md) with a soft shadow under the
/// wheels. Laid out in the page column (it takes its own space), so it can
/// never cover the title or the ring at any text size.
class RoadCar extends StatelessWidget {
  const RoadCar({super.key, this.width = 150});
  final double width;

  @override
  Widget build(BuildContext context) {
    final h = width * 291 / 359;
    return SizedBox(
      width: width,
      height: h,
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: [
          Positioned(
            left: width * 0.04,
            right: width * 0.04,
            bottom: -h * 0.06,
            height: h * 0.22,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.all(Radius.elliptical(width, h * 0.22)),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.7), blurRadius: 10)],
              ),
            ),
          ),
          Image.asset(
            'assets/images/car_rear.png',
            key: const ValueKey('road-car'),
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) => FittedBox(
              child: Icon(Icons.directions_car_filled_rounded, color: Colors.white.withValues(alpha: 0.9)),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoadPainter extends CustomPainter {
  _RoadPainter(this.lane, this.car, this.tint, this.horizonAt);
  final Color lane;
  final bool car;
  final Color? tint;
  final double horizonAt;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final horizon = h * horizonAt;
    // Skyline proportions follow the header design, whatever the scene height.
    final sh = horizon / 0.52;
    // Sky.
    canvas.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFF071530),
            Color.lerp(const Color(0xFF13306A), tint, tint == null ? 0 : 0.45)!,
            const Color(0xFF050B1A),
          ],
          stops: const [0, 0.5, 1],
        ).createShader(Offset.zero & s),
    );
    // Horizon glow.
    canvas.drawCircle(
      Offset(w / 2, horizon),
      w * 0.45,
      Paint()
        ..color = (tint ?? AppColors.blue).withValues(alpha: 0.28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 40),
    );
    // Skyline (deterministic pseudo-random buildings).
    final rnd = math.Random(7);
    final bPaint = Paint()..color = const Color(0xFF0A1734);
    final winPaint = Paint()..color = const Color(0xFFFFD58A).withValues(alpha: 0.55);
    var x = 0.0;
    while (x < w) {
      final bw = 10 + rnd.nextDouble() * 22;
      final distCenter = ((x + bw / 2) - w / 2).abs() / (w / 2);
      final bh = (sh * 0.08) + rnd.nextDouble() * sh * 0.22 * (0.5 + distCenter);
      final r = Rect.fromLTWH(x, horizon - bh, bw, bh);
      canvas.drawRect(r, bPaint);
      for (var wy = r.top + 4; wy < r.bottom - 4; wy += 6) {
        for (var wx = r.left + 3; wx < r.right - 3; wx += 5) {
          if (rnd.nextDouble() < 0.18) canvas.drawRect(Rect.fromLTWH(wx, wy, 1.6, 2), winPaint);
        }
      }
      x += bw + rnd.nextDouble() * 3;
    }
    // Road.
    final vp = Offset(w / 2, horizon);
    final road = Path()
      ..moveTo(vp.dx - 6, vp.dy)
      ..lineTo(vp.dx + 6, vp.dy)
      ..lineTo(w * 1.05, h)
      ..lineTo(-w * 0.05, h)
      ..close();
    canvas.drawPath(
      road,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0B1630), Color(0xFF050A16)],
        ).createShader(Rect.fromLTWH(0, horizon, w, h - horizon)),
    );
    // Lane edges (glowing).
    void glowLine(Offset a, Offset b, Color c, double wd) {
      canvas.drawLine(
        a,
        b,
        Paint()
          ..color = c.withValues(alpha: 0.6)
          ..strokeWidth = wd * 3
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
      canvas.drawLine(
        a,
        b,
        Paint()
          ..color = c
          ..strokeWidth = wd,
      );
    }

    glowLine(Offset(vp.dx - 4, vp.dy), Offset(-w * 0.02, h), lane, 2.2);
    glowLine(Offset(vp.dx + 4, vp.dy), Offset(w * 1.02, h), lane, 2.2);
    // Dashed centre lines.
    for (final side in [-1.0, 1.0]) {
      for (var i = 0; i < 7; i++) {
        final t0 = math.pow(i / 7, 1.8).toDouble();
        final t1 = math.pow((i + 0.45) / 7, 1.8).toDouble();
        final a = Offset(vp.dx + side * w * 0.17 * t0, vp.dy + (h - vp.dy) * t0);
        final b = Offset(vp.dx + side * w * 0.17 * t1, vp.dy + (h - vp.dy) * t1);
        canvas.drawLine(
          a,
          b,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.45)
            ..strokeWidth = 1 + 2 * t1,
        );
      }
    }
    // Speed streaks.
    for (var i = 0; i < 10; i++) {
      final t = 0.2 + rnd.nextDouble() * 0.8;
      final side = i.isEven ? -1 : 1;
      final a = Offset(vp.dx + side * w * 0.42 * t, vp.dy + (h - vp.dy) * t);
      final b = Offset(vp.dx + side * w * 0.55 * (t + 0.15), vp.dy + (h - vp.dy) * (t + 0.15));
      canvas.drawLine(
        a,
        b,
        Paint()
          ..color = (i % 3 == 0 ? AppColors.red : lane).withValues(alpha: 0.35)
          ..strokeWidth = 1.2,
      );
    }
    if (car) _car(canvas, Offset(w / 2, h * 0.78), w * 0.42);
  }

  void _car(Canvas canvas, Offset c, double cw) {
    final ch = cw * 0.42;
    final body = RRect.fromRectAndCorners(
      Rect.fromCenter(center: c, width: cw, height: ch * 0.55),
      topLeft: Radius.circular(ch * 0.25),
      topRight: Radius.circular(ch * 0.25),
      bottomLeft: Radius.circular(ch * 0.12),
      bottomRight: Radius.circular(ch * 0.12),
    );
    // Shadow.
    canvas.drawOval(
      Rect.fromCenter(center: c.translate(0, ch * 0.32), width: cw * 1.1, height: ch * 0.22),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.7)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    // Cabin.
    final cabin = Path()
      ..moveTo(c.dx - cw * 0.32, c.dy - ch * 0.22)
      ..quadraticBezierTo(c.dx - cw * 0.26, c.dy - ch * 0.62, c.dx - cw * 0.1, c.dy - ch * 0.64)
      ..lineTo(c.dx + cw * 0.1, c.dy - ch * 0.64)
      ..quadraticBezierTo(c.dx + cw * 0.26, c.dy - ch * 0.62, c.dx + cw * 0.32, c.dy - ch * 0.22)
      ..close();
    canvas.drawPath(cabin, Paint()..color = const Color(0xFF2A3550));
    canvas.drawPath(
      Path()
        ..moveTo(c.dx - cw * 0.25, c.dy - ch * 0.26)
        ..quadraticBezierTo(c.dx - cw * 0.21, c.dy - ch * 0.56, c.dx - cw * 0.08, c.dy - ch * 0.57)
        ..lineTo(c.dx + cw * 0.08, c.dy - ch * 0.57)
        ..quadraticBezierTo(c.dx + cw * 0.21, c.dy - ch * 0.56, c.dx + cw * 0.25, c.dy - ch * 0.26)
        ..close(),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF5E7AA8), Color(0xFF1A2640)],
        ).createShader(Rect.fromCenter(center: c.translate(0, -ch * 0.4), width: cw * 0.5, height: ch * 0.35)),
    );
    canvas.drawRRect(
      body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF6B7891), Color(0xFF1C2333)],
        ).createShader(body.outerRect),
    );
    // Tail-light bar.
    final tl = Rect.fromCenter(center: c.translate(0, -ch * 0.08), width: cw * 0.86, height: ch * 0.07);
    canvas.drawRect(
      tl.inflate(4),
      Paint()
        ..color = AppColors.red.withValues(alpha: 0.7)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.drawRRect(RRect.fromRectAndRadius(tl, const Radius.circular(3)), Paint()..color = const Color(0xFFFF4A4A));
    // Wheels.
    for (final dx in [-0.36, 0.36]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: c.translate(cw * dx, ch * 0.28), width: cw * 0.13, height: ch * 0.18),
          const Radius.circular(4),
        ),
        Paint()..color = const Color(0xFF0B0F18),
      );
    }
  }

  @override
  bool shouldRepaint(_RoadPainter o) => o.lane != lane || o.car != car || o.tint != tint || o.horizonAt != horizonAt;
}

/// App logo: glowing shield containing a car and road.
class ShieldLogo extends StatelessWidget {
  // ignore: prefer_initializing_formals
  const ShieldLogo({super.key, this.size = 96, Color? color}) : _color = color;
  final double size;
  final Color? _color;
  Color get color => _color ?? AppColors.cyan;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Stack(
      alignment: Alignment.center,
      children: [
        CustomPaint(size: Size.square(size), painter: _ShieldPainter(color)),
        Padding(
          padding: EdgeInsets.only(bottom: size * 0.08),
          child: Icon(Icons.directions_car_filled_rounded, size: size * 0.42, color: Colors.white),
        ),
      ],
    ),
  );
}

class _ShieldPainter extends CustomPainter {
  _ShieldPainter(this.color);
  final Color color;

  Path shield(Size s, double inset) {
    final w = s.width, h = s.height;
    return Path()
      ..moveTo(w / 2, inset)
      ..quadraticBezierTo(w * 0.72, h * 0.12, w - inset, h * 0.16)
      ..lineTo(w - inset, h * 0.46)
      ..quadraticBezierTo(w - inset, h * 0.78, w / 2, h - inset)
      ..quadraticBezierTo(inset, h * 0.78, inset, h * 0.46)
      ..lineTo(inset, h * 0.16)
      ..quadraticBezierTo(w * 0.28, h * 0.12, w / 2, inset)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size s) {
    final outer = shield(s, s.width * 0.06);
    canvas.drawPath(
      outer,
      Paint()
        ..color = color.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = s.width * 0.09
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.drawPath(
      outer,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0D2E55), Color(0xFF07152C)],
        ).createShader(Offset.zero & s),
    );
    canvas.drawPath(
      outer,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = s.width * 0.045,
    );
    // Road curve under the car.
    final road = Path()
      ..moveTo(s.width * 0.36, s.height * 0.86)
      ..quadraticBezierTo(s.width * 0.48, s.height * 0.7, s.width * 0.66, s.height * 0.64);
    canvas.drawPath(
      road,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = s.width * 0.05,
    );
  }

  @override
  bool shouldRepaint(_ShieldPainter o) => o.color != color;
}

/// Two cars meeting with an impact burst (crash screen).
class CrashIllustration extends StatelessWidget {
  const CrashIllustration({super.key, this.height = 160});
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(child: CustomPaint(painter: _BurstPainter())),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          textDirection: TextDirection.ltr,
          children: [
            Transform.rotate(
              angle: 0.08,
              child: Icon(Icons.directions_car_filled_rounded, size: height * 0.62, color: const Color(0xFF8E9BB8)),
            ),
            SizedBox(width: height * 0.02),
            Transform(
              alignment: Alignment.center,
              transform: Matrix4.diagonal3Values(-1, 1, 1),
              child: Icon(Icons.directions_car_filled_rounded, size: height * 0.62, color: const Color(0xFFB6BCCB)),
            ),
          ],
        ),
      ],
    ),
  );
}

class _BurstPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero).translate(0, -s.height * 0.05);
    canvas.drawCircle(
      c,
      s.height * 0.45,
      Paint()
        ..color = AppColors.orange.withValues(alpha: 0.45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 30),
    );
    final p = Path();
    const n = 14;
    for (var i = 0; i <= n * 2; i++) {
      final a = i * math.pi / n;
      final r = (i.isEven ? 0.42 : 0.18) * s.height;
      final pt = c + Offset(math.cos(a) * r, math.sin(a) * r);
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    canvas.drawPath(
      p,
      Paint()
        ..shader = RadialGradient(
          colors: [Colors.white, AppColors.amber, AppColors.orangeDeep, Color(0x00FF3B3B)],
          stops: const [0, 0.25, 0.6, 1],
        ).createShader(Rect.fromCircle(center: c, radius: s.height * 0.42)),
    );
  }

  @override
  bool shouldRepaint(_BurstPainter oldDelegate) => false;
}
