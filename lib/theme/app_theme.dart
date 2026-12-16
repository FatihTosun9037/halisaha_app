import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoPageTransitionsBuilder;
import 'package:material_ui/material_ui.dart';

/// "Derbi" renkleri.
/// Koyu (ana kimlik): gece stadyumunun laciverti. Ana eylem rengi elektrik
/// yeşili, ikinci vurgu mercan (yıldız, aranan mevki, rozet).
/// Açık: gündüz tribünü. Açık lacivert-gri zemin, koyu çim yeşili eylem,
/// koyu mercan vurgu.
///
/// Rol adları geçmişten gelir; anlamları:
/// - mint: ana eylem ve seçili durum rengi (düğme, aktif sekme, ilerleme).
/// - onMint: mint üstündeki yazı.
/// - mintDeep / onDeep: beyaz yazı taşıyan koyu yeşil zemin (avatar, balon).
/// - mintSoft: mint'in yüzeye karışmış hafif tonu (seçili satır zemini).
/// - sky: yeşil tonlu nötr zemin (çip, alan).
/// - gold: mercan vurgu (yıldız, saha işaretleri, rozet).
/// - clay / turf: olumlu bilgi yeşili (ücret, "Aktif").
/// - chalk: saha çizgisi beyazı.
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.ink,
    required this.scaffold,
    required this.surface,
    required this.raised,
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
    required this.turf,
    required this.chalk,
    required this.danger,
    required this.sky,
    required this.onDeep,
  });

  final Color ink;
  final Color scaffold;
  final Color surface;
  final Color raised;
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
  final Color turf;
  final Color chalk;
  final Color danger;
  final Color sky;
  final Color onDeep;

  static const dark = AppPalette(
    ink: Color(0xFF060B1A),
    scaffold: Color(0xFF0B1228),
    surface: Color(0xFF131C38),
    raised: Color(0xFF1B2649),
    line: Color(0xFF27345E),
    mint: Color(0xFF2EE59D),
    mintDeep: Color(0xFF2443B0),
    mintSoft: Color(0xFF15363F),
    onMint: Color(0xFF03241A),
    muted: Color(0xFF8D99BC),
    shadow: Color(0x80000000),
    text: Color(0xFFEEF2FF),
    textSoft: Color(0xFFC3CBE6),
    gold: Color(0xFFFF7A59),
    clay: Color(0xFF5EF0B5),
    turf: Color(0xFF2EE59D),
    chalk: Color(0xFFE4E9FA),
    danger: Color(0xFFFF6B81),
    sky: Color(0xFF1B2649),
    onDeep: Color(0xFFFFFFFF),
  );

  static const light = AppPalette(
    ink: Color(0xFF0B1228),
    scaffold: Color(0xFFEEF2FA),
    surface: Color(0xFFFFFFFF),
    raised: Color(0xFFF5F7FC),
    line: Color(0xFFD9DFEE),
    mint: Color(0xFF07784F),
    mintDeep: Color(0xFF1B2F7A),
    mintSoft: Color(0xFFDDF5EA),
    onMint: Color(0xFFFFFFFF),
    muted: Color(0xFF5A6585),
    shadow: Color(0x1A0B1228),
    text: Color(0xFF0B1228),
    textSoft: Color(0xFF47517A),
    gold: Color(0xFFC63D22),
    clay: Color(0xFF07784F),
    turf: Color(0xFF07784F),
    chalk: Color(0xFF0B1228),
    danger: Color(0xFFC62842),
    sky: Color(0xFFE6EBF7),
    onDeep: Color(0xFFFFFFFF),
  );

  /// Tema ne olursa olsun koyu kalan "skorbord" yüzeyi.
  static const night = dark;

  @override
  AppPalette copyWith({
    Color? ink,
    Color? scaffold,
    Color? surface,
    Color? raised,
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
    Color? turf,
    Color? chalk,
    Color? danger,
    Color? sky,
    Color? onDeep,
  }) {
    return AppPalette(
      ink: ink ?? this.ink,
      scaffold: scaffold ?? this.scaffold,
      surface: surface ?? this.surface,
      raised: raised ?? this.raised,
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
      turf: turf ?? this.turf,
      chalk: chalk ?? this.chalk,
      danger: danger ?? this.danger,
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
      raised: mix(raised, other.raised),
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
      turf: mix(turf, other.turf),
      chalk: mix(chalk, other.chalk),
      danger: mix(danger, other.danger),
      sky: mix(sky, other.sky),
      onDeep: mix(onDeep, other.onDeep),
    );
  }
}

