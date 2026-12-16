import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../widgets/match_scene.dart';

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

/// Açılış: tam ekran gece maçı sahnesi (Lottie). Top gökten düşer, oyuncu
/// karşılar, vurur, top ağlara gider. Sahne ekranı tamamen kaplar, sanal
/// kamera aksiyonu takip eder. Sahne açılış süresine sığacak şekilde
/// intro sayacına bağlı oynar; gol anında ismin üstünde "GOL!" patlar.
///
/// Animasyon dosyası [animationAsset] yolunda durur. Dosya yoksa ya da
/// açılamazsa uygulama çökmez; yerine çizilen saha logosu gösterilir.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, this.onFinished, this.progress});

  final VoidCallback? onFinished;

  /// 0–1 arası gerçek açılış adımı. Boşsa çubuk yalnızca intro süresini izler.
  final ValueNotifier<double>? progress;

  static const title = 'Halı Saha Kampüsü';
  static const introDuration = Duration(milliseconds: 4600);
  static const animationAsset = MatchScene.asset;

  /// Topun ağlara girdiği an (intro ilerlemesi olarak, 0–1).
  static const goalAt = 0.85;

  /// "Animasyonları azalt" açıkken gösterilen tek kare (vuruş anı).
  static const stillFrame = 0.44;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: SplashScreen.introDuration,
  );

  /// Yükleme çubuğunun "nefes alması" için sürekli dönen saat.
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  double _shown = 0.04;
  var _started = false;

  @override
  void initState() {
    super.initState();
    _play();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!context.reduceMotion) _pulse.repeat();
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
    _pulse.dispose();
    super.dispose();
  }

  double _target() {
    final boot = widget.progress?.value;
    if (boot != null && boot >= 1) return 1;
    final intro = _intro.value * 0.7;
    final external = boot ?? intro;
    // Çubuk dursa bile hafifçe "nefes alır".
    final creep = math.sin(_pulse.value * math.pi) * 0.03;
    return math.min(0.94, math.max(intro, external) + creep);
  }

  String _status(double value) {
    if (value >= 0.98) return 'Hazır, düdük çalıyor';
    if (value >= 0.75) return 'Kadro toplanıyor';
    if (value >= 0.35) return 'Saha hazırlanıyor';
    return 'Isınma turu';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final reduce = context.reduceMotion;
    // Sahne intro sayacıyla oynar: yükleme ne kadar sürerse sürsün
    // animasyon açılış süresine tam sığar.
    final Animation<double> scene = reduce
        ? const AlwaysStoppedAnimation(SplashScreen.stillFrame)
        : _intro;

    return Scaffold(
      backgroundColor: palette.scaffold,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Sahne bütün ekranı kaplar; sanal kamera aksiyonu takip ederek
          // sağa sola kayar. Ekran daha büyük bir resme açılan pencere gibi.
          MatchScene(progress: scene),
          // Üstte hafif, altta koyu geçiş: durum çubuğu ve yazılar okunsun.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0, 0.16, 0.55, 0.78, 1],
                colors: [
                  palette.scaffold.withValues(alpha: 0.4),
                  palette.scaffold.withValues(alpha: 0),
                  palette.scaffold.withValues(alpha: 0),
                  palette.scaffold.withValues(alpha: 0.8),
                  palette.scaffold,
                ],
              ),
            ),
          ),
          AnimatedBuilder(
            animation: Listenable.merge([
              _intro,
              _pulse,
              if (widget.progress != null) widget.progress!,
            ]),
            builder: (context, _) {
              final target = _target();
              _shown += (target - _shown) * 0.08;
              if ((target - _shown).abs() < 0.004) _shown = target;
              final goal = reduce
                  ? 0.0
                  : ((_intro.value - SplashScreen.goalAt) / 0.08).clamp(
                      0.0,
                      1.0,
                    );

              return SafeArea(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(28, 0, 28, 40),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _GoalBurst(progress: goal),
                        const SizedBox(height: 6),
                        Opacity(
                          key: const Key('splash-title-fade'),
                          opacity: 1,
                          child: Transform.scale(
                            // Gol anında isim bir kez nabız gibi atar.
                            scale: 1 + 0.06 * math.sin(goal * math.pi),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                SplashScreen.title,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: AppTheme.displayFont,
                                  color: palette.text,
                                  fontSize: 42,
                                  fontWeight: FontWeight.w700,
                                  height: 1.05,
                                  shadows: [
                                    Shadow(
                                      color: palette.ink.withValues(
                                        alpha: 0.7,
                                      ),
                                      blurRadius: 16,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          _status(_shown),
                          style: TextStyle(
                            color: palette.textSoft,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _LoadBar(value: _shown),
                        const SizedBox(height: 8),
                        Text(
                          '${(_shown * 100).round()}%',
                          style: TextStyle(
                            fontFamily: AppTheme.displayFont,
                            color: palette.mint,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Gol anında ismin üstünde beliren "GOL!" yazısı: küçükten yaylanarak
/// büyür. Gol öncesi yer tutar ama görünmez, böylece düzen kaymaz.
class _GoalBurst extends StatelessWidget {
  const _GoalBurst({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final pop = Curves.elasticOut.transform(progress);
    return SizedBox(
      height: 44,
      child: Opacity(
        opacity: progress.clamp(0.0, 1.0),
        child: Transform.scale(
          scale: 0.4 + 0.6 * pop,
          child: Text(
            'GOL!',
            style: TextStyle(
              fontFamily: AppTheme.displayFont,
              color: palette.gold,
              fontSize: 38,
              fontWeight: FontWeight.w700,
              letterSpacing: 3,
              height: 1.1,
              shadows: [
                Shadow(
                  color: palette.ink.withValues(alpha: 0.7),
                  blurRadius: 14,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Yükleme çubuğu; dolan kısmın ucunda küçük bir top yuvarlanır.
class _LoadBar extends StatelessWidget {
  const _LoadBar({required this.value});

  final double value;

  static const _width = 228.0;
  static const _ball = 14.0;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final shown = value.clamp(0.04, 1.0);
    final fill = _width * shown;
    return Semantics(
      label: 'Yükleme',
      value: '${(shown * 100).round()}%',
      child: SizedBox(
        key: const Key('splash-load-bar'),
        width: _width,
        height: _ball,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.centerLeft,
          children: [
            Container(
              height: 8,
              decoration: BoxDecoration(
                color: palette.line,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            Container(
              width: fill,
              height: 8,
              decoration: BoxDecoration(
                color: palette.mint,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            Positioned(
              left: (fill - _ball / 2).clamp(0.0, _width - _ball),
              child: Transform.rotate(
                // Kat edilen yol kadar döner (yol / yarıçap).
                angle: fill / (_ball / 2),
                child: Icon(
                  Icons.sports_soccer,
                  size: _ball,
                  color: palette.text,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
