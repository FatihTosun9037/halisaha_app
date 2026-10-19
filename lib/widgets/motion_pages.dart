import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'rise_in.dart';

/// Alt menü sayfalarını yerinde tutar. Görünen sayfa kendi hareketiyle girer,
/// ayrılan sayfa aynı hareketin tersiyle kaybolur.
class MotionPages extends StatefulWidget {
  const MotionPages({
    super.key,
    required this.index,
    required this.motions,
    required this.children,
  });

  final int index;
  final List<MotionKind> motions;
  final List<Widget> children;

  @override
  State<MotionPages> createState() => _MotionPagesState();
}

class _MotionPagesState extends State<MotionPages>
    with SingleTickerProviderStateMixin {
  late int _current = widget.index;
  int? _outgoing;
  late final List<GlobalKey> _keys = List.generate(
    widget.children.length,
    (_) => GlobalKey(),
  );
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
  )..addStatusListener((status) {
      if (status == AnimationStatus.completed && _outgoing != null) {
        setState(() => _outgoing = null);
      }
    });

  @override
  void didUpdateWidget(covariant MotionPages oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.index == _current) return;
    _outgoing = _current;
    _current = widget.index;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = Curves.easeOutCubic.transform(_controller.value);
        final spring = Curves.easeOutBack.transform(_controller.value);
        final order = <int>[
          for (var i = 0; i < widget.children.length; i++)
            if (i != _current && i != _outgoing) i,
          ?_outgoing,
          _current,
        ];
        return Stack(
          fit: StackFit.expand,
          children: [
            for (final i in order)
              Offstage(
                key: _keys[i],
                offstage: i != _current && i != _outgoing,
                child: TickerMode(
                  enabled: i == _current || i == _outgoing,
                  child: IgnorePointer(
                    ignoring: i != _current,
                    child: _layer(i, t, spring),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _layer(int index, double t, double spring) {
    final incoming = index == _current;
    final settled = _outgoing == null;
    final kind = widget.motions[index];
    final opacity = settled ? 1.0 : (incoming ? t : 1 - t);
    final depth = settled ? 0.0 : (incoming ? 1 - t : t);
    final tiltY = kind == MotionKind.sweep ? depth * 0.08 : 0.0;
    final tiltX = kind == MotionKind.rise ? depth * 0.05 : 0.0;
    final bounce = incoming ? spring.clamp(0.86, 1.04).toDouble() : 1.0;
    final scale = settled
        ? 1.0
        : motionScale(kind, t, incoming: incoming) * bounce;
    return Opacity(
      opacity: opacity.clamp(0, 1),
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.0012)
          ..rotateY(tiltY)
          ..rotateX(tiltX),
        child: Transform.translate(
          offset: settled
              ? Offset.zero
              : motionSlide(kind, t, incoming: incoming),
          child: Transform.scale(
            scale: scale,
            child: ColoredBox(
              color: context.palette.scaffold,
              child: widget.children[index],
            ),
          ),
        ),
      ),
    );
  }
}