extension AppPaletteContext on BuildContext {
  /// Tema eklentisi yoksa (ör. AppTheme'siz kurulan test ya da paket ekranı)
  /// parlaklığa göre varsayılan palet döner; böylece ekran çökmez.
  AppPalette get palette {
    final theme = Theme.of(this);
    return theme.extension<AppPalette>() ??
        (theme.brightness == Brightness.dark
            ? AppPalette.dark
            : AppPalette.light);
  }

  /// Telefonun "animasyonları azalt" ayarı açıksa true.
  bool get reduceMotion => MediaQuery.maybeDisableAnimationsOf(this) ?? false;
}

/// Hareket süreleri ve eğrileri tek yerde. Zıplama (easeOutBack) kullanılmaz:
/// hedefi aşıp geri dönen hareket ucuz ve ağır hissettirir.
abstract final class AppMotion {
  static const fast = Duration(milliseconds: 160);
  static const medium = Duration(milliseconds: 240);
  static const slow = Duration(milliseconds: 320);
  static const enter = Curves.easeOutCubic;
  static const exit = Curves.easeInCubic;
  static const move = Curves.easeInOutCubic;
}

/// Yeni sayfa hafifçe yukarı kayarak belirir; alttaki sayfa biraz söner.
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
    if (context.reduceMotion) return child;
    final incoming = CurvedAnimation(
      parent: animation,
      curve: AppMotion.enter,
      reverseCurve: AppMotion.exit,
    );
    final behind = CurvedAnimation(
      parent: secondaryAnimation,
      curve: AppMotion.move,
    );
    return FadeTransition(
      opacity: Tween<double>(begin: 1, end: 0.6).animate(behind),
      child: FadeTransition(
        opacity: incoming,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.035),
            end: Offset.zero,
          ).animate(incoming),
          child: child,
        ),
      ),
    );
  }
}

abstract final class AppTheme {
  /// Kart köşesi. Büyük paneller [panelRadius], kontroller [controlRadius].
  static const radius = 16.0;
  static const panelRadius = 22.0;
  static const controlRadius = 12.0;

  /// Başlık ve rakamlar için skorbord yazısı.
  static const displayFont = 'Barlow Condensed';
  static const bodyFont = 'Barlow';

  static ThemeData get light => _build(AppPalette.light, Brightness.light);

  static ThemeData get dark => _build(AppPalette.dark, Brightness.dark);

