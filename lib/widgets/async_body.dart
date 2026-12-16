import 'package:material_ui/material_ui.dart';

import 'design_system.dart';
import 'empty_state.dart';

class AsyncBody extends StatelessWidget {
  const AsyncBody({
    super.key,
    required this.isLoading,
    required this.errorMessage,
    required this.isEmpty,
    required this.child,
    this.emptyMessage = 'Kayıt bulunamadı.',
    this.emptyIcon = Icons.inbox_outlined,
    this.emptyWidget,
    this.onRetry,
  });

  final bool isLoading;
  final String? errorMessage;
  final bool isEmpty;
  final Widget child;
  final String emptyMessage;
  final IconData emptyIcon;
  final Widget? emptyWidget;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final Widget body;
    final String phase;
    if (isLoading) {
      phase = 'loading';
      body = const SkeletonList();
    } else if (errorMessage != null) {
      phase = 'error';
      body = EmptyState(
        icon: Icons.cloud_off_outlined,
        message: errorMessage!,
        action: onRetry == null
            ? null
            : FilledButton(
                onPressed: onRetry,
                child: const Text('Yeniden dene'),
              ),
      );
    } else if (isEmpty) {
      phase = 'empty';
      body = emptyWidget ?? EmptyState(icon: emptyIcon, message: emptyMessage);
    } else {
      phase = 'ready';
      body = child;
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 320),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: KeyedSubtree(key: ValueKey(phase), child: body),
    );
  }
}
