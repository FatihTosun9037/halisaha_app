import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'pitch_badge.dart';

class EmptyState extends StatefulWidget {
  const EmptyState({
    super.key,
    required this.message,
    required this.icon,
    this.title,
    this.action,
  });

  final String message;
  final IconData icon;
  final String? title;
  final Widget? action;

  @override
  State<EmptyState> createState() => _EmptyStateState();
}

class _EmptyStateState extends State<EmptyState>
    with SingleTickerProviderStateMixin {
  late final AnimationController _float = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  Widget _emblem(BuildContext context) {
    final balls = {
      Icons.sports_soccer,
      Icons.sports_soccer_outlined,
      Icons.sports_soccer_rounded,
    };
    if (balls.contains(widget.icon)) return const PitchBadge(size: 42);
    return Icon(widget.icon, color: context.palette.mint, size: 34);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedBuilder(
              animation: _float,
              builder: (context, child) {
                final wave = Curves.easeInOut.transform(_float.value);
                return Transform.translate(
                  offset: Offset(0, -7 * wave),
                  child: Transform.scale(
                    scale: 0.96 + (0.06 * wave),
                    child: child,
                  ),
                );
              },
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: context.palette.mint.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: _emblem(context),
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (widget.title != null) ...[
              Text(
                widget.title!,
                textAlign: TextAlign.center,
                style: text.titleLarge,
              ),
              const SizedBox(height: 8),
            ],
            Text(
              widget.message,
              textAlign: TextAlign.center,
              style: text.bodyLarge?.copyWith(color: context.palette.muted),
            ),
            if (widget.action != null) ...[
              const SizedBox(height: 16),
              widget.action!,
            ],
          ],
        ),
      ),
    );
  }
}
