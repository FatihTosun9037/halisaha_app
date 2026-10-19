import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class AppCard extends StatefulWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
    this.margin = const EdgeInsets.only(bottom: 12),
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final EdgeInsets margin;

  @override
  State<AppCard> createState() => _AppCardState();
}

class _AppCardState extends State<AppCard> {
  var _pressed = false;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(AppTheme.radius));
    final content = Padding(padding: widget.padding, child: widget.child);

    return Padding(
      padding: widget.margin,
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
        child: Listener(
          onPointerDown: widget.onTap == null
              ? null
              : (_) => setState(() => _pressed = true),
          onPointerUp: widget.onTap == null
              ? null
              : (_) => setState(() => _pressed = false),
          onPointerCancel: widget.onTap == null
              ? null
              : (_) => setState(() => _pressed = false),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: context.palette.surface,
              borderRadius: radius,
              border: Border.fromBorderSide(BorderSide(color: context.palette.line)),
              boxShadow: [
                BoxShadow(
                  color: context.palette.shadow,
                  blurRadius: 18,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: widget.onTap == null
                  ? content
                  : InkWell(
                      onTap: widget.onTap,
                      borderRadius: radius,
                      child: content,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
