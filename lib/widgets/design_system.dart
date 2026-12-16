import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

const wideLayoutBreakpoint = 840.0;

enum StatusTone { positive, warning, neutral, danger }

/// Küçük durum etiketi. Renk anlamı taşır, yanında nokta ile renk körleri için
/// de ayırt edilir: dolu nokta = canlı durum, boş halka = bitmiş/nötr.
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    required this.tone,
  });

  final String label;
  final StatusTone tone;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final Color color = switch (tone) {
      StatusTone.positive => palette.turf,
      StatusTone.warning => palette.gold,
      StatusTone.neutral => palette.muted,
      StatusTone.danger => palette.danger,
    };
    final filled = tone != StatusTone.neutral;

    return Container(
      padding: const EdgeInsets.fromLTRB(8, 4, 10, 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: filled ? color : Colors.transparent,
              border: filled ? null : Border.all(color: color, width: 1.4),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontFamily: AppTheme.bodyFont,
              color: color,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

/// Bölüm başlığı: skorbord yazısıyla, ince saha çizgisi uzantısıyla.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 12),
      // Flexible + Expanded boş alanı yarı yarıya böler ve çizgi kısa kalır.
      // Bu yüzden metne satırın en fazla %70'i verilir, çizgi kalanı doldurur.
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Row(
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth:
                      constraints.maxWidth * (trailing == null ? 0.7 : 0.5),
                ),
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontSize: 21,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: Container(height: 1, color: palette.line)),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
            ],
          );
        },
      ),
    );
  }
}

class QuickAction {
  const QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
}

class QuickActionGrid extends StatelessWidget {
  const QuickActionGrid({super.key, required this.actions});

  final List<QuickAction> actions;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 560 ? 4 : 2;
        return GridView.count(
          crossAxisCount: columns,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: columns == 4 ? 2.4 : 2.1,
          children: [for (final action in actions) _QuickActionButton(action)],
        );
      },
    );
  }
}

class _QuickActionButton extends StatelessWidget {
  const _QuickActionButton(this.action);

  final QuickAction action;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    const radius = BorderRadius.all(Radius.circular(AppTheme.radius));
    return Material(
      color: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: palette.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: action.onTap,
        splashColor: palette.mint.withValues(alpha: 0.08),
        highlightColor: palette.mint.withValues(alpha: 0.04),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: palette.mintSoft,
                  borderRadius: BorderRadius.circular(AppTheme.controlRadius),
                ),
                child: Icon(action.icon, color: palette.mint, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  action.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Yükleniyor iskeleti. Gerçek kartın şeklini taklit eder; parıltı yavaş ve
/// düşük kontrastlıdır ki göz yormasın. "Animasyonları azalt" açıksa durur.
class SkeletonList extends StatefulWidget {
  const SkeletonList({
    super.key,
    this.count = 4,
    this.shrinkWrap = false,
    this.padding = const EdgeInsets.fromLTRB(16, 16, 16, 24),
  });

  final int count;

  /// Başka bir listenin içindeyken true: yüksekliği içeriğe göre alır.
  final bool shrinkWrap;
  final EdgeInsets padding;

  @override
  State<SkeletonList> createState() => _SkeletonListState();
}

/// Yüklenirken gösterilen iskelet kartlar. Zemin biçilmiş çim gibi şeritli;
/// üzerinden çapraz bir projektör ışığı geçer. Kartlar sırayla belirir.
class _SkeletonListState extends State<SkeletonList>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.reduceMotion) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final placeholder = palette.text.withValues(alpha: 0.09);

    Widget bar(double widthFactor, double height) {
      return FractionallySizedBox(
        widthFactor: widthFactor,
        child: Container(
          height: height,
          decoration: BoxDecoration(
            color: placeholder,
            borderRadius: BorderRadius.circular(6),
          ),
        ),
      );
    }

    return ListView.builder(
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: widget.shrinkWrap,
      padding: widget.padding,
      itemCount: widget.count,
      itemBuilder: (context, index) {
        return TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: context.reduceMotion
              ? Duration.zero
              : Duration(milliseconds: 260 + index * 90),
          curve: AppMotion.enter,
          builder: (context, appear, child) => Opacity(
            opacity: appear,
            child: Transform.translate(
              offset: Offset(0, 14 * (1 - appear)),
              child: child,
            ),
          ),
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            height: index == 0 ? 132 : 108,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppTheme.radius),
              border: Border.all(color: palette.line),
            ),
            clipBehavior: Clip.antiAlias,
            child: CustomPaint(
              painter: GrassShimmerPainter(
                progress: _controller,
                // Her kart ışığı biraz gecikmeli alır: dalga gibi akar.
                offset: index * 0.12,
                stripeA: palette.surface,
                stripeB: Color.alphaBlend(
                  palette.mint.withValues(alpha: 0.035),
                  palette.raised,
                ),
                light: palette.mint.withValues(alpha: 0.10),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: 62,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          bar(0.6, 10),
                          const SizedBox(height: 8),
                          bar(1, 24),
                        ],
                      ),
                    ),
                    Container(
                      width: 1,
                      margin: const EdgeInsets.symmetric(horizontal: 14),
                      color: palette.line,
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          bar(0.7, 14),
                          const SizedBox(height: 10),
                          bar(0.45, 10),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              for (var i = 0; i < 8; i++) ...[
                                if (i > 0) const SizedBox(width: 3),
                                Expanded(
                                  child: Container(
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: placeholder,
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Biçilmiş çim şeritleri ve üstünden kayan çapraz ışık bandı.
class GrassShimmerPainter extends CustomPainter {
  GrassShimmerPainter({
    required this.progress,
    required this.stripeA,
    required this.stripeB,
    required this.light,
    this.offset = 0,
  }) : super(repaint: progress);

  final Animation<double> progress;
  final Color stripeA;
  final Color stripeB;
  final Color light;
  final double offset;

  static const _stripe = 26.0;

  @override
  void paint(Canvas canvas, Size size) {
    final a = Paint()..color = stripeA;
    final b = Paint()..color = stripeB;
    canvas.drawRect(Offset.zero & size, a);
    for (var i = 1; i * _stripe < size.width; i += 2) {
      canvas.drawRect(Rect.fromLTWH(i * _stripe, 0, _stripe, size.height), b);
    }

    final t = (progress.value - offset) % 1.0;
    final band = size.width * 0.45;
    final left = -band * 1.5 + (size.width + band * 3) * t;
    final rect = Rect.fromLTWH(left, -size.height, band, size.height * 3);
    final shader = LinearGradient(
      colors: [light.withValues(alpha: 0), light, light.withValues(alpha: 0)],
    ).createShader(rect);
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(0.35);
    canvas.translate(-size.width / 2, -size.height / 2);
    canvas.drawRect(rect, Paint()..shader = shader);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant GrassShimmerPainter old) =>
      old.stripeA != stripeA ||
      old.stripeB != stripeB ||
      old.light != light ||
      old.offset != offset;
}

Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Onayla',
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final palette = dialogContext.palette;
      return AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            style: destructive
                ? FilledButton.styleFrom(
                    backgroundColor: palette.danger,
                    foregroundColor:
                        Theme.of(dialogContext).brightness == Brightness.dark
                        ? palette.ink
                        : Colors.white,
                  )
                : null,
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      );
    },
  );
  return result == true;
}
