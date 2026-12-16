import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Giriş yönü. Hepsi küçük ve sakin: en fazla birkaç piksel kayma, dönme ve
/// zıplama yok. Ayrım yalnızca yönde; göz yorulmasın diye genlik düşük.
enum MotionKind { rise, sweep, pop, drift }

/// [t] 0 iken hareket başlar, 1 iken yerinde durur.
Offset motionSlide(MotionKind kind, double t, {required bool incoming}) {
  final travel = incoming ? 1 - t : t;
  return switch (kind) {
    MotionKind.rise => Offset(0, incoming ? 30 * travel : 6 * travel),
    MotionKind.sweep => Offset(incoming ? 16 * travel : -10 * travel, 0),
    MotionKind.pop => Offset.zero,
    MotionKind.drift => Offset(
      incoming ? -12 * travel : 6 * travel,
      incoming ? 6 * travel : 0,
    ),
  };
}

double motionScale(MotionKind kind, double t, {required bool incoming}) {
  return switch (kind) {
    MotionKind.pop => incoming ? 0.96 + (0.04 * t) : 1 - (0.02 * t),
    MotionKind.rise => incoming ? 0.965 + (0.035 * t) : 1.0,
    _ => 1.0,
  };
}

/// Liste satırını bir kez belirtir: kartlar sırayla aşağıdan kayıp hafifçe
/// büyüyerek yerine oturur. Gecikme sınırlı: ekran dışındaki satırlar
/// sırada beklemez. "Animasyonları azalt" açıksa hiç hareket etmez.
class RiseIn extends StatefulWidget {
  const RiseIn({
    super.key,
    required this.index,
    required this.child,
    this.kind = MotionKind.rise,
  });

  final int index;
  final Widget child;
  final MotionKind kind;

  @override
  State<RiseIn> createState() => _RiseInState();
}

class _RiseInState extends State<RiseIn> with SingleTickerProviderStateMixin {
  static const _step = 65;
  static const _maxSteps = 7;
  static const _duration = 460;

  late final AnimationController _controller;
  late final Animation<double> _progress;
  var _started = false;

  @override
  void initState() {
    super.initState();
    final delay = widget.index.clamp(0, _maxSteps) * _step;
    final total = delay + _duration;
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: total),
    );
    _progress = CurvedAnimation(
      parent: _controller,
      curve: Interval(delay / total, 1, curve: AppMotion.enter),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (context.reduceMotion) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _progress,
      builder: (context, child) {
        final t = _progress.value;
        if (t >= 1) return child!;
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: motionSlide(widget.kind, t, incoming: true),
            child: Transform.scale(
              scale: motionScale(widget.kind, t, incoming: true),
              child: child,
            ),
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// Bir kez yumuşakça belirir (zıplamadan). Ana sayfadaki oluştur düğmesi kullanır.
class BounceIn extends StatefulWidget {
  const BounceIn({super.key, required this.child});

  final Widget child;

  @override
  State<BounceIn> createState() => _BounceInState();
}

class _BounceInState extends State<BounceIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.slow,
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _controller,
    curve: AppMotion.enter,
  );
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (context.reduceMotion) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _curve,
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.92, end: 1).animate(_curve),
        child: widget.child,
      ),
    );
  }
}
