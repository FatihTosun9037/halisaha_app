import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

class MotionNavItem {
  const MotionNavItem({required this.icon, required this.label});

  final IconData icon;
  final String label;
}

/// Alt menü. Seçili sekmenin simgesinin arkasında bir hap belirir ve yeni
/// sekmeye kayar. Menünün üst çizgisinde küçük bir top, seçili sekmeye
/// kat ettiği yol kadar dönerek yuvarlanır.
class MotionNavBar extends StatelessWidget {
  const MotionNavBar({
    super.key,
    required this.index,
    required this.items,
    required this.onTap,
  });

  final int index;
  final List<MotionNavItem> items;
  final ValueChanged<int> onTap;

  static const _pillWidth = 56.0;
  static const _pillHeight = 32.0;
  static const _ball = 16.0;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final reduce = context.reduceMotion;
    final duration = reduce ? Duration.zero : AppMotion.medium;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(top: BorderSide(color: palette.line)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 66,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final slot = constraints.maxWidth / items.length;
              final ballLeft = slot * index + (slot - _ball) / 2;
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  AnimatedPositioned(
                    duration: duration,
                    curve: AppMotion.move,
                    left: slot * index + (slot - _pillWidth) / 2,
                    width: _pillWidth,
                    top: 8,
                    height: _pillHeight,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: palette.mintSoft,
                        borderRadius: BorderRadius.circular(_pillHeight / 2),
                        border: Border.all(
                          color: palette.mint.withValues(alpha: 0.35),
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (var i = 0; i < items.length; i++)
                        Expanded(
                          child: _NavButton(
                            item: items[i],
                            selected: i == index,
                            duration: duration,
                            onTap: () => onTap(i),
                          ),
                        ),
                    ],
                  ),
                  // Top üst çizginin üstünde durur; sekme değişince oraya
                  // yuvarlanır. Uzun yolda daha çok döner.
                  TweenAnimationBuilder<double>(
                    tween: Tween(end: ballLeft),
                    duration: reduce
                        ? Duration.zero
                        : const Duration(milliseconds: 560),
                    curve: Curves.easeOutCubic,
                    builder: (context, left, child) => Positioned(
                      left: left,
                      top: -_ball + 1,
                      child: Transform.rotate(
                        angle: left / (_ball / 2),
                        child: child,
                      ),
                    ),
                    child: IgnorePointer(
                      child: Icon(
                        Icons.sports_soccer,
                        size: _ball,
                        color: palette.mint,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.item,
    required this.selected,
    required this.duration,
    required this.onTap,
  });

  final MotionNavItem item;
  final bool selected;
  final Duration duration;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final color = selected ? palette.mint : palette.muted;
    return Semantics(
      selected: selected,
      button: true,
      label: item.label,
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: 32,
        highlightColor: Colors.transparent,
        splashColor: palette.mint.withValues(alpha: 0.10),
        child: Column(
          children: [
            const SizedBox(height: 8),
            SizedBox(
              height: 32,
              child: Center(
                child: AnimatedScale(
                  scale: selected ? 1.12 : 1,
                  duration: duration,
                  curve: AppMotion.enter,
                  child: TweenAnimationBuilder<Color?>(
                    tween: ColorTween(end: color),
                    duration: duration,
                    curve: AppMotion.enter,
                    builder: (context, value, _) =>
                        Icon(item.icon, color: value, size: 22),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            AnimatedDefaultTextStyle(
              duration: duration,
              curve: AppMotion.enter,
              style: TextStyle(
                fontFamily: AppTheme.bodyFont,
                color: selected ? palette.text : palette.muted,
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
              child: Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
