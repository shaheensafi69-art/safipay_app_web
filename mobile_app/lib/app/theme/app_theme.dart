// ==============================================================================
// SAFIPAY DESIGN SYSTEM: LIGHT EMERALD & MIDNIGHT OBSIDIAN BANKING THEME
// File: lib/app/theme/app_theme.dart
// Light Mode: Minimalist Emerald Green financial identity.
// Dark Mode: Midnight Obsidian Slate & Luminous Emerald-Teal fintech identity.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  AppColors._();

  static bool isDark = false;

  // Light Mode Palette (Emerald Green & Forest Dark)
  static const Color _lightBackground = Color(0xFFF7F9F8);
  static const Color _lightSurface = Color(0xFFFFFFFF);
  static const Color _lightSecondarySurface = Color(0xFFEAF3F0);
  static const Color _lightSoftBlueSurface = Color(0xFFEDF4FA);
  static const Color _lightSoftMintSurface = Color(0xFFE5F6F2);
  static const Color _lightNeutralSurfaceValue = Color(0xFFF0F5F9);
  static const Color _lightPrimary = Color(0xFF278B78);
  static const Color _lightPrimaryDark = Color(0xFF173C37);
  static const Color _lightAccentMint = Color(0xFF35B6A1);
  static const Color _lightLimeHighlight = Color(0xFF7BE463);
  static const Color _lightTextPrimary = Color(0xFF172B28);
  static const Color _lightTextSecondary = Color(0xFF647772);
  static const Color _lightTextMuted = Color(0xFF879A93);
  static const Color _lightBorder = Color(0xFFE8EEEB);
  static const Color _lightDivider = Color(0xFFEFF4F2);
  static const Color _lightSuccess = Color(0xFF249B69);
  static const Color _lightSuccessSoft = Color(0xFFE6F6EE);
  static const Color _lightError = Color(0xFFDC5656);
  static const Color _lightErrorSoft = Color(0xFFFDECEC);
  static const Color _lightWarning = Color(0xFFE6A23C);
  static const Color _lightWarningSoft = Color(0xFFFEF5E7);
  static const Color _lightInfo = Color(0xFF4B8FC8);
  static const Color _lightInfoSoft = Color(0xFFEDF4FA);

  // Dark Mode Palette (Midnight Obsidian Slate & Luminous Emerald-Teal)
  static const Color darkBackground = Color(0xFF070B0F);
  static const Color darkSurface = Color(0xFF0F151D);
  static const Color darkSecondarySurface = Color(0xFF161E29);
  static const Color darkSoftBlueSurface = Color(0xFF121C29);
  static const Color darkSoftAccentSurface = Color(0xFF0E2421);
  static const Color darkNeutralSurface = Color(0xFF18212C);

  static const Color darkAccentPrimary = Color(0xFF1CC8A4);
  static const Color darkAccentBright = Color(0xFF5EEAD4);
  static const Color darkAccentDeep = Color(0xFF0D9488);
  static const Color darkTextOnAccent = Color(0xFF031D19);

  static const Color darkTextPrimary = Color(0xFFF3F7FA);
  static const Color darkTextSecondary = Color(0xFF96A5B8);
  static const Color darkTextMuted = Color(0xFF627285);

  static const Color darkBorder = Color(0xFF202B38);
  static const Color darkDivider = Color(0xFF19222D);

  static LinearGradient get primaryGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark
            ? const [Color(0xFF34E0BE), Color(0xFF1CC8A4), Color(0xFF0D9488)]
            : const [Color(0xFF2EA08A), Color(0xFF1F7565)],
      );

  static LinearGradient get secondaryGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark
            ? const [Color(0xFF161E29), Color(0xFF0F151D)]
            : const [Color(0xFFFFFFFF), Color(0xFFEAF3F0)],
      );

  static LinearGradient get heroShowcaseGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark
            ? const [Color(0xFF0D1D22), Color(0xFF0A1219), Color(0xFF070B0F)]
            : const [Color(0xFF1A473F), Color(0xFF143630), Color(0xFF0D2521)],
      );

  static Color get onPrimary => isDark ? darkTextOnAccent : white;

  static const Color darkSuccess = Color(0xFF34D399);
  static const Color darkSuccessSoft = Color(0xFF0C2921);
  static const Color darkError = Color(0xFFF87171);
  static const Color darkErrorSoft = Color(0xFF2B1418);
  static const Color darkWarning = Color(0xFFFBBF24);
  static const Color darkWarningSoft = Color(0xFF281E0E);
  static const Color darkInfo = Color(0xFF60A5FA);
  static const Color darkInfoSoft = Color(0xFF111E30);

  // Reactive Getters (automatically adapt to Light Emerald or Midnight Obsidian)
  static Color get background => isDark ? darkBackground : _lightBackground;
  static Color get surface => isDark ? darkSurface : _lightSurface;
  static Color get secondarySurface =>
      isDark ? darkSecondarySurface : _lightSecondarySurface;
  static Color get softBlueSurface =>
      isDark ? darkSoftBlueSurface : _lightSoftBlueSurface;
  static Color get softMintSurface =>
      isDark ? darkSoftAccentSurface : _lightSoftMintSurface;
  static Color get lightNeutralSurface =>
      isDark ? darkNeutralSurface : _lightNeutralSurfaceValue;

  static Color get primary => isDark ? darkAccentPrimary : _lightPrimary;
  static Color get primaryDark => isDark ? darkAccentBright : _lightPrimaryDark;
  static Color get accentMint => isDark ? darkAccentBright : _lightAccentMint;
  static Color get limeHighlight =>
      isDark ? const Color(0xFF99F6E4) : _lightLimeHighlight;

  static Color get textPrimary => isDark ? darkTextPrimary : _lightTextPrimary;
  static Color get textSecondary =>
      isDark ? darkTextSecondary : _lightTextSecondary;
  static Color get textMuted => isDark ? darkTextMuted : _lightTextMuted;
  static const Color white = Color(0xFFFFFFFF);

  static Color get border => isDark ? darkBorder : _lightBorder;
  static Color get divider => isDark ? darkDivider : _lightDivider;

  static Color get success => isDark ? darkSuccess : _lightSuccess;
  static Color get successSoft => isDark ? darkSuccessSoft : _lightSuccessSoft;
  static Color get error => isDark ? darkError : _lightError;
  static Color get errorSoft => isDark ? darkErrorSoft : _lightErrorSoft;
  static Color get warning => isDark ? darkWarning : _lightWarning;
  static Color get warningSoft => isDark ? darkWarningSoft : _lightWarningSoft;
  static Color get info => isDark ? darkInfo : _lightInfo;
  static Color get infoSoft => isDark ? darkInfoSoft : _lightInfoSoft;

  // Virtual Card Artwork Gradients
  static const LinearGradient visaCardGradient = LinearGradient(
    colors: [Color(0xFF173C37), Color(0xFF21695A), Color(0xFF278B78)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient darkVisaCardGradient = LinearGradient(
    colors: [Color(0xFF0D1B20), Color(0xFF112C29), Color(0xFF091D1B)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient frozenCardGradient = LinearGradient(
    colors: [Color(0xFF4C5E5A), Color(0xFF33423F)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient darkFrozenCardGradient = LinearGradient(
    colors: [Color(0xFF1E2630), Color(0xFF11161D)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static SafiColorPalette of(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? SafiColorPalette.dark
        : SafiColorPalette.light;
  }
}

class SafiColorPalette {
  final bool isDark;
  final Color background;
  final Color surface;
  final Color secondarySurface;
  final Color softBlueSurface;
  final Color softAccentSurface;
  final Color neutralSurface;
  final Color primary;
  final Color primaryContrast;
  final Color accent;
  final Color onPrimary;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color border;
  final Color divider;
  final Color success;
  final Color successSoft;
  final Color error;
  final Color errorSoft;
  final Color warning;
  final Color warningSoft;
  final Color info;
  final Color infoSoft;
  final LinearGradient cardGradient;
  final LinearGradient frozenGradient;

  const SafiColorPalette({
    required this.isDark,
    required this.background,
    required this.surface,
    required this.secondarySurface,
    required this.softBlueSurface,
    required this.softAccentSurface,
    required this.neutralSurface,
    required this.primary,
    required this.primaryContrast,
    required this.accent,
    required this.onPrimary,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.border,
    required this.divider,
    required this.success,
    required this.successSoft,
    required this.error,
    required this.errorSoft,
    required this.warning,
    required this.warningSoft,
    required this.info,
    required this.infoSoft,
    required this.cardGradient,
    required this.frozenGradient,
  });

  static const light = SafiColorPalette(
    isDark: false,
    background: AppColors._lightBackground,
    surface: AppColors._lightSurface,
    secondarySurface: AppColors._lightSecondarySurface,
    softBlueSurface: AppColors._lightSoftBlueSurface,
    softAccentSurface: AppColors._lightSoftMintSurface,
    neutralSurface: AppColors._lightNeutralSurfaceValue,
    primary: AppColors._lightPrimary,
    primaryContrast: AppColors._lightPrimaryDark,
    accent: AppColors._lightAccentMint,
    onPrimary: AppColors.white,
    textPrimary: AppColors._lightTextPrimary,
    textSecondary: AppColors._lightTextSecondary,
    textMuted: AppColors._lightTextMuted,
    border: AppColors._lightBorder,
    divider: AppColors._lightDivider,
    success: AppColors._lightSuccess,
    successSoft: AppColors._lightSuccessSoft,
    error: AppColors._lightError,
    errorSoft: AppColors._lightErrorSoft,
    warning: AppColors._lightWarning,
    warningSoft: AppColors._lightWarningSoft,
    info: AppColors._lightInfo,
    infoSoft: AppColors._lightInfoSoft,
    cardGradient: AppColors.visaCardGradient,
    frozenGradient: AppColors.frozenCardGradient,
  );

  static const dark = SafiColorPalette(
    isDark: true,
    background: AppColors.darkBackground,
    surface: AppColors.darkSurface,
    secondarySurface: AppColors.darkSecondarySurface,
    softBlueSurface: AppColors.darkSoftBlueSurface,
    softAccentSurface: AppColors.darkSoftAccentSurface,
    neutralSurface: AppColors.darkNeutralSurface,
    primary: AppColors.darkAccentPrimary,
    primaryContrast: AppColors.darkAccentBright,
    accent: AppColors.darkAccentBright,
    onPrimary: AppColors.darkTextOnAccent,
    textPrimary: AppColors.darkTextPrimary,
    textSecondary: AppColors.darkTextSecondary,
    textMuted: AppColors.darkTextMuted,
    border: AppColors.darkBorder,
    divider: AppColors.darkDivider,
    success: AppColors.darkSuccess,
    successSoft: AppColors.darkSuccessSoft,
    error: AppColors.darkError,
    errorSoft: AppColors.darkErrorSoft,
    warning: AppColors.darkWarning,
    warningSoft: AppColors.darkWarningSoft,
    info: AppColors.darkInfo,
    infoSoft: AppColors.darkInfoSoft,
    cardGradient: AppColors.darkVisaCardGradient,
    frozenGradient: AppColors.darkFrozenCardGradient,
  );
}

extension SafiThemeContext on BuildContext {
  SafiColorPalette get safiColors => AppColors.of(this);
  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;
}

class AppSpacing {
  AppSpacing._();

  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 16.0;
  static const double lg = 24.0;
  static const double xl = 32.0;
  static const double xxl = 48.0;

  static const double radiusControl = 12.0;
  static const double radiusInput = 14.0;
  static const double radiusCard = 20.0;
  static const double radiusHero = 24.0;
  static const double radiusSheet = 28.0;
}

class AppShadows {
  AppShadows._();

  static List<BoxShadow> get softCard => AppColors.isDark
      ? darkClaySurface
      : [
          BoxShadow(
            color: AppColors._lightPrimaryDark.withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ];

  static List<BoxShadow> get elevatedCard => [
        BoxShadow(
          color: (AppColors.isDark ? Colors.black : AppColors._lightPrimaryDark)
              .withValues(alpha: AppColors.isDark ? 0.5 : 0.12),
          blurRadius: 24,
          offset: const Offset(0, 10),
        ),
      ];

  static List<BoxShadow> get claySurface => AppColors.isDark
      ? darkClaySurface
      : [
          BoxShadow(
            color: AppColors._lightPrimaryDark.withValues(alpha: 0.045),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
          BoxShadow(
            color: AppColors._lightPrimaryDark.withValues(alpha: 0.02),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ];

  static List<BoxShadow> get darkClaySurface => [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.42),
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
        BoxShadow(
          color: AppColors.darkAccentPrimary.withValues(alpha: 0.045),
          blurRadius: 12,
          offset: const Offset(0, 0),
        ),
      ];

  static List<BoxShadow> get clayPrimaryButton => AppColors.isDark
      ? darkPrimaryButton
      : [
          BoxShadow(
            color: AppColors._lightPrimary.withValues(alpha: 0.22),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ];

  static List<BoxShadow> get darkPrimaryButton => [
        BoxShadow(
          color: AppColors.darkAccentPrimary.withValues(alpha: 0.26),
          blurRadius: 16,
          offset: const Offset(0, 6),
        ),
      ];
}

class AppTheme {
  AppTheme._();

  static TextTheme _textTheme(
      {required bool useGoogleFonts, required bool isRtl, required bool isDark}) {
    if (!useGoogleFonts) {
      return isDark ? ThemeData.dark().textTheme : ThemeData.light().textTheme;
    }
    final base = isDark ? ThemeData.dark().textTheme : ThemeData.light().textTheme;
    return isRtl
        ? GoogleFonts.vazirmatnTextTheme(base)
        : GoogleFonts.plusJakartaSansTextTheme(base);
  }

  static TextStyle _fontStyle({
    required bool useGoogleFonts,
    required bool isRtl,
    required Color color,
    required double fontSize,
    required FontWeight fontWeight,
    double? letterSpacing,
  }) {
    if (!useGoogleFonts) {
      return TextStyle(
        color: color,
        fontSize: fontSize,
        fontWeight: fontWeight,
        letterSpacing: letterSpacing,
      );
    }
    return isRtl
        ? GoogleFonts.vazirmatn(
            color: color,
            fontSize: fontSize,
            fontWeight: fontWeight,
          )
        : GoogleFonts.plusJakartaSans(
            color: color,
            fontSize: fontSize,
            fontWeight: fontWeight,
            letterSpacing: letterSpacing,
          );
  }

  static ThemeData lightTheme({bool useGoogleFonts = true, bool isRtl = false}) {
    final baseText =
        _textTheme(useGoogleFonts: useGoogleFonts, isRtl: isRtl, isDark: false);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors._lightBackground,
      primaryColor: AppColors._lightPrimary,
      colorScheme: const ColorScheme.light(
        primary: AppColors._lightPrimary,
        secondary: AppColors._lightPrimaryDark,
        surface: AppColors._lightSurface,
        error: AppColors._lightError,
        onPrimary: AppColors.white,
        onSecondary: AppColors.white,
        onSurface: AppColors._lightTextPrimary,
      ),
      textTheme: baseText.apply(
        bodyColor: AppColors._lightTextPrimary,
        displayColor: AppColors._lightTextPrimary,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors._lightBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        iconTheme:
            const IconThemeData(color: AppColors._lightTextPrimary, size: 22),
        titleTextStyle: _fontStyle(
          useGoogleFonts: useGoogleFonts,
          isRtl: isRtl,
          color: AppColors._lightTextPrimary,
          fontSize: 17,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors._lightSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
          side: const BorderSide(color: AppColors._lightBorder, width: 1),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors._lightSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors._lightSurface,
        modalBackgroundColor: AppColors._lightSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppSpacing.radiusSheet),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors._lightPrimaryDark,
        contentTextStyle: _fontStyle(
          useGoogleFonts: useGoogleFonts,
          isRtl: isRtl,
          color: AppColors.white,
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors._lightPrimary,
          foregroundColor: AppColors.white,
          disabledBackgroundColor: AppColors._lightBorder,
          disabledForegroundColor: AppColors._lightTextMuted,
          minimumSize: const Size.fromHeight(54),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
          ),
          textStyle: _fontStyle(
            useGoogleFonts: useGoogleFonts,
            isRtl: isRtl,
            color: AppColors.white,
            fontSize: 15,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.1,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors._lightPrimaryDark,
          minimumSize: const Size.fromHeight(54),
          side: const BorderSide(color: AppColors._lightBorder, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
          ),
          textStyle: _fontStyle(
            useGoogleFonts: useGoogleFonts,
            isRtl: isRtl,
            color: AppColors._lightPrimaryDark,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors._lightSurface,
        hintStyle: _fontStyle(
          useGoogleFonts: useGoogleFonts,
          isRtl: isRtl,
          color: AppColors._lightTextMuted,
          fontSize: 14,
          fontWeight: FontWeight.w400,
        ),
        labelStyle: _fontStyle(
          useGoogleFonts: useGoogleFonts,
          isRtl: isRtl,
          color: AppColors._lightTextSecondary,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
          borderSide: const BorderSide(color: AppColors._lightBorder, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
          borderSide: const BorderSide(color: AppColors._lightBorder, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
          borderSide: const BorderSide(color: AppColors._lightPrimary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
          borderSide: const BorderSide(color: AppColors._lightError, width: 1.2),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors._lightDivider,
        thickness: 1,
        space: 1,
      ),
    );
  }

  static ThemeData darkTheme({bool useGoogleFonts = true, bool isRtl = false}) {
    final baseText =
        _textTheme(useGoogleFonts: useGoogleFonts, isRtl: isRtl, isDark: true);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.darkBackground,
      primaryColor: AppColors.darkAccentPrimary,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.darkAccentPrimary,
        secondary: AppColors.darkAccentBright,
        surface: AppColors.darkSurface,
        error: AppColors.darkError,
        onPrimary: AppColors.darkTextOnAccent,
        onSecondary: AppColors.darkTextOnAccent,
        onSurface: AppColors.darkTextPrimary,
      ),
      textTheme: baseText.apply(
        bodyColor: AppColors.darkTextPrimary,
        displayColor: AppColors.darkTextPrimary,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.darkBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        iconTheme:
            const IconThemeData(color: AppColors.darkTextPrimary, size: 22),
        titleTextStyle: _fontStyle(
          useGoogleFonts: useGoogleFonts,
          isRtl: isRtl,
          color: AppColors.darkTextPrimary,
          fontSize: 17,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.darkSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
          side: const BorderSide(color: AppColors.darkBorder, width: 1),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.darkSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: AppColors.darkBorder, width: 1),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.darkSurface,
        modalBackgroundColor: AppColors.darkSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppSpacing.radiusSheet),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: const Color(0xFF151E28),
        contentTextStyle: _fontStyle(
          useGoogleFonts: useGoogleFonts,
          isRtl: isRtl,
          color: AppColors.darkTextPrimary,
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.darkBorder),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.darkAccentPrimary,
          foregroundColor: AppColors.darkTextOnAccent,
          disabledBackgroundColor: AppColors.darkBorder,
          disabledForegroundColor: AppColors.darkTextMuted,
          minimumSize: const Size.fromHeight(54),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
          ),
          textStyle: _fontStyle(
            useGoogleFonts: useGoogleFonts,
            isRtl: isRtl,
            color: AppColors.darkTextOnAccent,
            fontSize: 15,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.1,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.darkAccentBright,
          minimumSize: const Size.fromHeight(54),
          side: const BorderSide(color: AppColors.darkBorder, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
          ),
          textStyle: _fontStyle(
            useGoogleFonts: useGoogleFonts,
            isRtl: isRtl,
            color: AppColors.darkAccentBright,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.darkSurface,
        hintStyle: _fontStyle(
          useGoogleFonts: useGoogleFonts,
          isRtl: isRtl,
          color: AppColors.darkTextMuted,
          fontSize: 14,
          fontWeight: FontWeight.w400,
        ),
        labelStyle: _fontStyle(
          useGoogleFonts: useGoogleFonts,
          isRtl: isRtl,
          color: AppColors.darkTextSecondary,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
          borderSide: const BorderSide(color: AppColors.darkBorder, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
          borderSide: const BorderSide(color: AppColors.darkBorder, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
          borderSide: const BorderSide(color: AppColors.darkAccentPrimary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
          borderSide: const BorderSide(color: AppColors.darkError, width: 1.2),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.darkDivider,
        thickness: 1,
        space: 1,
      ),
    );
  }
}
