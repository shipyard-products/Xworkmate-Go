import 'package:flutter/material.dart';

/// Canonical XWorkmate-mobile color palette aligned with XConnect mobile app
/// (`xconnect-app/lib/utils/app_theme.dart` / xworktech.com unified palette).
class XWorkmatePalette {
  XWorkmatePalette._();

  // Brand primary
  static const Color brand = Color(0xFF0058BD);
  static const Color brandHover = Color(0xFF004A9E);
  static const Color brandMuted = Color(0xFFE8F0FB);
  static const Color brandBorder = Color(0xFFD7E4F7);
  static const Color brandVivid = Color(0xFF5B8DEF);
  static const Color brandDark = Color(0xFFA1C0E8);
  static const Color brandDarkMuted = Color(0xFF2A3C53);
  static const Color brandDarkBorder = Color(0xFF4A6381);

  // Primary action fill
  static const Color ink = brand;
  static const Color inkPressed = brandHover;
  static const Color onInk = Color(0xFFFFFFFF);
  static const Color inkDark = Color(0xFF3E658E);
  static const Color inkPressedDark = Color(0xFF496F98);
  static const Color onInkDark = Color(0xFFFFFFFF);

  // Positive / connected (blue family — matches XConnect)
  static const Color success = Color(0xFF236CA7);
  static const Color successMuted = Color(0xFFDFEFFC);
  static const Color successForeground = Color(0xFF164A76);
  static const Color successDark = Color(0xFF8AC9F5);
  static const Color successDarkMuted = Color(0xFF18364F);
  static const Color successDarkForeground = Color(0xFFBCE3FF);

  // Warning / Needs You (warm earth-amber)
  static const Color warning = Color(0xFFA3580B);
  static const Color warningMuted = Color(0xFFFDF4E7);
  static const Color warningBorder = Color(0xFFF6DEBA);
  static const Color warningForeground = Color(0xFF6E3905);
  static const Color warningDark = Color(0xFFE5A344);
  static const Color warningDarkMuted = Color(0xFF2E2416);
  static const Color warningDarkBorder = Color(0xFF4A381E);
  static const Color warningDarkForeground = Color(0xFFF6DEBA);

  // Error / reject / danger (muted brick red)
  static const Color error = Color(0xFFC23B38);
  static const Color errorMuted = Color(0xFFFDEBEA);
  static const Color errorForeground = Color(0xFF7D1F1C);
  static const Color errorDark = Color(0xFFF28B89);
  static const Color errorDarkMuted = Color(0xFF3A1F21);
  static const Color errorDarkForeground = Color(0xFFF8B4B2);

  // Surfaces & text
  static const Color surfaceLight = Color(0xFFF8F9FA);
  static const Color surfaceSunkenLight = Color(0xFFF2F5F8);
  static const Color cardLight = Color(0xFFFFFFFF);
  static const Color cardBorderLight = Color(0xFFE3E7EE);
  static const Color onSurfaceLight = Color(0xFF141920);
  static const Color mutedTextLight = Color(0xFF525C6E);
  static const Color subtleTextLight = Color(0xFF616C80);
  static const Color outline = Color(0xFF8896A8);

  static const Color surfaceDark = Color(0xFF141920);
  static const Color surfaceSunkenDark = Color(0xFF2C3544);
  static const Color cardDark = Color(0xFF232A36);
  static const Color cardBorderDark = Color(0xFF414E62);
  static const Color onSurfaceDark = Color(0xFFE1E6EF);
  static const Color mutedTextDark = Color(0xFFBAC4D3);
  static const Color subtleTextDark = Color(0xFFB1BCCB);

  // Console / Diff terminal wells
  static const Color consoleBackgroundLight = Color(0xFF1B202A);
  static const Color consoleBackgroundDark = Color(0xFF0B1017);
  static const Color consoleText = Color(0xFFE1E6EF);
  static const Color consoleWarning = Color(0xFFE5A344);
  static const Color consoleError = Color(0xFFF28B89);
}

/// Strict 3-step corner radius scale matching XConnect `AppRadius`.
class XWorkmateRadius {
  XWorkmateRadius._();

  /// Sunken wells, code snippets, small inset icon tiles.
  static const double sm = 8;

