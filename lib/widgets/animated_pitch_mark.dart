import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Kale ağzına giden şut ve yanıp sönen neon saha çizgileri.
class AnimatedPitchMark extends StatelessWidget {
  const AnimatedPitchMark({super.key, required this.turn, this.size = 148});

  /// 0 ile 1 arasında tekrarlayan tur.
  final double turn;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      width: size,
      height: size * 0.92,
      child: CustomPaint(
        painter: _GoalShotPainter(
          turn: turn,
          grass: dark ? const Color(0xFF06202A) : palette.mintDeep,
          stripe: dark ? const Color(0xFF0A3340) : const Color(0xFF4E163F),
          line: palette.gold,
          glow: palette.gold,
          post: dark ? palette.text : palette.scaffold,
        ),
      ),
    );
  }
}

class _GoalShotPainter extends CustomPainter {
  const _GoalShotPainter({
    required this.turn,
    required this.grass,
    required this.stripe,
    required this.line,
    required this.glow,
    required this.post,
  });

  final double turn;
  final Color grass;
  final Color stripe;
  final Color line;
  final Color glow;
  final Color post;

  @override
  void paint(Canvas canvas, Size size) {
    final pitch = Path()
      ..moveTo(size.width * 0.30, size.height * 0.24)
      ..lineTo(size.width * 0.70, size.height * 0.24)
      ..lineTo(size.width * 0.90, size.height * 0.94)
      ..lineTo(size.width * 0.10, size.height * 0.94)
      ..close();

    canvas.drawPath(pitch, Paint()..color = grass);
    canvas.save();
    canvas.clipPath(pitch);
    for (var i = 0; i < 6; i++) {
      if (i.isOdd) continue;
      final band = Path()
        ..moveTo(_at(size, 0, i / 6).dx, _at(size, 0, i / 6).dy)
        ..lineTo(_at(size, 1, i / 6).dx, _at(size, 1, i / 6).dy)
        ..lineTo(_at(size, 1, (i + 1) / 6).dx, _at(size, 1, (i + 1) / 6).dy)
        ..lineTo(_at(size, 0, (i + 1) / 6).dx, _at(size, 0, (i + 1) / 6).dy)
        ..close();
      canvas.drawPath(band, Paint()..color = stripe);
    }
    canvas.restore();

    _neon(canvas, pitch, 0);
    _markings(canvas, size);
    _goal(canvas, size);
    _shot(canvas, size);
  }

  Offset _at(Size size, double x, double y) {
    final left = _lerp(size.width * 0.30, size.width * 0.10, y);
    final right = _lerp(size.width * 0.70, size.width * 0.90, y);
    final top = size.height * 0.24;
    final bottom = size.height * 0.94;
    return Offset(_lerp(left, right, x), _lerp(top, bottom, y));
  }

  void _markings(Canvas canvas, Size size) {
    _neonLine(canvas, _at(size, 0, 0.5), _at(size, 1, 0.5), 0.6);
    final center = _at(size, 0.5, 0.5);
    final depth = 0.5;
    final rx = _lerp(size.width * 0.07, size.width * 0.11, depth);
    final ry = rx * 0.42;
    _neonOval(
      canvas,
      Rect.fromCenter(center: center, width: rx * 2, height: ry * 2),
      1.2,
    );
    _box(canvas, size, 0.02, 0.16, 0.30, 0.70, 1.8);
    _box(canvas, size, 0.84, 0.98, 0.22, 0.78, 2.4);
  }

  void _box(
    Canvas canvas,
    Size size,
    double y0,
    double y1,
    double x0,
    double x1,
    double phase,
  ) {
    final path = Path()
      ..moveTo(_at(size, x0, y0).dx, _at(size, x0, y0).dy)
      ..lineTo(_at(size, x1, y0).dx, _at(size, x1, y0).dy)
      ..lineTo(_at(size, x1, y1).dx, _at(size, x1, y1).dy)
      ..lineTo(_at(size, x0, y1).dx, _at(size, x0, y1).dy);
    _neon(canvas, path, phase);
  }

