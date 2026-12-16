import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Yukarıdan bakılan gerçek oranlı saha (105 x 68 m). Açılışta çizgiler bir kez
/// tebeşirle çiziliyormuş gibi belirir: önce kenar, sonra orta çizgi ve
/// yuvarlak, sonra ceza sahaları; en son orta noktaya top konur. Sonra durur.
/// "Animasyonları azalt" açıksa hemen tamamlanmış hâlde çizilir.
class AnimatedPitchMark extends StatefulWidget {
  const AnimatedPitchMark({
    super.key,
    this.size = 148,
    this.duration = const Duration(milliseconds: 1500),
    this.delay = const Duration(milliseconds: 150),
  });

  /// Genişlik. Yükseklik oranla hesaplanır.
  final double size;
  final Duration duration;
  final Duration delay;

  @override
  State<AnimatedPitchMark> createState() => _AnimatedPitchMarkState();
}

class _AnimatedPitchMarkState extends State<AnimatedPitchMark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  var _started = false;
  Timer? _delay;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (context.reduceMotion) {
      _controller.value = 1;
      return;
    }
    // Timer tutulur ki ekran gecikme dolmadan kapanırsa iptal edilsin.
    _delay = Timer(widget.delay, () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _delay?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      image: true,
      label: 'Halı saha',
      child: SizedBox(
        width: widget.size,
        height: widget.size * PitchMarkPainter.aspect,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => CustomPaint(
            painter: PitchMarkPainter(
              progress: _controller.value,
              line: dark ? AppPalette.night.chalk : palette.mintDeep,
              ball: palette.gold,
            ),
          ),
        ),
      ),
    );
  }
}

/// Saha çizimini çizen ressam. [progress] 0 iken boş, 1 iken tamamdır.
class PitchMarkPainter extends CustomPainter {
  const PitchMarkPainter({
    required this.progress,
    required this.line,
    required this.ball,
    this.strokeScale = 1,
  });

  /// Yükseklik / genişlik. Kaleler için uçlarda biraz pay bırakılır.
  static const aspect = 1.62;

  final double progress;
  final Color line;
  final Color ball;
  final double strokeScale;

  // Gerçek saha ölçüleri (metre).
  static const _length = 105.0;
  static const _width = 68.0;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = math.max(1.2, size.width * 0.018) * strokeScale;
    final goalDepth = size.height * 0.035;
    final field = Rect.fromLTRB(
      stroke,
      goalDepth + stroke,
      size.width - stroke,
      size.height - goalDepth - stroke,
    );
    // Metre -> piksel.
    final mx = field.width / _width;
    final my = field.height / _length;
    double x(double m) => field.left + m * mx;
    double y(double m) => field.top + m * my;

    final cx = field.center.dx;
    final cy = field.center.dy;
    final r = 9.15 * mx;

    Path rect(double left, double top, double right, double bottom) =>
        Path()..addRect(Rect.fromLTRB(left, top, right, bottom));

    // Ceza sahası 40.32 x 16.5, kale alanı 18.32 x 5.5, kale 7.32 m.
    final boxL = x((_width - 40.32) / 2);
    final boxR = x((_width + 40.32) / 2);
    final sixL = x((_width - 18.32) / 2);
    final sixR = x((_width + 18.32) / 2);
    final goalL = x((_width - 7.32) / 2);
    final goalR = x((_width + 7.32) / 2);

    // Penaltı yayı: penaltı noktasından 9.15 m, ceza sahası dışında kalan kısım.
    final arcAngle = math.acos((16.5 - 11) / 9.15);
    Path penaltyArc(double spotY, bool top) {
      final circle = Rect.fromCircle(center: Offset(cx, spotY), radius: r);
      return Path()
        ..addArc(
          circle,
          top ? math.pi / 2 - arcAngle : -math.pi / 2 - arcAngle,
          arcAngle * 2,
        );
    }

    final corner = 1.6 * mx;
    Path corners() => Path()
      ..addArc(
        Rect.fromCircle(center: field.topLeft, radius: corner),
        0,
        math.pi / 2,
      )
      ..addArc(
        Rect.fromCircle(center: field.topRight, radius: corner),
        math.pi / 2,
        math.pi / 2,
      )
      ..addArc(
        Rect.fromCircle(center: field.bottomRight, radius: corner),
        math.pi,
        math.pi / 2,
      )
      ..addArc(
        Rect.fromCircle(center: field.bottomLeft, radius: corner),
        -math.pi / 2,
        math.pi / 2,
      );

    // (yol, başlangıç, bitiş): çizgiler sırayla ve biraz üst üste binerek çizilir.
    final segments = <(Path, double, double)>[
      (Path()..addRect(field), 0.0, 0.34),
      (
        Path()
          ..moveTo(field.left, cy)
          ..lineTo(field.right, cy),
        0.22,
        0.42,
      ),
      (
        Path()..addOval(Rect.fromCircle(center: Offset(cx, cy), radius: r)),
        0.30,
        0.55,
      ),
      (rect(boxL, field.top, boxR, y(16.5)), 0.42, 0.66),
      (rect(boxL, y(_length - 16.5), boxR, field.bottom), 0.46, 0.70),
      (rect(sixL, field.top, sixR, y(5.5)), 0.56, 0.74),
      (rect(sixL, y(_length - 5.5), sixR, field.bottom), 0.58, 0.76),
      (penaltyArc(y(11), true), 0.62, 0.80),
      (penaltyArc(y(_length - 11), false), 0.64, 0.82),
      (rect(goalL, field.top - goalDepth, goalR, field.top), 0.68, 0.84),
      (rect(goalL, field.bottom, goalR, field.bottom + goalDepth), 0.70, 0.86),
      (corners(), 0.72, 0.88),
    ];

    final paint = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    for (final (path, start, end) in segments) {
      final t = ((progress - start) / (end - start)).clamp(0.0, 1.0);
      if (t <= 0) continue;
      final eased = Curves.easeInOutCubic.transform(t);
      if (eased >= 1) {
        canvas.drawPath(path, paint);
        continue;
      }
      for (final PathMetric metric in path.computeMetrics()) {
        canvas.drawPath(metric.extractPath(0, metric.length * eased), paint);
      }
    }

    // Noktalar: penaltı noktaları ve orta nokta.
    final dots = ((progress - 0.80) / 0.08).clamp(0.0, 1.0);
    if (dots > 0) {
      final dotPaint = Paint()..color = line.withValues(alpha: line.a * dots);
      final dot = stroke * 1.1;
      canvas.drawCircle(Offset(cx, y(11)), dot, dotPaint);
      canvas.drawCircle(Offset(cx, y(_length - 11)), dot, dotPaint);
    }

    // Top orta noktaya konur: hafif büyüyüp yerine oturur, altında yumuşak ışık.
    final b = ((progress - 0.86) / 0.14).clamp(0.0, 1.0);
    if (b > 0) {
      final eased = Curves.easeOutCubic.transform(b);
      final radius = math.max(2.5, size.width * 0.045) * (0.6 + 0.4 * eased);
      canvas.drawCircle(
        Offset(cx, cy),
        radius * 2.4,
        Paint()
          ..color = ball.withValues(alpha: 0.22 * eased)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, radius * 1.4),
      );
      canvas.drawCircle(
        Offset(cx, cy),
        radius,
        Paint()..color = ball.withValues(alpha: eased),
      );
    }
  }

  @override
  bool shouldRepaint(covariant PitchMarkPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.line != line ||
      oldDelegate.ball != ball ||
      oldDelegate.strokeScale != strokeScale;
}
