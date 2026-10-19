import 'package:flutter/cupertino.dart'
    show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

/// Ekran renkleri. Koyu palet lacivert zemin üstünde neon mint, camgöbeği, pembe ve altın kullanır.
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.ink,
    required this.scaffold,
    required this.surface,
    required this.line,
    required this.mint,
    required this.mintDeep,
    required this.mintSoft,
    required this.onMint,
    required this.muted,
    required this.shadow,
    required this.text,
    required this.textSoft,
    required this.gold,
    required this.clay,
    required this.sky,
    required this.onDeep,
  });

  final Color ink;
  final Color scaffold;
  final Color surface;
  final Color line;
  final Color mint;
  final Color mintDeep;
  final Color mintSoft;
  final Color onMint;
  final Color muted;
  final Color shadow;
  final Color text;
  final Color textSoft;
  final Color gold;
  final Color clay;
  final Color sky;
  final Color onDeep;

  static const dark = AppPalette(
    ink: Color(0xFF05070C),
    scaffold: Color(0xFF07090F),
    surface: Color(0xFF141C2B),
    line: Color(0xFF2C3A52),
    mint: Color(0xFF3DFFB0),
    mintDeep: Color(0xFF12382C),
    mintSoft: Color(0xFF9DFFD8),
    onMint: Color(0xFF04140C),
    muted: Color(0xFF93A0B5),
    shadow: Color(0xCC000000),
    text: Color(0xFFF4F7FB),
    textSoft: Color(0xFFC5D0DE),
    gold: Color(0xFFFFD84A),
    clay: Color(0xFFFF5C8A),
    sky: Color(0xFF4AE1FF),
    onDeep: Color(0xFFF4FFF9),
  );

  static const light = AppPalette(
    ink: Color(0xFF123028),
    scaffold: Color(0xFFF6F3EC),
    surface: Color(0xFFFFFCF7),
    line: Color(0xFFE4D9C8),
    mint: Color(0xFF1C7A46),
    mintDeep: Color(0xFF0E5A32),
    mintSoft: Color(0xFFDDF3E6),
    onMint: Color(0xFFFFFFFF),
    muted: Color(0xFF5E6B63),
    shadow: Color(0x1A1A241C),
    text: Color(0xFF17241C),
    textSoft: Color(0xFF5C6A62),
    gold: Color(0xFFB8862F),
    clay: Color(0xFFC45C3E),
    sky: Color(0xFF2C6E91),
    onDeep: Color(0xFFFFFFFF),
  );

  @override
  AppPalette copyWith({
    Color? ink,
    Color? scaffold,
    Color? surface,
    Color? line,
    Color? mint,
    Color? mintDeep,
    Color? mintSoft,
    Color? onMint,
    Color? muted,
    Color? shadow,
    Color? text,
    Color? textSoft,
    Color? gold,
    Color? clay,
    Color? sky,
    Color? onDeep,
  }) {
    return AppPalette(
      ink: ink ?? this.ink,
      scaffold: scaffold ?? this.scaffold,
      surface: surface ?? this.surface,
      line: line ?? this.line,
      mint: mint ?? this.mint,
      mintDeep: mintDeep ?? this.mintDeep,
      mintSoft: mintSoft ?? this.mintSoft,
      onMint: onMint ?? this.onMint,
      muted: muted ?? this.muted,
      shadow: shadow ?? this.shadow,
      text: text ?? this.text,
      textSoft: textSoft ?? this.textSoft,
      gold: gold ?? this.gold,
      clay: clay ?? this.clay,
      sky: sky ?? this.sky,
      onDeep: onDeep ?? this.onDeep,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      ink: mix(ink, other.ink),
      scaffold: mix(scaffold, other.scaffold),
      surface: mix(surface, other.surface),
      line: mix(line, other.line),
      mint: mix(mint, other.mint),
      mintDeep: mix(mintDeep, other.mintDeep),
      mintSoft: mix(mintSoft, other.mintSoft),
      onMint: mix(onMint, other.onMint),
      muted: mix(muted, other.muted),
      shadow: mix(shadow, other.shadow),
      text: mix(text, other.text),
      textSoft: mix(textSoft, other.textSoft),
      gold: mix(gold, other.gold),
      clay: mix(clay, other.clay),
      sky: mix(sky, other.sky),
      onDeep: mix(onDeep, other.onDeep),
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette => Theme.of(this).extension<AppPalette>()!;
}

class SoftFadeSlideTransitionsBuilder extends PageTransitionsBuilder {
  const SoftFadeSlideTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0.04, 0.015),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}