  /// Cards, dialogs, inputs, drawer content blocks.
  static const double card = 16;

  /// Primary CTA buttons, status badges, filter chips.
  static const double pill = 999;
}

/// Motion duration scale matching XConnect `AppMotion`.
class XWorkmateMotion {
  XWorkmateMotion._();

  static const Duration instant = Duration(milliseconds: 120);
  static const Duration quick = Duration(milliseconds: 180);
  static const Duration standard = Duration(milliseconds: 220);
  static const Duration emphasis = Duration(milliseconds: 320);

  static Duration of(BuildContext context, Duration duration) {
    return MediaQuery.maybeDisableAnimationsOf(context) ?? false
        ? Duration.zero
        : duration;
  }
}

/// Semantic theme extension exposing XConnect-aligned surface and status tokens.
@immutable
class XWorkmateColors extends ThemeExtension<XWorkmateColors> {
  const XWorkmateColors({
    required this.brand,
    required this.brandMuted,
    required this.brandBorder,
    required this.ink,
    required this.inkPressed,
    required this.onInk,
    required this.success,
    required this.successMuted,
    required this.successForeground,
    required this.warning,
    required this.warningMuted,
    required this.warningBorder,
    required this.warningForeground,
    required this.error,
    required this.errorMuted,
    required this.errorForeground,
    required this.cardBackground,
    required this.cardBorder,
    required this.surfaceSunken,
    required this.mutedText,
    required this.subtleText,
    required this.consoleBackground,
    required this.consoleText,
    required this.consoleWarning,
    required this.consoleError,
  });

  final Color brand;
  final Color brandMuted;
  final Color brandBorder;
  final Color ink;
  final Color inkPressed;
  final Color onInk;
  final Color success;
  final Color successMuted;
  final Color successForeground;
  final Color warning;
  final Color warningMuted;
  final Color warningBorder;
  final Color warningForeground;
  final Color error;
  final Color errorMuted;
  final Color errorForeground;
  final Color cardBackground;
  final Color cardBorder;
  final Color surfaceSunken;
  final Color mutedText;
  final Color subtleText;
  final Color consoleBackground;
  final Color consoleText;
  final Color consoleWarning;
  final Color consoleError;

  static const XWorkmateColors light = XWorkmateColors(
    brand: XWorkmatePalette.brand,
    brandMuted: XWorkmatePalette.brandMuted,
    brandBorder: XWorkmatePalette.brandBorder,
    ink: XWorkmatePalette.ink,
    inkPressed: XWorkmatePalette.inkPressed,
    onInk: XWorkmatePalette.onInk,
    success: XWorkmatePalette.success,
    successMuted: XWorkmatePalette.successMuted,
    successForeground: XWorkmatePalette.successForeground,
    warning: XWorkmatePalette.warning,
    warningMuted: XWorkmatePalette.warningMuted,
    warningBorder: XWorkmatePalette.warningBorder,
    warningForeground: XWorkmatePalette.warningForeground,
    error: XWorkmatePalette.error,
    errorMuted: XWorkmatePalette.errorMuted,
    errorForeground: XWorkmatePalette.errorForeground,
    cardBackground: XWorkmatePalette.cardLight,
    cardBorder: XWorkmatePalette.cardBorderLight,
    surfaceSunken: XWorkmatePalette.surfaceSunkenLight,
    mutedText: XWorkmatePalette.mutedTextLight,
    subtleText: XWorkmatePalette.subtleTextLight,
    consoleBackground: XWorkmatePalette.consoleBackgroundLight,
    consoleText: XWorkmatePalette.consoleText,
    consoleWarning: XWorkmatePalette.consoleWarning,
    consoleError: XWorkmatePalette.consoleError,
  );

