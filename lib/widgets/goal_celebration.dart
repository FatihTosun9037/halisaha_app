import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

/// Maç oluşturulunca ekranın üstünde kısa bir gol kutlaması gösterir:
/// ortada büyüyüp sönen "GOL!" yazısı ve aşağı dökülen konfeti.
/// Dokunuşları engellemez; kendiliğinden kaybolur.
/// "Animasyonları azalt" açıksa hiçbir şey göstermez.
void showGoalCelebration(BuildContext context, {String message = 'GOL!'}) {
  if (context.reduceMotion) return;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  HapticFeedback.heavyImpact();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => GoalCelebration(
      message: message,
      onDone: () {
        if (entry.mounted) entry.remove();
      },
    ),
  );
  overlay.insert(entry);
}

class GoalCelebration extends StatefulWidget {
  const GoalCelebration({super.key, required this.onDone, this.message = 'GOL!'});

  final VoidCallback onDone;
  final String message;

  static const duration = Duration(milliseconds: 2400);

  @override
  State<GoalCelebration> createState() => _GoalCelebrationState();
}

class _GoalCelebrationState extends State<GoalCelebration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: GoalCelebration.duration,
  );
  late final List<_Confetti> _pieces;

  @override
  void initState() {
    super.initState();
    final random = math.Random();
    _pieces = List.generate(90, (_) => _Confetti.random(random));
    _controller.forward().whenComplete(() {
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final colors = [
      palette.mint,
      palette.gold,
      palette.chalk,
      palette.turf,
      const Color(0xFF5B8CFF),
    ];
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value;
          // Yazı: ilk üçte birde yaylanarak büyür, sonlara doğru söner.
          final pop = Curves.elasticOut.transform((t / 0.32).clamp(0.0, 1.0));
          final fade = 1 - Curves.easeIn.transform(
            ((t - 0.72) / 0.28).clamp(0.0, 1.0),
          );
          return Stack(
            children: [
              Positioned.fill(
                child: ColoredBox(
                  color: palette.ink.withValues(
                    alpha: 0.28 * math.sin(math.pi * t.clamp(0.0, 1.0)),
                  ),
                ),
              ),
              Positioned.fill(
                child: CustomPaint(
                  painter: _ConfettiPainter(
                    pieces: _pieces,
                    t: t,
                    colors: colors,
                  ),
                ),
              ),
              Center(
                child: Opacity(
                  opacity: fade.clamp(0.0, 1.0),
                  child: Transform.scale(
                    scale: 0.3 + 0.7 * pop,
                    child: Transform.rotate(
                      angle: -0.08 * (1 - pop),
                      child: Text(
                        widget.message,
                        style: TextStyle(
                          fontFamily: AppTheme.displayFont,
                          fontSize: 96,
                          fontWeight: FontWeight.w700,
                          height: 1,
                          letterSpacing: 2,
                          color: palette.mint,
                          shadows: [
                            Shadow(
                              color: palette.ink.withValues(alpha: 0.6),
                              blurRadius: 18,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Confetti {
  _Confetti({
    required this.x,
    required this.delay,
    required this.speed,
    required this.drift,
    required this.spin,
    required this.size,
    required this.colorIndex,
    required this.round,
  });

  factory _Confetti.random(math.Random r) => _Confetti(
    x: r.nextDouble(),
    delay: r.nextDouble() * 0.25,
    speed: 0.8 + r.nextDouble() * 0.7,
    drift: (r.nextDouble() - 0.5) * 0.25,
    spin: (r.nextDouble() - 0.5) * 18,
    size: 5 + r.nextDouble() * 6,
    colorIndex: r.nextInt(5),
    round: r.nextDouble() < 0.25,
  );

  final double x;
  final double delay;
  final double speed;
  final double drift;
  final double spin;
  final double size;
  final int colorIndex;
  final bool round;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter({
    required this.pieces,
    required this.t,
    required this.colors,
  });

  final List<_Confetti> pieces;
  final double t;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final p in pieces) {
      final local = ((t - p.delay) / (1 - p.delay)).clamp(0.0, 1.0);
      if (local <= 0) continue;
      final y = -20 + local * p.speed * (size.height + 40);
      final x = (p.x + p.drift * local + math.sin(local * 8 + p.x * 10) * 0.02) *
          size.width;
      final alpha = local > 0.8 ? (1 - local) / 0.2 : 1.0;
      paint.color = colors[p.colorIndex % colors.length].withValues(
        alpha: alpha.clamp(0.0, 1.0),
      );
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.spin * local);
      if (p.round) {
        canvas.drawCircle(Offset.zero, p.size / 2, paint);
      } else {
        // Dönerken incelip kalınlaşan kâğıt şerit.
        final squash = math.cos(p.spin * local * 1.7).abs() * 0.8 + 0.2;
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset.zero,
            width: p.size,
            height: p.size * 0.5 * squash,
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter old) => old.t != t;
}