abstract final class AppTheme {
  static const radius = 20.0;

  static ThemeData get light => _build(AppPalette.light, Brightness.light);

  static ThemeData get dark => _build(AppPalette.dark, Brightness.dark);

  static ThemeData _build(AppPalette palette, Brightness brightness) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: palette.mint,
      onPrimary: palette.onMint,
      secondary: palette.clay,
      onSecondary: palette.onMint,
      tertiary: palette.gold,
      onTertiary: brightness == Brightness.dark
          ? palette.ink
          : palette.onMint,
      error: const Color(0xFFC62828),
      onError: Colors.white,
      surface: palette.surface,
      onSurface: palette.text,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: palette.scaffold,
      extensions: [palette],
    );

    final text = base.textTheme
        .apply(bodyColor: palette.text, displayColor: palette.text)
        .copyWith(
          headlineMedium: TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            color: palette.text,
          ),
          titleLarge: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
            color: palette.text,
          ),
          titleMedium: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: palette.text,
          ),
          bodyLarge: TextStyle(
            fontSize: 16,
            height: 1.35,
            color: palette.text,
          ),
          bodyMedium: TextStyle(
            fontSize: 14,
            height: 1.4,
            color: palette.muted,
          ),
          labelLarge: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
          ),
        );

    final shape = RoundedRectangleBorder(
      borderRadius: const BorderRadius.all(Radius.circular(radius)),
      side: BorderSide(color: palette.line),
    );

    return base.copyWith(
      textTheme: text,
      primaryTextTheme: text,
      appBarTheme: AppBarTheme(
        backgroundColor: palette.scaffold,
        foregroundColor: palette.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: text.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: palette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: brightness == Brightness.dark ? 8 : 1,
        shadowColor: palette.shadow,
        margin: const EdgeInsets.only(bottom: 12),
        shape: shape,
        clipBehavior: Clip.antiAlias,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: palette.sky,
        labelStyle: text.labelLarge?.copyWith(
          color: brightness == Brightness.dark ? palette.ink : palette.onMint,
        ),
        side: BorderSide.none,
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: palette.ink,
        contentTextStyle: text.bodyMedium?.copyWith(
          color: brightness == Brightness.dark ? palette.text : Colors.white,
        ),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surface,
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyMedium?.copyWith(color: palette.text),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        labelStyle: text.bodyMedium,
        hintStyle: text.bodyMedium?.copyWith(color: palette.muted),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.mint, width: 1.4),
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        type: BottomNavigationBarType.fixed,
        backgroundColor: palette.ink,
        selectedItemColor: palette.mint,
        unselectedItemColor: palette.muted,
        elevation: 12,
        selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: palette.mint,
        foregroundColor: palette.onMint,
        elevation: 6,
        extendedPadding: const EdgeInsets.symmetric(horizontal: 18),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: palette.mint,
          foregroundColor: palette.onMint,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(14)),
          ),
          textStyle: text.labelLarge,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: palette.mint,
          foregroundColor: palette.onMint,
          elevation: 2,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(14)),
          ),
          textStyle: text.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.mint,
          side: BorderSide(color: palette.mint),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(14)),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: palette.mint),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: palette.mint),
      dividerTheme: DividerThemeData(color: palette.line),
      iconTheme: IconThemeData(color: palette.mint),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: SoftFadeSlideTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: SoftFadeSlideTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.linux: SoftFadeSlideTransitionsBuilder(),
        },
      ),
    );
  }
}
