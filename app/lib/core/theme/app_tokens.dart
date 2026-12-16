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
    required this.highlight,
    this.cardBorder,
  });

  final Brightness brightness;

  // Neutrals: a soft mint-white background and deep green-black ink.
  final Color background;
  final Color surface;
  final Color surfaceMuted;
  final Color ink;
  final Color inkSecondary;
  final Color inkTertiary; // decorative / disabled only
  final Color divider;

  /// Teal-green accent (the logo's ring) for selected chips, links and progress.
  final Color accent;

  /// A light tint of the accent, behind selected chips, badges and icons.
  final Color accentSoft;
  final Color onAccent;

  /// Accent for text on the dark snack bar.
  final Color accentOnDark;

  /// Semantic colour, not an accent: missed doses, deletes, reminders off.
  final Color danger;
  final Color dangerSoft;

  /// The green brand gradient (from the logo's ring) on headers and
  /// primary buttons.
  final Color gradientStart;
  final Color gradientEnd;

  /// Amber from the logo's bell. Small highlights only (streak flame, tip
  /// and event icons, the second half of form drawings), never for text.
  final Color highlight;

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
    background: Color(0xFFF2F8F6),
    surface: Color(0xFFFFFFFF),
    surfaceMuted: Color(0xFFE3EFEB),
    ink: Color(0xFF0E2621),
    inkSecondary: Color(0xFF45605A), // 6.6 : 1 on background
    inkTertiary: Color(0xFF84958F),
    divider: Color(0xFFDAE7E3),
    accent: Color(0xFF0B7A5E), // 5.4 : 1 on white
    accentSoft: Color(0xFFDCF3EB),
    onAccent: Color(0xFFFFFFFF),
    accentOnDark: Color(0xFF7FD9BE),
    danger: Color(0xFFB42318),
    dangerSoft: Color(0xFFFDECEC),
    gradientStart: Color(0xFF0E9A75),
    gradientEnd: Color(0xFF0A5F52),
    highlight: Color(0xFFF59E0B),
  );

  static const dark = AppPalette(
    brightness: Brightness.dark,
    background: Color(0xFF0A1714),
    surface: Color(0xFF12231F),
    surfaceMuted: Color(0xFF1B302B),
    ink: Color(0xFFE9F5F1),
    inkSecondary: Color(0xFFA9C2BB),
    inkTertiary: Color(0xFF6F8882),
    divider: Color(0xFF243A35),
    accent: Color(0xFF5FD3AE),
    accentSoft: Color(0xFF173E34),
    onAccent: Color(0xFF06201A),
    accentOnDark: Color(0xFF5FD3AE),
    danger: Color(0xFFFF8E8A),
    dangerSoft: Color(0xFF3A1D22),
    gradientStart: Color(0xFF0D8A6A),
    gradientEnd: Color(0xFF0A574B),
    highlight: Color(0xFFFBBF24),
  );

  static const lightHighContrast = AppPalette(
    brightness: Brightness.light,
    background: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    surfaceMuted: Color(0xFFE0ECE8),
    ink: Color(0xFF000000),
    inkSecondary: Color(0xFF1C2E2A),
    inkTertiary: Color(0xFF45605A),
    divider: Color(0xFF4E6660),
    accent: Color(0xFF05553F),
    accentSoft: Color(0xFFCDECE1),
    onAccent: Color(0xFFFFFFFF),
    accentOnDark: Color(0xFF9BE7CE),
    danger: Color(0xFF9B0F16),
    dangerSoft: Color(0xFFFBE1E3),
    gradientStart: Color(0xFF086E55),
    gradientEnd: Color(0xFF05443A),
    highlight: Color(0xFFB45309),
    cardBorder: Color(0xFF4E6660),
  );

  static const darkHighContrast = AppPalette(
    brightness: Brightness.dark,
    background: Color(0xFF000000),
    surface: Color(0xFF0B1916),
    surfaceMuted: Color(0xFF162E28),
    ink: Color(0xFFFFFFFF),
    inkSecondary: Color(0xFFDCEDE8),
    inkTertiary: Color(0xFFA9C2BB),
    divider: Color(0xFF8CAAA2),
    accent: Color(0xFF8BE8C9),
    accentSoft: Color(0xFF1C4A3E),
    onAccent: Color(0xFF000000),
    accentOnDark: Color(0xFF8BE8C9),
    danger: Color(0xFFFFB0AC),
    dangerSoft: Color(0xFF45161F),
    gradientStart: Color(0xFF086E55),
    gradientEnd: Color(0xFF05443A),
    highlight: Color(0xFFFCD34D),
    cardBorder: Color(0xFF8CAAA2),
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
      highlight: c(highlight, other.highlight),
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