  void _goal(Canvas canvas, Size size) {
    final mouthLeft = _at(size, 0.38, 0);
    final mouthRight = _at(size, 0.62, 0);
    final bulge = _bulge();
    final top = size.height * 0.05 - bulge * size.height * 0.03;
    final left = Offset(mouthLeft.dx, top);
    final right = Offset(mouthRight.dx, top);
    final frame = Paint()
      ..color = post
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(2, size.width * 0.012)
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(left, mouthLeft, frame);
    canvas.drawLine(right, mouthRight, frame);
    canvas.drawLine(left, right, frame);

    final net = Paint()
      ..color = post.withValues(alpha: 0.72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.8, size.width * 0.004);
    for (var col = 1; col < 5; col++) {
      final x = col / 5;
      final a = Offset(_lerp(left.dx, right.dx, x), top);
      final b = Offset(_lerp(mouthLeft.dx, mouthRight.dx, x), mouthLeft.dy);
      final push = Offset(
        0,
        -bulge * size.height * 0.045 * math.sin(x * math.pi),
      );
      canvas.drawLine(a + push, b, net);
    }
    for (var row = 1; row < 4; row++) {
      final y = row / 4;
      final sag = bulge * size.height * 0.03 * math.sin(y * math.pi);
      canvas.drawLine(
        Offset(left.dx, _lerp(top, mouthLeft.dy, y) - sag),
        Offset(right.dx, _lerp(top, mouthRight.dy, y) - sag),
        net,
      );
    }
  }

  void _shot(Canvas canvas, Size size) {
    final fly = (turn / 0.68).clamp(0.0, 1.0);
    final eased = Curves.easeIn.transform(fly);
    final start = _at(size, 0.50, 0.82);
    final end = _at(size, 0.50, 0.02);
    final lift = math.sin(eased * math.pi) * size.height * 0.07;
    final sway = math.sin(eased * math.pi) * size.width * 0.05;
    final point = Offset(
      _lerp(start.dx, end.dx, eased) + sway,
      _lerp(start.dy, end.dy, eased) - lift,
    );
    final radius = _lerp(size.width * 0.07, size.width * 0.036, eased);
    final opacity = turn < 0.06
        ? turn / 0.06
        : turn > 0.9
        ? (1 - turn) / 0.1
        : 1.0;

    if (fly < 1) {
      for (var i = 3; i >= 1; i--) {
        final behind = (eased - i * 0.08).clamp(0.0, 1.0);
        final trail = Offset(
          _lerp(start.dx, end.dx, behind) +
              math.sin(behind * math.pi) * size.width * 0.05,
          _lerp(start.dy, end.dy, behind) -
              math.sin(behind * math.pi) * size.height * 0.07,
        );
        canvas.drawCircle(
          trail,
          radius * 0.7,
          Paint()..color = glow.withValues(alpha: opacity * 0.12 * (4 - i) / 3),
        );
      }
    }

    final shadow = _at(size, 0.5, _lerp(0.82, 0.08, eased));
    canvas.drawOval(
      Rect.fromCenter(
        center: shadow,
        width: radius * 2.2,
        height: radius * 0.7,
      ),
      Paint()
        ..color = const Color(0x66000000).withValues(alpha: 0.28 * opacity),
    );
    _soccerBall(
      canvas,
      point,
      radius,
      eased * math.pi * 2.2,
      opacity,
    );

    if (turn > 0.68) {
      final flash = ((turn - 0.68) / 0.32).clamp(0.0, 1.0);
      canvas.drawCircle(
        end,
        _lerp(radius, size.width * 0.12, flash),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = glow.withValues(alpha: (1 - flash) * 0.9),
      );
    }
  }

  void _soccerBall(
    Canvas canvas,
    Offset center,
    double radius,
    double spin,
    double opacity,
  ) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(spin);

