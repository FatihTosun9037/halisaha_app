import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/animated_pitch_mark.dart';

/// Completes once the first frame is actually on screen. Falls back after
/// [fallback] where the engine never reports frame timings.
Future<void> firstFrameShown({
  Duration fallback = const Duration(seconds: 10),
}) {
  final binding = WidgetsBinding.instance;
  if (binding.firstFrameRasterized) return Future.value();
  return binding.waitUntilFirstFrameRasterized.timeout(
    fallback,
    onTimeout: () {},
  );
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, this.onFinished, this.progress});

  final VoidCallback? onFinished;

  /// 0–1 arası gerçek açılış adımı. Boşsa çubuk yalnızca intro süresini izler.
  final ValueNotifier<double>? progress;

  static const title = 'Halı Saha Kampüsü';
  static const introDuration = Duration(milliseconds: 4600);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: SplashScreen.introDuration,
  );
  late final AnimationController _glow = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
  );
  double _shown = 0.04;

  @override
  void initState() {
    super.initState();
    _glow.repeat();
    _play();
  }

  Future<void> _play() async {
    await firstFrameShown();
    if (!mounted) return;
    await _intro.forward();
    if (mounted) widget.onFinished?.call();
  }

  @override
  void dispose() {
    _intro.dispose();
    _glow.dispose();
    super.dispose();
  }

  double _target() {
    final boot = widget.progress?.value;
    if (boot != null && boot >= 1) return 1;
    final intro = _intro.value * 0.7;
    final external = boot ?? intro;
    final creep = (0.5 + 0.5 * math.sin(_glow.value * 2 * math.pi)) * 0.035;
    return math.min(0.94, math.max(intro, external) + creep);
  }

  String _status(double value) {
    if (value >= 0.98) return 'Hazır';
    if (value >= 0.75) return 'Bağlantı kuruluyor';
    if (value >= 0.35) return 'Saha yükleniyor';
    return 'Arayüz hazırlanıyor';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      backgroundColor: palette.scaffold,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              palette.mint.withValues(alpha: 0.16),
              palette.scaffold,
              palette.scaffold,
            ],
          ),
        ),
        child: AnimatedBuilder(
          animation: Listenable.merge([
            _intro,
            _glow,
            if (widget.progress != null) widget.progress!,
          ]),
          builder: (context, _) {
            final target = _target();
            _shown += (target - _shown) * 0.08;
            if ((target - _shown).abs() < 0.004) _shown = target;
            final drift = math.sin(_glow.value * 2 * math.pi);

            return Stack(
              children: [
                _GlowOrb(
                  alignment: Alignment(-0.8, -0.72 + drift * 0.04),
                  color: palette.sky,
                  diameter: 180,
                ),
                _GlowOrb(
                  alignment: Alignment(0.9, 0.15 - drift * 0.05),
                  color: palette.clay,
                  diameter: 150,
                ),
                _GlowOrb(
                  alignment: Alignment(-0.2, 0.85 + drift * 0.03),
                  color: palette.mint,
                  diameter: 200,
                ),
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Transform.scale(
                          scale:
                              (0.86 +
                                      0.14 *
                                          Curves.easeOutBack
                                              .transform(_intro.value)
                                              .clamp(0.0, 1.12))
                                  .toDouble(),
                          child: AnimatedPitchMark(
                            turn: _glow.value,
                            size: 168,
                          ),
                        ),
                        const SizedBox(height: 22),
                        Opacity(
                          key: const Key('splash-title-fade'),
                          opacity: 1,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              SplashScreen.title,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: palette.text,
                                fontSize: 36,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.2,
                                height: 1.15,
                                shadows: [
                                  Shadow(
                                    color: palette.gold.withValues(alpha: 0.55),
                                    blurRadius: 18,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 22),
                        Text(
                          _status(_shown),
                          style: TextStyle(
                            color: palette.textSoft,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _LoadBar(value: _shown, shimmer: _glow.value),
                        const SizedBox(height: 8),
                        Text(
                          '${(_shown * 100).round()}%',
                          style: TextStyle(
                            color: palette.mint,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _GlowOrb extends StatelessWidget {
  const _GlowOrb({
    required this.alignment,
    required this.color,
    required this.diameter,
  });

  final Alignment alignment;
  final Color color;
  final double diameter;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: Container(
        width: diameter,
        height: diameter,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color.withValues(alpha: 0.28), color.withValues(alpha: 0)],
          ),
        ),
      ),
    );
  }
}

class _LoadBar extends StatelessWidget {
  const _LoadBar({required this.value, required this.shimmer});

  final double value;
  final double shimmer;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final shown = value.clamp(0.04, 1.0);
    return Semantics(
      label: 'Yükleme',
      value: '${(shown * 100).round()}%',
      child: SizedBox(
        key: const Key('splash-load-bar'),
        width: 228,
        height: 8,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: ColoredBox(
            color: palette.line,
            child: Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: shown,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment(-1.2 + shimmer * 2.4, 0),
                      end: Alignment(-0.2 + shimmer * 2.4, 0),
                      colors: [
                        palette.sky,
                        palette.mint,
                        palette.gold,
                        palette.mint,
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: palette.mint.withValues(alpha: 0.7),
                        blurRadius: 12,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
