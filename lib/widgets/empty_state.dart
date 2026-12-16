import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'pitch_badge.dart';

/// Boş veya hatalı liste. Simge, saha orta yuvarlağını andıran bir halkanın
/// içinde durur. Bir kez sakin şekilde belirir; sürekli süzülmez.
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
  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: AppMotion.slow,
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _enter,
    curve: AppMotion.enter,
  );
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (context.reduceMotion) {
      _enter.value = 1;
    } else {
      _enter.forward();
    }
  }

  @override
  void dispose() {
    _enter.dispose();
    super.dispose();
  }

  Widget _emblem(BuildContext context) {
    final balls = {
      Icons.sports_soccer,
      Icons.sports_soccer_outlined,
      Icons.sports_soccer_rounded,
    };
    if (balls.contains(widget.icon)) return const PitchBadge(size: 40);
    return Icon(widget.icon, color: context.palette.mint, size: 30);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
        child: FadeTransition(
          opacity: _curve,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.04),
              end: Offset.zero,
            ).animate(_curve),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: palette.surface,
                      border: Border.all(color: palette.line, width: 1.5),
                    ),
                    child: Center(
                      child: Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: palette.mintSoft,
                        ),
                        child: Center(child: _emblem(context)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (widget.title != null) ...[
                    Text(
                      widget.title!,
                      textAlign: TextAlign.center,
                      style: text.headlineSmall,
                    ),
                    const SizedBox(height: 6),
                  ],
                  Text(
                    widget.message,
                    textAlign: TextAlign.center,
                    style: text.bodyMedium,
                  ),
                  if (widget.action != null) ...[
                    const SizedBox(height: 18),
                    widget.action!,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
