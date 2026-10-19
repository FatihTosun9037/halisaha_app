import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Her sekmenin listesi farklı bir giriş kullanır.
enum MotionKind { rise, sweep, pop, drift }

/// [t] 0 iken hareket başlar, 1 iken yerinde durur.
Offset motionSlide(MotionKind kind, double t, {required bool incoming}) {
  final travel = incoming ? 1 - t : t;
  return switch (kind) {
    MotionKind.rise => Offset(0, incoming ? 40 * travel : 22 * travel),
    MotionKind.sweep => Offset(incoming ? 64 * travel : -40 * travel, 0),
    MotionKind.pop => Offset.zero,
    MotionKind.drift => Offset(
      incoming ? -36 * travel : 22 * travel,
      incoming ? 14 * travel : 0,
    ),
  };
}

double motionScale(MotionKind kind, double t, {required bool incoming}) {
  return switch (kind) {
    MotionKind.pop => incoming ? 0.82 + (0.18 * t) : 1 - (0.1 * t),
    MotionKind.rise => incoming ? 0.94 + (0.06 * t) : 1,
    MotionKind.sweep => incoming ? 0.97 + (0.03 * t) : 1,
    MotionKind.drift => 1,
  };
}

/// Fades and slides a list row in once. The delay is capped so later rows
/// do not wait on the ones already off-screen.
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
  static const _step = 45;
  static const _maxSteps = 6;
  static const _duration = 420;

  late final AnimationController _controller;
  late final Animation<double> _progress;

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
      curve: Interval(delay / total, 1, curve: Curves.easeOutCubic),
    );
    _controller.forward();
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
        final settle = math.sin(t * math.pi) * (1 - t);
        final tilt = switch (widget.kind) {
          MotionKind.sweep => (1 - t) * 0.045,
          MotionKind.drift => (1 - t) * -0.03,
          MotionKind.pop => settle * 0.04,
          MotionKind.rise => 0.0,
        };
        return Opacity(
          opacity: t.clamp(0, 1),
          child: Transform.translate(
            offset: motionSlide(widget.kind, t, incoming: true),
            child: Transform.rotate(
              angle: tilt,
              child: Transform.scale(
                scale: motionScale(widget.kind, t, incoming: true) +
                    (widget.kind == MotionKind.pop ? settle * 0.05 : 0),
                child: child,
              ),
            ),
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// Bir kez zıplayarak belirir. Ana sayfadaki oluştur düğmesi bunu kullanır.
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
    duration: const Duration(milliseconds: 620),
  );

  @override
  void initState() {
    super.initState();
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutBack,
    );
    return AnimatedBuilder(
      animation: curved,
      builder: (context, child) {
        final scale = curved.value.clamp(0.0, 1.12);
        return Transform.scale(scale: scale, child: child);
      },
      child: widget.child,
    );
  }
}
