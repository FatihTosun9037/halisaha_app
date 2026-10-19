import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Yukarıdan bakılan küçük halı saha. Listelerde ve profilde durur.
class PitchBadge extends StatelessWidget {
  const PitchBadge({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return CustomPaint(
      size: Size.square(size),
      painter: _PitchBadgePainter(
        grass: dark ? const Color(0xFF0C3D28) : const Color(0xFF146B3C),
        stripe: dark ? const Color(0xFF145C3A) : const Color(0xFF1C7A46),
        line: dark ? palette.mint : const Color(0xFFEFFFF6),
      ),
    );
  }
}

class _PitchBadgePainter extends CustomPainter {
  const _PitchBadgePainter({
    required this.grass,
    required this.stripe,
    required this.line,
  });

  final Color grass;
  final Color stripe;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    final field = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        size.width * 0.12,
        size.height * 0.08,
        size.width * 0.76,
        size.height * 0.84,
      ),
      Radius.circular(size.width * 0.08),
    );
    canvas.drawRRect(field, Paint()..color = grass);
    canvas.save();
    canvas.clipRRect(field);
    final band = field.height / 6;
    for (var i = 0; i < 6; i += 2) {
      canvas.drawRect(
        Rect.fromLTWH(field.left, field.top + band * i, field.width, band),
        Paint()..color = stripe,
      );
    }
    canvas.restore();

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.045
      ..color = line;
    canvas.drawRRect(field.deflate(size.width * 0.06), stroke);
    final inner = field.deflate(size.width * 0.06);
    canvas.drawLine(
      Offset(inner.left, inner.center.dy),
      Offset(inner.right, inner.center.dy),
      stroke,
    );
    canvas.drawCircle(inner.center, inner.width * 0.16, stroke);
    canvas.drawCircle(
      inner.center,
      size.width * 0.025,
      Paint()..color = line,
    );
  }

  @override
  bool shouldRepaint(covariant _PitchBadgePainter oldDelegate) {
    return oldDelegate.grass != grass || oldDelegate.line != line;
  }
}

/// Kale çizgisi. Pozisyon satırı gibi dar yerlerde kullanılır.
class GoalMark extends StatelessWidget {
  const GoalMark({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).brightness == Brightness.dark
        ? context.palette.mint
        : context.palette.mintDeep;
    return CustomPaint(
      size: Size(size, size * 0.8),
      painter: _GoalPainter(color: color),
    );
  }
}

class _GoalPainter extends CustomPainter {
  const _GoalPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.08
      ..strokeCap = StrokeCap.round;
    final net = Paint()
      ..color = color.withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.035;
    final left = size.width * 0.12;
    final right = size.width * 0.88;
    final top = size.height * 0.12;
    final bottom = size.height * 0.92;
    canvas.drawLine(Offset(left, top), Offset(right, top), frame);
    canvas.drawLine(Offset(left, top), Offset(left, bottom), frame);
    canvas.drawLine(Offset(right, top), Offset(right, bottom), frame);
    for (var i = 1; i < 4; i++) {
      final x = left + (right - left) * i / 4;
      canvas.drawLine(Offset(x, top), Offset(x, bottom), net);
    }
    canvas.drawLine(
      Offset(left, (top + bottom) / 2),
      Offset(right, (top + bottom) / 2),
      net,
    );
  }

  @override
  bool shouldRepaint(covariant _GoalPainter oldDelegate) =>
      oldDelegate.color != color;
}
