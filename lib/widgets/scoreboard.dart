import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'rolling_text.dart';

const _shortWeekdays = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];
const _shortMonths = [
  'Oca',
  'Şub',
  'Mar',
  'Nis',
  'May',
  'Haz',
  'Tem',
  'Ağu',
  'Eyl',
  'Eki',
  'Kas',
  'Ara',
];

String shortWeekday(DateTime when) => _shortWeekdays[when.weekday - 1];
String shortDay(DateTime when) => '${when.day} ${_shortMonths[when.month - 1]}';

String _clock(DateTime when) =>
    '${when.hour.toString().padLeft(2, '0')}:'
    '${when.minute.toString().padLeft(2, '0')}';

/// Yukarıdan bakılan sahanın yarı saydam tebeşir çizgileri: kenar, orta
/// çizgi, orta yuvarlak ve iki ceza sahası. Skorbord panelinin zeminidir.
class PitchLinesPainter extends CustomPainter {
  const PitchLinesPainter({required this.color, this.strokeWidth = 1.4});

  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    final inset = strokeWidth * 8;
    final field = Rect.fromLTRB(
      inset,
      inset,
      size.width - inset,
      size.height - inset,
    );
    canvas.drawRect(field, paint);
    final midX = field.center.dx;
    canvas.drawLine(Offset(midX, field.top), Offset(midX, field.bottom), paint);
    final circle = math.min(field.height * 0.32, field.width * 0.16);
    canvas.drawCircle(field.center, circle, paint);
    canvas.drawCircle(
      field.center,
      strokeWidth * 1.6,
      paint..style = PaintingStyle.fill,
    );
    paint.style = PaintingStyle.stroke;

    final boxHeight = field.height * 0.56;
    final boxWidth = field.width * 0.11;
    final boxTop = field.center.dy - boxHeight / 2;
    canvas.drawRect(
      Rect.fromLTWH(field.left, boxTop, boxWidth, boxHeight),
      paint,
    );
    canvas.drawRect(
      Rect.fromLTWH(field.right - boxWidth, boxTop, boxWidth, boxHeight),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant PitchLinesPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
}

/// Başlama saati: büyük skorbord rakamları, altında gün.
class KickoffClock extends StatelessWidget {
  const KickoffClock({
    super.key,
    required this.when,
    this.size = 30,
    this.color,
    this.subColor,
    this.crossAxisAlignment = CrossAxisAlignment.start,
  });

  final DateTime when;
  final double size;
  final Color? color;
  final Color? subColor;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: crossAxisAlignment,
      children: [
        Text(
          _clock(when),
          maxLines: 1,
          style: TextStyle(
            fontFamily: AppTheme.displayFont,
            fontSize: size,
            fontWeight: FontWeight.w700,
            height: 1,
            letterSpacing: 0.2,
            fontFeatures: const [FontFeature.tabularFigures()],
            color: color ?? palette.mint,
          ),
        ),
        SizedBox(height: size * 0.12),
        Text(
          '${shortWeekday(when)} ${shortDay(when)}',
          maxLines: 1,
          style: TextStyle(
            fontFamily: AppTheme.bodyFont,
            fontSize: (size * 0.42).clamp(12.0, 16.0),
            fontWeight: FontWeight.w600,
            height: 1.1,
            color: subColor ?? palette.textSoft,
          ),
        ),
      ],
    );
  }
}

/// Kadro doluluğu: her oyuncu yeri bir çentik. Dolu çentikler vurgu renginde.
/// Sayıyla birlikte okunur; renk tek başına anlam taşımaz.
class RosterMeter extends StatelessWidget {
  const RosterMeter({
    super.key,
    required this.joined,
    required this.capacity,
    this.fill,
    this.track,
    this.labelColor,
    this.showLabel = true,
  });

  final int joined;
  final int capacity;
  final Color? fill;
  final Color? track;
  final Color? labelColor;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final slots = capacity.clamp(1, 30);
    final filled = joined.clamp(0, slots);
    final full = filled >= slots;
    final fillColor = fill ?? (full ? palette.gold : palette.turf);
    final trackColor = track ?? palette.line;
    final duration = context.reduceMotion ? Duration.zero : AppMotion.medium;

    final meter = Semantics(
      label: '$capacity kişilik kadroda $joined oyuncu',
      child: ExcludeSemantics(
        child: SizedBox(
          height: 6,
          child: Row(
            children: [
              for (var i = 0; i < slots; i++) ...[
                if (i > 0) const SizedBox(width: 2.5),
                Expanded(
                  child: AnimatedContainer(
                    duration: duration,
                    curve: AppMotion.enter,
                    decoration: BoxDecoration(
                      color: i < filled ? fillColor : trackColor,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );

    if (!showLabel) return meter;
    return Row(
      children: [
        Expanded(child: meter),
        const SizedBox(width: 10),
        RollingText(
          '$joined/$capacity',
          style: TextStyle(
            fontFamily: AppTheme.displayFont,
            fontSize: 16,
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
            color: labelColor ?? palette.text,
          ),
        ),
      ],
    );
  }
}
