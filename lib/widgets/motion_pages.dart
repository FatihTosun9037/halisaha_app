import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'rise_in.dart';

/// Alt menü sayfalarını yerinde tutar ve aralarında "fade through" geçişi yapar:
/// ayrılan sayfa hızla söner, gelen sayfa biraz gecikmeyle birkaç piksel
/// yukarı kayarak belirir. Sayfa durduğunda hiçbir saydamlık katmanı kalmaz;
/// böylece kaydırma ve dokunma tam hızda çalışır.
///
/// [motions] eski çağrılarla uyum için durur; tüm sekmeler aynı sakin geçişi
/// kullanır.
class MotionPages extends StatefulWidget {
  const MotionPages({
    super.key,
    required this.index,
    required this.children,
    this.motions = const [],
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
    duration: const Duration(milliseconds: 260),
  )..addStatusListener((status) {
      if (status == AnimationStatus.completed && _outgoing != null) {
        setState(() => _outgoing = null);
      }
    });

  @override
  void didUpdateWidget(covariant MotionPages oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.index == _current) return;
    if (context.reduceMotion) {
      _current = widget.index;
      _outgoing = null;
      return;
    }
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
                    child: _layer(i),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _layer(int index) {
    // ColoredBox değil Material: içerideki InkWell ve ListTile dalgaları
    // en yakın Material'a çizilir; ColoredBox onları örterdi.
    final page = Material(
      color: context.palette.scaffold,
      child: widget.children[index],
    );
    if (_outgoing == null) return page;

    final v = _controller.value;
    if (index == _outgoing) {
      // İlk %35'te söner.
      final out = AppMotion.exit.transform((v / 0.35).clamp(0.0, 1.0));
      return Opacity(opacity: 1 - out, child: page);
    }
    // %25'ten sonra belirir.
    final t = AppMotion.enter.transform(((v - 0.25) / 0.75).clamp(0.0, 1.0));
    return Opacity(
      opacity: t,
      child: Transform.translate(offset: Offset(0, 8 * (1 - t)), child: page),
    );
  }
}
