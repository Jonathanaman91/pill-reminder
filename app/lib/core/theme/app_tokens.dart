import 'package:flutter/material.dart';

/// Colour tokens. Every colour in the app comes from one of the four palettes
/// below (light, dark, and a high-contrast version of each), so dark mode and
/// high contrast change the whole UI from one place.
///
/// Read the current palette with `context.colors`.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.brightness,
    required this.background,
    required this.surface,
    required this.surfaceMuted,
    required this.ink,
    required this.inkSecondary,
    required this.inkTertiary,
    required this.divider,
    required this.accent,
    required this.accentSoft,
    required this.onAccent,
    required this.accentOnDark,
    required this.danger,
    required this.dangerSoft,
    required this.gradientStart,
    required this.gradientEnd,
    this.cardBorder,
  });

  final Brightness brightness;

  // Neutrals: a soft blue-white background and deep navy ink.
  final Color background;
  final Color surface;
  final Color surfaceMuted;
  final Color ink;
  final Color inkSecondary;
  final Color inkTertiary; // decorative / disabled only
  final Color divider;

  /// Blue-violet accent for primary actions, selected chips and progress.
  final Color accent;

  /// A light tint of the accent, behind selected chips, badges and icons.
  final Color accentSoft;
  final Color onAccent;

  /// Accent for text on the dark snack bar.
  final Color accentOnDark;

  /// Semantic colour, not an accent: missed doses, deletes, reminders off.
  final Color danger;
  final Color dangerSoft;

  /// The blue → purple brand gradient on headers and primary buttons.
  final Color gradientStart;
  final Color gradientEnd;

  /// High contrast only: a visible edge around cards.
  final Color? cardBorder;

  bool get isDark => brightness == Brightness.dark;

  LinearGradient get brandGradient => LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [gradientStart, gradientEnd],
      );

  /// Diagonal version for large header cards.
  LinearGradient get heroGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [gradientStart, gradientEnd],
      );

  static const light = AppPalette(
    brightness: Brightness.light,
    background: Color(0xFFF3F5FD),
    surface: Color(0xFFFFFFFF),
    surfaceMuted: Color(0xFFE9ECF8),
    ink: Color(0xFF121633),
    inkSecondary: Color(0xFF4E5571), // 7.0 : 1 on background
    inkTertiary: Color(0xFF8A90A9),
    divider: Color(0xFFE0E3F1),
    accent: Color(0xFF3F3BD1), // 7.4 : 1 on white
    accentSoft: Color(0xFFE6E7FC),
    onAccent: Color(0xFFFFFFFF),
    accentOnDark: Color(0xFFB4B8FF),
    danger: Color(0xFFC0262D),
    dangerSoft: Color(0xFFFDECEE),
    gradientStart: Color(0xFF2F5AD6),
    gradientEnd: Color(0xFF7B2FE0),
  );

  static const dark = AppPalette(
    brightness: Brightness.dark,
    background: Color(0xFF0D1124),
    surface: Color(0xFF171C35),
    surfaceMuted: Color(0xFF222844),
    ink: Color(0xFFEEF0FA),
    inkSecondary: Color(0xFFB2B7CF),
    inkTertiary: Color(0xFF767C99),
    divider: Color(0xFF2A3050),
    accent: Color(0xFFA5ACFF),
    accentSoft: Color(0xFF2A3166),
    onAccent: Color(0xFF0D1124),
    accentOnDark: Color(0xFFA5ACFF),
    danger: Color(0xFFFF8E8A),
    dangerSoft: Color(0xFF3A1D29),
    gradientStart: Color(0xFF3557D6),
    gradientEnd: Color(0xFF7638DA),
  );

  static const lightHighContrast = AppPalette(
    brightness: Brightness.light,
    background: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    surfaceMuted: Color(0xFFE4E6F2),
    ink: Color(0xFF000000),
    inkSecondary: Color(0xFF1E2235),
    inkTertiary: Color(0xFF4E5571),
    divider: Color(0xFF555B78),
    accent: Color(0xFF1F1A9E),
    accentSoft: Color(0xFFDADCFA),
    onAccent: Color(0xFFFFFFFF),
    accentOnDark: Color(0xFFC9CCFF),
    danger: Color(0xFF9B0F16),
    dangerSoft: Color(0xFFFBE1E3),
    gradientStart: Color(0xFF1C3FA8),
    gradientEnd: Color(0xFF4F17A6),
    cardBorder: Color(0xFF555B78),
  );

  static const darkHighContrast = AppPalette(
    brightness: Brightness.dark,
    background: Color(0xFF000000),
    surface: Color(0xFF10132A),
    surfaceMuted: Color(0xFF1E2342),
    ink: Color(0xFFFFFFFF),
    inkSecondary: Color(0xFFE2E5F5),
    inkTertiary: Color(0xFFB2B7CF),
    divider: Color(0xFF9096BA),
    accent: Color(0xFFC9CCFF),
    accentSoft: Color(0xFF2D3478),
    onAccent: Color(0xFF000000),
    accentOnDark: Color(0xFFC9CCFF),
    danger: Color(0xFFFFB0AC),
    dangerSoft: Color(0xFF45161F),
    gradientStart: Color(0xFF1C3FA8),
    gradientEnd: Color(0xFF4F17A6),
    cardBorder: Color(0xFF9096BA),
  );

  static AppPalette of({required bool dark, required bool highContrast}) => dark
      ? (highContrast ? darkHighContrast : AppPalette.dark)
      : (highContrast ? lightHighContrast : light);

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(AppPalette? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      brightness: t < 0.5 ? brightness : other.brightness,
      background: c(background, other.background),
      surface: c(surface, other.surface),
      surfaceMuted: c(surfaceMuted, other.surfaceMuted),
      ink: c(ink, other.ink),
      inkSecondary: c(inkSecondary, other.inkSecondary),
      inkTertiary: c(inkTertiary, other.inkTertiary),
      divider: c(divider, other.divider),
      accent: c(accent, other.accent),
      accentSoft: c(accentSoft, other.accentSoft),
      onAccent: c(onAccent, other.onAccent),
      accentOnDark: c(accentOnDark, other.accentOnDark),
      danger: c(danger, other.danger),
      dangerSoft: c(dangerSoft, other.dangerSoft),
      gradientStart: c(gradientStart, other.gradientStart),
      gradientEnd: c(gradientEnd, other.gradientEnd),
      cardBorder: t < 0.5 ? cardBorder : other.cardBorder,
    );
  }
}

