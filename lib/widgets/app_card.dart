import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Stadyum panosu gibi düz yüzey: gölge yok, ince çizgiyle ayrılır.
///
/// Dokununca parmağın bastığı köşe hafifçe içeri göçer (3B eğilme), çizgi
/// vurgu rengine döner; bırakınca kart yaylanarak yerine oturur.
///
/// [heroTag] verilirse kartın zemini aynı etiketli bir zemine (ör. maç
/// detayının üst paneli) uçar: kart büyüyüp sayfaya dönüşmüş gibi görünür.
class AppCard extends StatefulWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
    this.margin = const EdgeInsets.only(bottom: 12),
    this.color,
    this.heroTag,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final EdgeInsets margin;
  final Color? color;
  final Object? heroTag;

  /// Eğilme açısının üst sınırı (radyan).
  static const maxTilt = 0.075;

  @override
  State<AppCard> createState() => _AppCardState();
}

class _AppCardState extends State<AppCard> {
  var _pressed = false;
  var _tilt = Offset.zero;

  void _down(PointerDownEvent event) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final local = box.globalToLocal(event.position);
    final size = box.size;
    setState(() {
      _pressed = true;
      _tilt = Offset(
        ((local.dx / size.width) * 2 - 1).clamp(-1.0, 1.0),
        ((local.dy / size.height) * 2 - 1).clamp(-1.0, 1.0),
      );
    });
  }

  void _up([PointerEvent? _]) {
    if (!_pressed) return;
    setState(() => _pressed = false);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    const radius = BorderRadius.all(Radius.circular(AppTheme.radius));
    final interactive = widget.onTap != null;
    final pressed = interactive && _pressed;
    final reduce = context.reduceMotion;

    Widget background = AnimatedContainer(
      duration: AppMotion.fast,
      curve: AppMotion.enter,
      decoration: BoxDecoration(
        color: widget.color ?? palette.surface,
        borderRadius: radius,
        border: Border.all(
          color: pressed ? palette.mint.withValues(alpha: 0.7) : palette.line,
          width: pressed ? 1.4 : 1,
        ),
      ),
    );
    if (widget.heroTag != null) {
      background = Hero(tag: widget.heroTag!, child: background);
    }

    final content = Padding(padding: widget.padding, child: widget.child);

    final card = Stack(
      children: [
        Positioned.fill(child: background),
        Material(
          type: MaterialType.transparency,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: interactive
              ? InkWell(
                  onTap: widget.onTap,
                  borderRadius: radius,
                  splashColor: palette.mint.withValues(alpha: 0.10),
                  highlightColor: palette.mint.withValues(alpha: 0.04),
                  child: content,
                )
              : content,
        ),
      ],
    );

    if (!interactive || reduce) {
      return Padding(padding: widget.margin, child: card);
    }

    return Padding(
      padding: widget.margin,
      child: Listener(
        onPointerDown: _down,
        onPointerUp: _up,
        onPointerCancel: _up,
        child: TweenAnimationBuilder<Offset>(
          tween: Tween(end: pressed ? _tilt : Offset.zero),
          // Basarken hızlı ve yumuşak; bırakınca yaylanarak geri döner.
          duration: pressed
              ? const Duration(milliseconds: 140)
              : const Duration(milliseconds: 620),
          curve: pressed ? Curves.easeOutCubic : Curves.elasticOut,
          builder: (context, tilt, child) {
            final depth = tilt.distance.clamp(0.0, 1.0);
            final matrix = Matrix4.identity()
              ..setEntry(3, 2, 0.0012)
              // Basılan nokta uzaklaşır: üst kenara basınca üst içeri göçer.
              ..rotateX(tilt.dy * AppCard.maxTilt)
              ..rotateY(-tilt.dx * AppCard.maxTilt)
              ..scaleByDouble(
                1 - depth * 0.012 - (pressed ? 0.01 : 0),
                1 - depth * 0.012 - (pressed ? 0.01 : 0),
                1,
                1,
              );
            return Transform(
              alignment: Alignment.center,
              transform: matrix,
              child: child,
            );
          },
          child: card,
        ),
      ),
    );
  }
}