  static const XWorkmateColors dark = XWorkmateColors(
    brand: XWorkmatePalette.brandDark,
    brandMuted: XWorkmatePalette.brandDarkMuted,
    brandBorder: XWorkmatePalette.brandDarkBorder,
    ink: XWorkmatePalette.inkDark,
    inkPressed: XWorkmatePalette.inkPressedDark,
    onInk: XWorkmatePalette.onInkDark,
    success: XWorkmatePalette.successDark,
    successMuted: XWorkmatePalette.successDarkMuted,
    successForeground: XWorkmatePalette.successDarkForeground,
    warning: XWorkmatePalette.warningDark,
    warningMuted: XWorkmatePalette.warningDarkMuted,
    warningBorder: XWorkmatePalette.warningDarkBorder,
    warningForeground: XWorkmatePalette.warningDarkForeground,
    error: XWorkmatePalette.errorDark,
    errorMuted: XWorkmatePalette.errorDarkMuted,
    errorForeground: XWorkmatePalette.errorDarkForeground,
    cardBackground: XWorkmatePalette.cardDark,
    cardBorder: XWorkmatePalette.cardBorderDark,
    surfaceSunken: XWorkmatePalette.surfaceSunkenDark,
    mutedText: XWorkmatePalette.mutedTextDark,
    subtleText: XWorkmatePalette.subtleTextDark,
    consoleBackground: XWorkmatePalette.consoleBackgroundDark,
    consoleText: XWorkmatePalette.consoleText,
    consoleWarning: XWorkmatePalette.consoleWarning,
    consoleError: XWorkmatePalette.consoleError,
  );

  static XWorkmateColors of(BuildContext context) {
    return Theme.of(context).extension<XWorkmateColors>() ?? light;
  }

  @override
  XWorkmateColors copyWith({
    Color? brand,
    Color? brandMuted,
    Color? brandBorder,
    Color? ink,
    Color? inkPressed,
    Color? onInk,
    Color? success,
    Color? successMuted,
    Color? successForeground,
    Color? warning,
    Color? warningMuted,
    Color? warningBorder,
    Color? warningForeground,
    Color? error,
    Color? errorMuted,
    Color? errorForeground,
    Color? cardBackground,
    Color? cardBorder,
    Color? surfaceSunken,
    Color? mutedText,
    Color? subtleText,
    Color? consoleBackground,
    Color? consoleText,
    Color? consoleWarning,
    Color? consoleError,
  }) {
    return XWorkmateColors(
      brand: brand ?? this.brand,
      brandMuted: brandMuted ?? this.brandMuted,
      brandBorder: brandBorder ?? this.brandBorder,
      ink: ink ?? this.ink,
      inkPressed: inkPressed ?? this.inkPressed,
      onInk: onInk ?? this.onInk,
      success: success ?? this.success,
      successMuted: successMuted ?? this.successMuted,
      successForeground: successForeground ?? this.successForeground,
      warning: warning ?? this.warning,
      warningMuted: warningMuted ?? this.warningMuted,
      warningBorder: warningBorder ?? this.warningBorder,
      warningForeground: warningForeground ?? this.warningForeground,
      error: error ?? this.error,
      errorMuted: errorMuted ?? this.errorMuted,
      errorForeground: errorForeground ?? this.errorForeground,
      cardBackground: cardBackground ?? this.cardBackground,
      cardBorder: cardBorder ?? this.cardBorder,
      surfaceSunken: surfaceSunken ?? this.surfaceSunken,
      mutedText: mutedText ?? this.mutedText,
      subtleText: subtleText ?? this.subtleText,
      consoleBackground: consoleBackground ?? this.consoleBackground,
      consoleText: consoleText ?? this.consoleText,
      consoleWarning: consoleWarning ?? this.consoleWarning,
      consoleError: consoleError ?? this.consoleError,
    );
  }