extension AppPaletteContext on BuildContext {
  /// The palette for the current theme (light, dark or high contrast).
  AppPalette get colors => Theme.of(this).extension<AppPalette>() ?? AppPalette.light;

  /// True when the user (or the phone) asked for less movement.
  bool get reduceMotion => MediaQuery.disableAnimationsOf(this);

  /// [normal], or no animation at all when reduced motion is on.
  Duration motion(Duration normal) => reduceMotion ? Duration.zero : normal;
}

abstract final class AppSpace {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
  static const section = 40.0;

  /// Left and right margin of every screen.
  static const screen = 16.0;
}

abstract final class AppRadius {
  /// Outer radius of a card.
  static const card = 20.0;

  /// Padding inside a card.
  static const cardPadding = AppSpace.lg;

  /// Inner radius = outer radius − padding (20 − 16 = 4) is too square for
  /// buttons, so controls inside a card use 12 and sit 8 px further in.
  static const cardInner = 12.0;

  /// Buttons and text boxes. Fully round "pill" buttons, like the redesign.
  static const control = 14.0;

  static const bone = 6.0; // skeleton placeholder blocks
  static const full = 999.0;
}

/// Tabular figures make every digit the same width, so times like 08:00 and
/// 11:11 line up in a column and counters don't wobble when they change.
extension TabularFigures on TextStyle {
  TextStyle get tabular =>
      copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
}
