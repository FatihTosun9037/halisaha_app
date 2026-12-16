import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Skorbord gibi dönen yazı. Değişen her karakter kendi hücresinde aşağıdan
/// yukarı kayarak yenisine döner; değişmeyenler yerinde kalır. Rakamlar için
/// tabular figür kullanılır ki genişlik oynamasın.
///
/// "Animasyonları azalt" açıksa metin anında değişir.
class RollingText extends StatelessWidget {
  const RollingText(
    String this._text, {
    super.key,
    this.style,
    this.duration = const Duration(milliseconds: 360),
  }) : _number = null;

  /// Sayı için kısayol.
  const RollingText.number(
    int this._number, {
    super.key,
    this.style,
    this.duration = const Duration(milliseconds: 360),
  }) : _text = null;

  final String? _text;
  final int? _number;
  final TextStyle? style;
  final Duration duration;

  /// Gösterilen metin.
  String get text => _text ?? '$_number';

  @override
  Widget build(BuildContext context) {
    final base = DefaultTextStyle.of(context).style.merge(style).copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final reduce = context.reduceMotion;
    final chars = text.characters.toList();
    return Semantics(
      label: text,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < chars.length; i++)
            _RollingChar(
              // Sağdan sayılan konum: 9 → 10 geçişinde birler basamağı
              // aynı hücrede kalsın.
              key: ValueKey('slot-${chars.length - i}'),
              char: chars[i],
              style: base,
              duration: reduce ? Duration.zero : duration,
            ),
        ],
      ),
    );
  }
}

class _RollingChar extends StatelessWidget {
  const _RollingChar({
    super.key,
    required this.char,
    required this.style,
    required this.duration,
  });

  final String char;
  final TextStyle style;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: AnimatedSwitcher(
        duration: duration,
        switchInCurve: AppMotion.enter,
        switchOutCurve: AppMotion.exit,
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.center,
          children: [...previous, ?current],
        ),
        transitionBuilder: (child, animation) {
          final incoming = child.key == ValueKey(char);
          final offset = Tween<Offset>(
            begin: incoming ? const Offset(0, 0.9) : const Offset(0, -0.9),
            end: Offset.zero,
          ).animate(animation);
          return SlideTransition(
            position: offset,
            child: FadeTransition(opacity: animation, child: child),
          );
        },
        child: Text(char, key: ValueKey(char), style: style),
      ),
    );
  }
}