    final bounds = Rect.fromCircle(center: Offset.zero, radius: radius);
    canvas.clipPath(Path()..addOval(bounds));

    final hide = const Color(0xFF16181B);
    final leather = const Color(0xFFF4F1EA);
    canvas.drawCircle(
      Offset.zero,
      radius,
      Paint()..color = leather.withValues(alpha: opacity),
    );

    final pentR = radius * 0.33;
    canvas.drawPath(
      _polygon(Offset.zero, pentR, 5, -math.pi / 2),
      Paint()..color = hide.withValues(alpha: opacity),
    );

    final seam = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(0.7, radius * 0.065)
      ..color = hide.withValues(alpha: opacity * 0.92);

    final edge = 2 * pentR * math.sin(math.pi / 5);
    final hexR = edge;
    final hexDist = pentR * math.cos(math.pi / 5) + hexR * math.sqrt(3) / 2;

    for (var i = 0; i < 5; i++) {
      final mid = -math.pi / 2 + (i + 0.5) * 2 * math.pi / 5;
      final hexCenter = Offset(math.cos(mid), math.sin(mid)) * hexDist;
      canvas.drawPath(
        _polygon(hexCenter, hexR, 6, mid + math.pi / 6),
        seam,
      );

      final tip = -math.pi / 2 + i * 2 * math.pi / 5;
      final rim = Offset(math.cos(tip), math.sin(tip)) * radius * 1.02;
      canvas.drawPath(
        _polygon(rim, edge * 0.78, 5, tip + math.pi),
        Paint()..color = hide.withValues(alpha: opacity * 0.95),
      );
    }

    canvas.drawCircle(
      Offset.zero,
      radius,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.42, -0.48),
          radius: 1.08,
          colors: [
            const Color(0xCCFFFFFF).withValues(alpha: 0.55 * opacity),
            const Color(0x00FFFFFF),
            const Color(0x99000000).withValues(alpha: 0.28 * opacity),
          ],
          stops: const [0.0, 0.46, 1.0],
        ).createShader(bounds),
    );
    canvas.restore();

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.6, radius * 0.06)
        ..color = hide.withValues(alpha: opacity * 0.55),
    );
  }

  Path _polygon(Offset center, double radius, int sides, double start) {
    final path = Path();
    for (var i = 0; i < sides; i++) {
      final angle = start + i * 2 * math.pi / sides;
      final point = Offset(
        center.dx + math.cos(angle) * radius,
        center.dy + math.sin(angle) * radius,
      );
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    path.close();
    return path;
  }

  double _bulge() {
    if (turn < 0.68) return 0.06 * math.sin(turn * math.pi * 4);
    final netT = ((turn - 0.68) / 0.32).clamp(0.0, 1.0);
    return math.sin(netT * math.pi);
  }

  double _pulse(double phase) {
    return 0.28 + 0.72 * (0.5 + 0.5 * math.sin(turn * math.pi * 4 + phase));
  }

  void _neon(Canvas canvas, Path path, double phase) {
    final alpha = _pulse(phase);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeJoin = StrokeJoin.round
        ..color = glow.withValues(alpha: alpha * 0.45),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeJoin = StrokeJoin.round
        ..color = line.withValues(alpha: 0.45 + alpha * 0.55),
    );
  }

  void _neonLine(Canvas canvas, Offset a, Offset b, double phase) {
    _neon(
      canvas,
      Path()
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy),
      phase,
    );
  }

  void _neonOval(Canvas canvas, Rect rect, double phase) {
    _neon(canvas, Path()..addOval(rect), phase);
  }

  double _lerp(double a, double b, double t) => a + (b - a) * t;

  @override
  bool shouldRepaint(covariant _GoalShotPainter oldDelegate) {
    return oldDelegate.turn != turn ||
        oldDelegate.grass != grass ||
        oldDelegate.line != line;
  }
}
