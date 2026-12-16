import 'package:flutter/material.dart';

import 'app_tokens.dart';

/// Builds the Material theme from one [AppPalette] (light, dark or high
/// contrast). With [reduceMotion], screens change without sliding.
ThemeData buildAppTheme({AppPalette palette = AppPalette.light, bool reduceMotion = false}) {
  final p = palette;
  final highContrast = p.cardBorder != null;
  final scheme = ColorScheme.fromSeed(seedColor: p.accent, brightness: p.brightness).copyWith(
    primary: p.accent,
    onPrimary: p.onAccent,
    primaryContainer: p.accentSoft,
    onPrimaryContainer: p.ink,
    secondaryContainer: p.accentSoft,
    onSecondaryContainer: p.accent,
    surface: p.background,
    onSurface: p.ink,
    onSurfaceVariant: p.inkSecondary,
    surfaceContainerLowest: p.surface,
    surfaceContainerLow: p.surface,
    surfaceContainer: p.surface,
    surfaceContainerHigh: p.surface,
    surfaceContainerHighest: p.surfaceMuted,
    outline: p.inkTertiary,
    outlineVariant: p.divider,
    error: p.danger,
  );

  final base = ThemeData(
    useMaterial3: true,
    brightness: p.brightness,
    // Named on purpose: phones such as realme or Xiaomi swap in their own
    // system font, which would mix with Roboto in some widgets.
    fontFamily: _font,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.background,
    extensions: [p],
    pageTransitionsTheme: reduceMotion
        ? const PageTransitionsTheme(builders: {
            TargetPlatform.android: _NoTransitionsBuilder(),
            TargetPlatform.iOS: _NoTransitionsBuilder(),
          })
        : null,
  );

  // Tight letter-spacing on large text keeps headlines punchy;
  // body text keeps default spacing for readability.
  final text = TextTheme(
    displaySmall: const TextStyle(
        fontSize: 34, height: 1.1, fontWeight: FontWeight.w700, letterSpacing: -0.8),
    headlineMedium: const TextStyle(
        fontSize: 26, height: 1.15, fontWeight: FontWeight.w700, letterSpacing: -0.5),
    titleLarge: const TextStyle(
        fontSize: 20, height: 1.25, fontWeight: FontWeight.w700, letterSpacing: -0.2),
    titleMedium: const TextStyle(fontSize: 16, height: 1.3, fontWeight: FontWeight.w600),
    titleSmall: const TextStyle(fontSize: 14, height: 1.3, fontWeight: FontWeight.w600),
    bodyLarge: const TextStyle(fontSize: 16, height: 1.45),
    bodyMedium: TextStyle(fontSize: 14, height: 1.4, color: p.inkSecondary),
    labelLarge: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
    labelMedium: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: p.inkSecondary),
  ).apply(fontFamily: _font);

  const buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(AppRadius.control)),
  );
  final hcSide = highContrast ? BorderSide(color: p.cardBorder!, width: 1.5) : null;

  return base.copyWith(
    textTheme: base.textTheme
        .apply(bodyColor: p.ink, displayColor: p.ink)
        .merge(text),
    appBarTheme: AppBarTheme(
      backgroundColor: p.background,
      foregroundColor: p.ink,
      scrolledUnderElevation: 0,
      titleTextStyle: text.titleLarge?.copyWith(color: p.ink),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 48),
        shape: buttonShape,
        textStyle: text.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(0, 48),
        foregroundColor: p.accent,
        shape: buttonShape,
        textStyle: text.labelLarge,
      ),
    ),
    // Text boxes: white fill, hairline border, the accent on focus.
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: p.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: 14),
      border: _outline(p.divider),
      enabledBorder: _outline(highContrast ? p.cardBorder! : p.divider),
      focusedBorder: _outline(p.accent, width: 1.5),
      errorBorder: _outline(p.danger),
      focusedErrorBorder: _outline(p.danger, width: 1.5),
      labelStyle: TextStyle(color: p.inkSecondary),
      floatingLabelStyle: TextStyle(color: p.accent),
      hintStyle: TextStyle(color: p.inkTertiary),
      helperStyle: TextStyle(color: p.inkSecondary),
      errorStyle: TextStyle(color: p.danger),
      prefixIconColor: p.inkSecondary,
      suffixIconColor: p.inkSecondary,
      helperMaxLines: 2,
      errorMaxLines: 2,
    ),
    // Chips (filters, days, times): white when off, the accent when selected.
    chipTheme: ChipThemeData(
      color: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? p.accent : p.surface,
      ),
      labelStyle: TextStyle(
        fontFamily: _font,
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: WidgetStateColor.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.onAccent : p.ink,
        ),
      ),
      side: WidgetStateBorderSide.resolveWith(
        (s) => BorderSide(
          color: s.contains(WidgetState.selected)
              ? p.accent
              : (highContrast ? p.cardBorder! : p.divider),
        ),
      ),
      shape: const StadiumBorder(),
      iconTheme: IconThemeData(color: p.inkSecondary, size: 18),
      checkmarkColor: p.onAccent,
      deleteIconColor: p.inkSecondary,
      showCheckmark: false,
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: p.surface,
        foregroundColor: p.accent,
        selectedBackgroundColor: p.accent,
        selectedForegroundColor: p.onAccent,
        side: BorderSide(color: highContrast ? p.cardBorder! : p.divider),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppRadius.cardInner)),
        ),
        minimumSize: const Size(0, 44),
        textStyle: text.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        foregroundColor: p.accent,
        side: hcSide ?? BorderSide(color: p.divider),
        shape: buttonShape,
        textStyle: text.labelLarge,
      ),
    ),
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? p.accent : p.surfaceMuted,
      ),
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? p.onAccent : p.inkSecondary,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? p.accent : p.inkSecondary,
      ),
    ),
    // Bottom tabs: white bar, soft accent pill behind the selected tab.
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.surface,
      indicatorColor: p.accentSoft,
      elevation: 0,
      height: 68,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontFamily: _font,
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? p.accent : p.inkSecondary,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          color: s.contains(WidgetState.selected) ? p.accent : p.inkSecondary,
        ),
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: p.accent,
      linearTrackColor: p.surfaceMuted,
      circularTrackColor: p.surfaceMuted,
    ),
    popupMenuTheme: PopupMenuThemeData(color: p.surface, surfaceTintColor: Colors.transparent),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.isDark ? p.surfaceMuted : p.ink,
      contentTextStyle: text.bodyLarge?.copyWith(color: p.isDark ? p.ink : Colors.white),
      actionTextColor: p.accentOnDark,
      insetPadding: const EdgeInsets.fromLTRB(
          AppSpace.screen, 0, AppSpace.screen, AppSpace.lg),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(AppRadius.control)),
      ),
      elevation: 0,
    ),
    tooltipTheme: const TooltipThemeData(waitDuration: Duration(milliseconds: 400)),
  );
}

/// One typeface everywhere (see the comment in [buildAppTheme]).
const _font = 'Roboto';

OutlineInputBorder _outline(Color color, {double width = 1}) => OutlineInputBorder(
      borderRadius: const BorderRadius.all(Radius.circular(AppRadius.control)),
      borderSide: BorderSide(color: color, width: width),
    );

/// Reduced motion: new screens appear in place instead of sliding in.
class _NoTransitionsBuilder extends PageTransitionsBuilder {
  const _NoTransitionsBuilder();

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context,
          Animation<double> animation, Animation<double> secondaryAnimation, Widget child) =>
      child;
}
