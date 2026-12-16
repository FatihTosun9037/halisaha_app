import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'animated_pitch_mark.dart';

/// Küçük saha rozeti: koyu çim karo üstünde tebeşir saha çizimi ve sarı top.
/// Açılıştaki işaretle aynı çizim, hareketsiz.
class PitchBadge extends StatelessWidget {
  const PitchBadge({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: palette.mintDeep,
        borderRadius: BorderRadius.circular(size * 0.26),
      ),
      alignment: Alignment.center,
      child: SizedBox(
        width: size * 0.46,
        height: size * 0.46 * PitchMarkPainter.aspect,
        child: CustomPaint(
          painter: PitchMarkPainter(
            progress: 1,
            line: AppPalette.night.chalk.withValues(alpha: 0.9),
            ball: AppPalette.night.gold,
            strokeScale: 0.9,
          ),
        ),
      ),
    );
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
