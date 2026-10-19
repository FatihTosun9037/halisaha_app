import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class MotionNavItem {
  const MotionNavItem({required this.icon, required this.label});

  final IconData icon;
  final String label;
}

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

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.palette.ink,
      elevation: 12,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final slot = constraints.maxWidth / items.length;
              return Stack(
                children: [
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 340),
                    curve: Curves.easeOutBack,
                    left: slot * index + 10,
                    width: slot - 20,
                    top: 8,
                    height: 48,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: (Theme.of(context).brightness == Brightness.dark
                                ? context.palette.mint
                                : context.palette.gold)
                            .withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(16),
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
                            onTap: () => onTap(i),
                          ),
                        ),
                    ],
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
    required this.onTap,
  });

  final MotionNavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final color = selected
        ? (dark ? context.palette.mint : context.palette.gold)
        : (dark ? context.palette.muted : context.palette.mintSoft);
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedScale(
            scale: selected ? 1.16 : 1,
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutBack,
            child: Icon(item.icon, color: color, size: 24),
          ),
          const SizedBox(height: 2),
          AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 220),
            style: TextStyle(
              color: color,
              fontSize: selected ? 12 : 11,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
            ),
            child: Text(item.label),
          ),
        ],
      ),
    );
  }
}