  @override
  XWorkmateColors lerp(ThemeExtension<XWorkmateColors>? other, double t) {
    if (other is! XWorkmateColors) return this;
    return XWorkmateColors(
      brand: Color.lerp(brand, other.brand, t)!,
      brandMuted: Color.lerp(brandMuted, other.brandMuted, t)!,
      brandBorder: Color.lerp(brandBorder, other.brandBorder, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      inkPressed: Color.lerp(inkPressed, other.inkPressed, t)!,
      onInk: Color.lerp(onInk, other.onInk, t)!,
      success: Color.lerp(success, other.success, t)!,
      successMuted: Color.lerp(successMuted, other.successMuted, t)!,
      successForeground: Color.lerp(successForeground, other.successForeground, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningMuted: Color.lerp(warningMuted, other.warningMuted, t)!,
      warningBorder: Color.lerp(warningBorder, other.warningBorder, t)!,
      warningForeground: Color.lerp(warningForeground, other.warningForeground, t)!,
      error: Color.lerp(error, other.error, t)!,
      errorMuted: Color.lerp(errorMuted, other.errorMuted, t)!,
      errorForeground: Color.lerp(errorForeground, other.errorForeground, t)!,
      cardBackground: Color.lerp(cardBackground, other.cardBackground, t)!,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t)!,
      surfaceSunken: Color.lerp(surfaceSunken, other.surfaceSunken, t)!,
      mutedText: Color.lerp(mutedText, other.mutedText, t)!,
      subtleText: Color.lerp(subtleText, other.subtleText, t)!,
      consoleBackground: Color.lerp(consoleBackground, other.consoleBackground, t)!,
      consoleText: Color.lerp(consoleText, other.consoleText, t)!,
      consoleWarning: Color.lerp(consoleWarning, other.consoleWarning, t)!,
      consoleError: Color.lerp(consoleError, other.consoleError, t)!,
    );
  }
}

/// Builds the light ThemeData using XConnect mobile design tokens.
ThemeData buildXWorkmateLightTheme() {
  const tokens = XWorkmateColors.light;
  final scheme = const ColorScheme.light(
    primary: XWorkmatePalette.brand,
    onPrimary: XWorkmatePalette.onInk,
    secondary: XWorkmatePalette.brandMuted,
    onSecondary: XWorkmatePalette.onSurfaceLight,
    surface: XWorkmatePalette.surfaceLight,
    onSurface: XWorkmatePalette.onSurfaceLight,
    onSurfaceVariant: XWorkmatePalette.mutedTextLight,
    error: XWorkmatePalette.error,
    onError: XWorkmatePalette.onInk,
    outline: XWorkmatePalette.outline,
    outlineVariant: XWorkmatePalette.cardBorderLight,
  );
  return _buildTheme(scheme, tokens);
}

/// Builds the dark ThemeData using XConnect mobile design tokens.
ThemeData buildXWorkmateDarkTheme() {
  const tokens = XWorkmateColors.dark;
  final scheme = const ColorScheme.dark(
    primary: XWorkmatePalette.brandDark,
    onPrimary: XWorkmatePalette.consoleBackgroundLight,
    secondary: XWorkmatePalette.brandDarkMuted,
    onSecondary: XWorkmatePalette.onSurfaceDark,
    surface: XWorkmatePalette.surfaceDark,
    onSurface: XWorkmatePalette.onSurfaceDark,
    onSurfaceVariant: XWorkmatePalette.mutedTextDark,
    error: XWorkmatePalette.errorDark,
    onError: XWorkmatePalette.consoleBackgroundLight,
    outline: XWorkmatePalette.outline,
    outlineVariant: XWorkmatePalette.cardBorderDark,
  );
  return _buildTheme(scheme, tokens);
}

ThemeData _buildTheme(ColorScheme scheme, XWorkmateColors tokens) {
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    extensions: <ThemeExtension<dynamic>>[tokens],
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: scheme.onSurface,
        fontSize: 17,
        fontWeight: FontWeight.w600,
      ),
    ),
    cardTheme: CardThemeData(
      color: tokens.cardBackground,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(XWorkmateRadius.card),
        side: BorderSide(color: tokens.cardBorder),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: tokens.ink,
        foregroundColor: tokens.onInk,
        shape: const StadiumBorder(),
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: scheme.onSurface,
        side: BorderSide(color: tokens.cardBorder),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: tokens.surfaceSunken,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(XWorkmateRadius.card),
        borderSide: BorderSide(color: tokens.cardBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(XWorkmateRadius.card),
        borderSide: BorderSide(color: tokens.cardBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(XWorkmateRadius.card),
        borderSide: BorderSide(color: tokens.brand, width: 1.5),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: tokens.cardBorder,
      thickness: 1,
      space: 1,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: tokens.consoleBackground,
      contentTextStyle: TextStyle(color: tokens.consoleText, fontSize: 13),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(XWorkmateRadius.sm),
      ),
    ),
  );
}
