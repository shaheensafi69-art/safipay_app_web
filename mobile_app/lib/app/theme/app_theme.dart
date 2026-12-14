// ==============================================================================
// SAFIPAY DESIGN SYSTEM: PREMIUM LIGHT EMERALD BANKING THEME
// File: lib/app/theme/app_theme.dart
// Inspired by ZEV minimalism & SafiPay's Emerald Green financial identity.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  AppColors._();

  // Backgrounds & Surfaces
  static const Color background = Color(0xFFF7F9F8);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color secondarySurface = Color(0xFFEAF3F0);
  static const Color softBlueSurface = Color(0xFFEDF4FA);
  static const Color softMintSurface = Color(0xFFE5F6F2);
  static const Color lightNeutralSurface = Color(0xFFF0F5F9);

  // Brand Palette (Emerald Green & Forest Dark)
  static const Color primary = Color(0xFF278B78);
  static const Color primaryDark = Color(0xFF173C37);
  static const Color accentMint = Color(0xFF35B6A1);
  static const Color limeHighlight = Color(0xFF7BE463);

  // Typography
  static const Color textPrimary = Color(0xFF172B28);
  static const Color textSecondary = Color(0xFF647772);
  static const Color textMuted = Color(0xFF879A93);
  static const Color white = Color(0xFFFFFFFF);

  // Borders & Dividers
  static const Color border = Color(0xFFE8EEEB);
  static const Color divider = Color(0xFFEFF4F2);

  // Semantic Status
  static const Color success = Color(0xFF249B69);
  static const Color successSoft = Color(0xFFE6F6EE);
  static const Color error = Color(0xFFDC5656);
  static const Color errorSoft = Color(0xFFFDECEC);
  static const Color warning = Color(0xFFE6A23C);
  static const Color warningSoft = Color(0xFFFEF5E7);
  static const Color info = Color(0xFF4B8FC8);
  static const Color infoSoft = Color(0xFFEDF4FA);

  // Virtual Card Artwork Gradient (Distinct Emerald Brand Card)
  static const LinearGradient visaCardGradient = LinearGradient(
    colors: [Color(0xFF173C37), Color(0xFF21695A), Color(0xFF278B78)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient frozenCardGradient = LinearGradient(
    colors: [Color(0xFF4C5E5A), Color(0xFF33423F)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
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

  static List<BoxShadow> get softCard => [
        BoxShadow(
          color: AppColors.primaryDark.withValues(alpha: 0.04),
          blurRadius: 16,
          offset: const Offset(0, 4),
        ),
      ];

  static List<BoxShadow> get elevatedCard => [
        BoxShadow(
          color: AppColors.primaryDark.withValues(alpha: 0.12),
          blurRadius: 24,
          offset: const Offset(0, 10),
        ),
      ];

  /// Soft 3D Claymorphism shadow pair (top-left bright reflection + bottom-right depth)
  static List<BoxShadow> get claySurface => [
        const BoxShadow(
          color: Color(0xE6FFFFFF),
          blurRadius: 14,
          offset: Offset(-5, -5),
        ),
        BoxShadow(
          color: AppColors.primaryDark.withValues(alpha: 0.08),
          blurRadius: 20,
          offset: const Offset(6, 10),
        ),
        BoxShadow(
          color: AppColors.primary.withValues(alpha: 0.05),
          blurRadius: 6,
          offset: const Offset(0, 2),
        ),
      ];

  static List<BoxShadow> get clayPrimaryButton => [
        BoxShadow(
          color: AppColors.primary.withValues(alpha: 0.30),
          blurRadius: 18,
          offset: const Offset(0, 10),
        ),
        BoxShadow(
          color: Colors.white.withValues(alpha: 0.35),
          blurRadius: 6,
          offset: const Offset(-2, -2),
        ),
      ];
}

class AppTheme {
  AppTheme._();

  static ThemeData lightTheme({bool useGoogleFonts = true}) {
    final baseText = useGoogleFonts
        ? GoogleFonts.plusJakartaSansTextTheme()
        : ThemeData.light().textTheme;

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors.background,
      primaryColor: AppColors.primary,
      colorScheme: const ColorScheme.light(
        primary: AppColors.primary,
        secondary: AppColors.primaryDark,
        surface: AppColors.surface,
        error: AppColors.error,
        onPrimary: AppColors.white,
        onSecondary: AppColors.white,
        onSurface: AppColors.textPrimary,
      ),
      textTheme: baseText.apply(
        bodyColor: AppColors.textPrimary,
        displayColor: AppColors.textPrimary,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: AppColors.textPrimary, size: 22),
        titleTextStyle: useGoogleFonts
            ? GoogleFonts.plusJakartaSans(
                color: AppColors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
              )
            : const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
              ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
          side: const BorderSide(color: AppColors.border, width: 1),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        modalBackgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppSpacing.radiusSheet),
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.white,
          disabledBackgroundColor: AppColors.border,
          disabledForegroundColor: AppColors.textMuted,
          minimumSize: const Size.fromHeight(54),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
          ),
          textStyle: useGoogleFonts
              ? GoogleFonts.plusJakartaSans(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.1,
                )
              : const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.1,
                ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primaryDark,
          minimumSize: const Size.fromHeight(54),
          side: const BorderSide(color: AppColors.border, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
          ),
          textStyle: useGoogleFonts
              ? GoogleFonts.plusJakartaSans(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                )
              : const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        hintStyle: useGoogleFonts
            ? GoogleFonts.plusJakartaSans(
                color: AppColors.textMuted,
                fontSize: 14,
              )
            : const TextStyle(
                color: AppColors.textMuted,
                fontSize: 14,
              ),
        labelStyle: useGoogleFonts
            ? GoogleFonts.plusJakartaSans(
                color: AppColors.textSecondary,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              )
            : const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
          borderSide: const BorderSide(color: AppColors.border, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
          borderSide: const BorderSide(color: AppColors.border, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
          borderSide: const BorderSide(color: AppColors.error, width: 1.2),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.divider,
        thickness: 1,
        space: 1,
      ),
    );
  }
}
