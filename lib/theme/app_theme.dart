import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

/// Ekran renkleri.
/// Açık: kırık beyaz zemin, saha yeşili birincil, sıcak amber vurgu.
/// Koyu: kömür zemin, aynı yeşil ve amber.
/// Yazı zeminde okunur; durum renkleri dolgu olarak durur.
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
    ink: Color(0xFF07110C),
    scaffold: Color(0xFF0C1210),
    surface: Color(0xFF161D19),
    line: Color(0xFF2A3830),
    mint: Color(0xFF3DDC84),
    mintDeep: Color(0xFF1F8A4C),
    mintSoft: Color(0xFF1C3D2C),
    onMint: Color(0xFF06210F),
    muted: Color(0xFF9AABA1),
    shadow: Color(0x80000000),
    text: Color(0xFFF3F7F4),
    textSoft: Color(0xFFC5D1CA),
    gold: Color(0xFFE4C36A),
    clay: Color(0xFF8EE0B0),
    sky: Color(0xFF1A3328),
    onDeep: Color(0xFFFFFFFF),
  );

  static const light = AppPalette(
    ink: Color(0xFF102117),
    scaffold: Color(0xFFF3F6F4),
    surface: Color(0xFFFFFFFF),
    line: Color(0xFFE3EBE6),
    mint: Color(0xFF1B7A45),
    mintDeep: Color(0xFF146338),
    mintSoft: Color(0xFFE5F5EC),
    onMint: Color(0xFFFFFFFF),
    muted: Color(0xFF5C6B63),
    shadow: Color(0x14101814),
    text: Color(0xFF14211A),
    textSoft: Color(0xFF5E6D64),
    gold: Color(0xFFC5922A),
    clay: Color(0xFF146338),
    sky: Color(0xFFE7F6EE),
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
  static const radius = 16.0;

  static ThemeData get light => _build(AppPalette.light, Brightness.light);

  static ThemeData get dark => _build(AppPalette.dark, Brightness.dark);

  static ThemeData _build(AppPalette palette, Brightness brightness) {
    final onTertiary = palette.clay.computeLuminance() > 0.18
        ? palette.ink
        : palette.onDeep;
    final scheme = ColorScheme(
      brightness: brightness,
      primary: palette.mint,
      onPrimary: palette.onMint,
      secondary: palette.gold,
      onSecondary: palette.ink,
      tertiary: palette.clay,
      onTertiary: onTertiary,
      error: const Color(0xFFD32F2F),
      onError: Colors.white,
      surface: palette.surface,
      onSurface: palette.text,
      surfaceTint: Colors.transparent,
      outline: palette.line,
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
            fontSize: 28,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            height: 1.15,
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
          bodyLarge: TextStyle(fontSize: 16, height: 1.35, color: palette.text),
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

    const shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(radius)),
    );
    const controlRadius = BorderRadius.all(Radius.circular(14));

    ButtonStyle filledStyle(Color background, Color foreground) {
      return ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return background.withValues(alpha: 0.38);
          }
          return background;
        }),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return foreground.withValues(alpha: 0.72);
          }
          return foreground;
        }),
        overlayColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.pressed)) {
            return foreground.withValues(alpha: 0.16);
          }
          if (states.contains(WidgetState.hovered)) {
            return foreground.withValues(alpha: 0.08);
          }
          return null;
        }),
        elevation: const WidgetStatePropertyAll(0),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        ),
        minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
        shape: const WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: controlRadius),
        ),
        textStyle: WidgetStatePropertyAll(text.labelLarge),
      );
    }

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
        elevation: brightness == Brightness.dark ? 0 : 1,
        shadowColor: palette.shadow,
        margin: const EdgeInsets.only(bottom: 12),
        shape: shape,
        clipBehavior: Clip.antiAlias,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: palette.sky,
        selectedColor: palette.mint,
        labelStyle: text.labelLarge?.copyWith(color: palette.mintDeep),
        secondaryLabelStyle: text.labelLarge?.copyWith(color: palette.onMint),
        side: BorderSide.none,
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: palette.ink,
        elevation: 2,
        actionTextColor: palette.gold,
        contentTextStyle: text.bodyMedium?.copyWith(color: Colors.white),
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
          borderSide: BorderSide(color: palette.mint, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFC24141)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFC24141), width: 1.6),
        ),
        errorStyle: text.bodyMedium?.copyWith(
          color: const Color(0xFFC24141),
          fontSize: 12,
          height: 1.3,
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        type: BottomNavigationBarType.fixed,
        backgroundColor: palette.surface,
        selectedItemColor: palette.mint,
        unselectedItemColor: palette.muted,
        elevation: 8,
        selectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 11,
        ),
        unselectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.w500,
          fontSize: 11,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: palette.mint,
        foregroundColor: palette.onMint,
        elevation: 2,
        extendedPadding: const EdgeInsets.symmetric(horizontal: 18),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: filledStyle(palette.mint, palette.onMint),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: filledStyle(palette.mint, palette.onMint),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.mint,
          side: BorderSide(color: palette.mint.withValues(alpha: 0.45)),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          minimumSize: const Size(48, 48),
          shape: const RoundedRectangleBorder(borderRadius: controlRadius),
        ).copyWith(
          overlayColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.pressed)) {
              return palette.mint.withValues(alpha: 0.14);
            }
            if (states.contains(WidgetState.hovered)) {
              return palette.mint.withValues(alpha: 0.06);
            }
            return null;
          }),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: palette.mint,
          minimumSize: const Size(48, 40),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: palette.mint),
      dividerTheme: DividerThemeData(color: palette.line, space: 1),
      iconTheme: IconThemeData(color: palette.text),
      listTileTheme: ListTileThemeData(
        iconColor: palette.mint,
        textColor: palette.text,
      ),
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