  static ThemeData _build(AppPalette palette, Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final scheme = ColorScheme(
      brightness: brightness,
      primary: palette.mint,
      onPrimary: palette.onMint,
      primaryContainer: palette.mintSoft,
      onPrimaryContainer: palette.text,
      secondary: palette.turf,
      onSecondary: dark ? palette.ink : Colors.white,
      tertiary: palette.gold,
      onTertiary: palette.ink,
      error: palette.danger,
      onError: dark ? palette.ink : Colors.white,
      surface: palette.surface,
      onSurface: palette.text,
      onSurfaceVariant: palette.textSoft,
      surfaceContainerLowest: palette.scaffold,
      surfaceContainerLow: palette.surface,
      surfaceContainer: palette.surface,
      surfaceContainerHigh: palette.raised,
      surfaceContainerHighest: palette.raised,
      surfaceTint: Colors.transparent,
      outline: palette.line,
      outlineVariant: palette.line,
      shadow: palette.shadow,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: bodyFont,
      scaffoldBackgroundColor: palette.scaffold,
      extensions: [palette],
    );

    TextStyle display(double size, FontWeight weight, {double spacing = 0}) {
      return TextStyle(
        fontFamily: displayFont,
        fontSize: size,
        fontWeight: weight,
        letterSpacing: spacing,
        height: 1.05,
        color: palette.text,
      );
    }

    final text = base.textTheme
        .apply(
          fontFamily: bodyFont,
          bodyColor: palette.text,
          displayColor: palette.text,
        )
        .copyWith(
          displaySmall: display(40, FontWeight.w700, spacing: -0.4),
          headlineMedium: display(32, FontWeight.w700, spacing: -0.3),
          headlineSmall: display(26, FontWeight.w700, spacing: -0.2),
          titleLarge: display(23, FontWeight.w600),
          titleMedium: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            height: 1.25,
            color: palette.text,
          ),
          titleSmall: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: palette.text,
          ),
          bodyLarge: TextStyle(fontSize: 16, height: 1.4, color: palette.text),
          bodyMedium: TextStyle(
            fontSize: 14.5,
            height: 1.4,
            color: palette.textSoft,
          ),
          bodySmall: TextStyle(fontSize: 13, height: 1.35, color: palette.muted),
          labelLarge: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.1,
          ),
          labelMedium: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: palette.textSoft,
          ),
        );

    const controlShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(controlRadius)),
    );

    ButtonStyle filledStyle(Color background, Color foreground) {
      return ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return palette.line;
          }
          return background;
        }),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return palette.muted;
          return foreground;
        }),
        overlayColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.pressed)) {
            return foreground.withValues(alpha: 0.12);
          }
          if (states.contains(WidgetState.hovered)) {
            return foreground.withValues(alpha: 0.06);
          }
          return null;
        }),
        elevation: const WidgetStatePropertyAll(0),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        ),
        minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
        shape: const WidgetStatePropertyAll(controlShape),
        textStyle: WidgetStatePropertyAll(text.labelLarge),
        animationDuration: AppMotion.fast,
      );
    }

    OutlineInputBorder field(Color color, [double width = 1]) {
      return OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(controlRadius)),
        borderSide: BorderSide(color: color, width: width),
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
        centerTitle: false,
        titleTextStyle: display(26, FontWeight.w700),
      ),
      cardTheme: CardThemeData(
        color: palette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: const EdgeInsets.only(bottom: 12),
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(radius)),
          side: BorderSide(color: palette.line),
        ),
        clipBehavior: Clip.antiAlias,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: palette.sky,
        selectedColor: palette.mint,
        disabledColor: palette.line,
        checkmarkColor: palette.onMint,
        labelStyle: text.labelMedium?.copyWith(color: palette.text),
        secondaryLabelStyle: text.labelMedium?.copyWith(color: palette.onMint),
        side: BorderSide(color: palette.line),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? palette.mint
                : palette.surface,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? palette.onMint
                : palette.text,
          ),
          side: WidgetStatePropertyAll(BorderSide(color: palette.line)),
          shape: const WidgetStatePropertyAll(controlShape),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: dark ? palette.raised : palette.ink,
        elevation: 0,
        actionTextColor: palette.gold,
        contentTextStyle: text.bodyMedium?.copyWith(
          color: dark ? palette.text : Colors.white,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(controlRadius)),
          side: dark ? BorderSide(color: palette.line) : BorderSide.none,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(panelRadius)),
        ),
        titleTextStyle: display(24, FontWeight.w700),
        contentTextStyle: text.bodyMedium?.copyWith(color: palette.textSoft),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: palette.line,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(panelRadius),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: dark ? palette.surface : palette.raised,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        labelStyle: text.bodyMedium,
        floatingLabelStyle: text.labelMedium?.copyWith(color: palette.mint),
        hintStyle: text.bodyMedium?.copyWith(color: palette.muted),
        prefixIconColor: palette.muted,
        suffixIconColor: palette.muted,
        border: field(palette.line),
        enabledBorder: field(palette.line),
        focusedBorder: field(palette.mint, 1.6),
        errorBorder: field(palette.danger),
        focusedErrorBorder: field(palette.danger, 1.6),
        errorStyle: text.bodySmall?.copyWith(color: palette.danger),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        type: BottomNavigationBarType.fixed,
        backgroundColor: palette.surface,
        selectedItemColor: palette.mint,
        unselectedItemColor: palette.muted,
        elevation: 0,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: palette.mint,
        foregroundColor: palette.onMint,
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        extendedPadding: const EdgeInsets.symmetric(horizontal: 20),
        extendedTextStyle: text.labelLarge,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(radius)),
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
          foregroundColor: palette.text,
          side: BorderSide(color: palette.line),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          minimumSize: const Size(48, 48),
          shape: controlShape,
          textStyle: text.labelLarge,
        ).copyWith(
          overlayColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.pressed)) {
              return palette.mint.withValues(alpha: 0.12);
            }
            if (states.contains(WidgetState.hovered)) {
              return palette.mint.withValues(alpha: 0.05);
            }
            return null;
          }),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: palette.mint,
          minimumSize: const Size(48, 40),
          textStyle: text.labelLarge,
          shape: controlShape,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: palette.text),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? palette.onMint
              : palette.muted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? palette.mint
              : palette.sky,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Colors.transparent
              : palette.line,
        ),
      ),
      badgeTheme: BadgeThemeData(
        backgroundColor: palette.gold,
        textColor: palette.ink,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: palette.mint,
        linearTrackColor: palette.line,
        circularTrackColor: Colors.transparent,
      ),
      dividerTheme: DividerThemeData(color: palette.line, space: 1),
      iconTheme: IconThemeData(color: palette.text),
      listTileTheme: ListTileThemeData(
        iconColor: palette.mint,
        textColor: palette.text,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(radius)),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: dark ? palette.raised : palette.ink,
          borderRadius: const BorderRadius.all(Radius.circular(8)),
        ),
        textStyle: text.bodySmall?.copyWith(
          color: dark ? palette.text : Colors.white,
        ),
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
