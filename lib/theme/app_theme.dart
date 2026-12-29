import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const kUiFont = 'Plex';
const kReadFont = 'Scheherazade';

/// The colours of our apps: pine, sand and dawn amber.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.paper,
    required this.card,
    required this.line,
    required this.ink,
    required this.muted,
    required this.primary,
    required this.onPrimary,
    required this.accent,
    required this.onAccent,
    required this.soft,
    required this.hero,
    required this.onHero,
    required this.error,
    required this.errorSoft,
  });

  final Color paper, card, line, ink, muted, primary, onPrimary;
  final Color accent, onAccent, soft, hero, onHero, error, errorSoft;

  static const light = AppColors(
    paper: Color(0xFFF6F2E9),
    card: Color(0xFFFFFDF8),
    line: Color(0xFFE6DFD0),
    ink: Color(0xFF1C2B28),
    muted: Color(0xFF55635E),
    primary: Color(0xFF173A35),
    onPrimary: Color(0xFFF4EDDD),
    accent: Color(0xFFD8893B),
    onAccent: Color(0xFF1B1B1B),
    soft: Color(0xFFE7EEE9),
    hero: Color(0xFF173A35),
    onHero: Color(0xFFF4EDDD),
    error: Color(0xFF7A2E17),
    errorSoft: Color(0xFFF8E6DF),
  );

  static const dark = AppColors(
    paper: Color(0xFF0F1A18),
    card: Color(0xFF172522),
    line: Color(0xFF26352F),
    ink: Color(0xFFECE6D8),
    muted: Color(0xFFA6B0AA),
    primary: Color(0xFFF4EDDD),
    onPrimary: Color(0xFF173A35),
    accent: Color(0xFFE9A55B),
    onAccent: Color(0xFF1B1B1B),
    soft: Color(0xFF1E302B),
    hero: Color(0xFF1F3A34),
    onHero: Color(0xFFF4EDDD),
    error: Color(0xFFF2B8A2),
    errorSoft: Color(0xFF3A231C),
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(AppColors? other, double t) =>
      t < .5 || other == null ? this : other;
}

extension AppColorsContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}

class AppTheme {
  static ThemeData get light => _build(AppColors.light, Brightness.light);
  static ThemeData get dark => _build(AppColors.dark, Brightness.dark);

  static ThemeData _build(AppColors c, Brightness b) {
    final icons = b == Brightness.light ? Brightness.dark : Brightness.light;
    final scheme =
        ColorScheme.fromSeed(
          seedColor: const Color(0xFF173A35),
          brightness: b,
        ).copyWith(
          primary: c.primary,
          onPrimary: c.onPrimary,
          surface: c.paper,
          onSurface: c.ink,
          onSurfaceVariant: c.muted,
          outlineVariant: c.line,
        );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: c.paper,
      fontFamily: kUiFont,
      extensions: [c],
      appBarTheme: AppBarTheme(
        backgroundColor: c.paper,
        surfaceTintColor: Colors.transparent,
        foregroundColor: c.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          fontFamily: kUiFont,
          fontSize: 19,
          fontWeight: FontWeight.w700,
          color: c.ink,
        ),
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: icons,
          systemNavigationBarColor: c.paper,
          systemNavigationBarIconBrightness: icons,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.card,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.primary,
          foregroundColor: c.onPrimary,
          minimumSize: const Size.fromHeight(54),
          textStyle: const TextStyle(
            fontFamily: kUiFont,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.muted,
          minimumSize: const Size(48, 48),
          textStyle: const TextStyle(
            fontFamily: kUiFont,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
