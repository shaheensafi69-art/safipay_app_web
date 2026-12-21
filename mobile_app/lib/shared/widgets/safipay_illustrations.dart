// ==============================================================================
// SAFIPAY VISUAL ASSET & VECTOR ILLUSTRATION LIBRARY
// File: lib/shared/widgets/safipay_illustrations.dart
// Covers all 19 dedicated background & visual asset contexts from Section 14.
// ==============================================================================

import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../app/theme/app_theme.dart';

enum SafiIllustrationType {
  welcome,
  onboardingGlobal,
  onboardingCard,
  onboardingSecurity,
  emailVerification,
  phoneVerification,
  identityShield,
  passportScan,
  selfieLiveness,
  addressLocation,
  verificationPending,
  verificationApproved,
  verificationRejected,
  cardSuccess,
  depositSuccess,
  transferSuccess,
  emptyTransactions,
  errorState,
  supportHelp,
}

class SafiPayBrandMark extends StatelessWidget {
  final double size;
  final bool inverted;
  final bool showContainer;

  const SafiPayBrandMark({
    super.key,
    this.size = 44,
    this.inverted = false,
    this.showContainer = true,
  });

  @override
  Widget build(BuildContext context) {
    final logoImage = Image.asset(
      'assets/images/bgr_logo.png',
      width: showContainer ? size * 0.64 : size,
      height: showContainer ? size * 0.64 : size,
      fit: BoxFit.contain,
    );

    if (!showContainer) return logoImage;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: inverted
            ? (AppColors.isDark ? AppColors.darkSecondarySurface : AppColors.primaryDark)
            : AppColors.surface,
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(
          color: inverted ? AppColors.primary : AppColors.border,
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: (AppColors.isDark ? Colors.black : AppColors.primaryDark)
                .withValues(alpha: AppColors.isDark ? 0.35 : 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Center(child: logoImage),
    );
  }
}

class SafiPayAppIcon extends StatelessWidget {
  final double size;

  const SafiPayAppIcon({super.key, this.size = 56});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.24),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryDark.withValues(alpha: 0.14),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.24),
        child: Image.asset(
          'assets/images/icon.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
        ),
      ),
    );
  }
}

class SafiIllustration extends StatelessWidget {
  final SafiIllustrationType type;
  final double size;

  const SafiIllustration({
    super.key,
    required this.type,
    this.size = 156,
  });

  @override
  Widget build(BuildContext context) {
    final style = _resolveStyle(type);

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size(size, size),
            painter: _BackdropCirclesPainter(
              outerColor: style.bgCircle,
              accentColor: style.accent,
            ),
          ),
          Container(
            width: size * 0.54,
            height: size * 0.54,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(size * 0.16),
              border: Border.all(color: style.border, width: 1.5),
              boxShadow: AppShadows.softCard,
            ),
            child: Icon(
              style.icon,
              size: size * 0.27,
              color: style.accent,
            ),
          ),
          if (style.badgeIcon != null)
            PositionedDirectional(
              end: size * 0.17,
              bottom: size * 0.17,
              child: Container(
                width: size * 0.20,
                height: size * 0.20,
                decoration: BoxDecoration(
                  color: style.badgeColor,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.surface, width: 2.5),
                ),
                child: Icon(
                  style.badgeIcon,
                  size: size * 0.11,
                  color: AppColors.isDark &&
                          (style.badgeColor == AppColors.primaryDark ||
                              style.badgeColor == AppColors.primary ||
                              style.badgeColor == AppColors.accentMint)
                      ? AppColors.darkTextOnAccent
                      : AppColors.white,
                ),
              ),
            ),
        ],
      ),
    );
  }

  _IllustrationStyle _resolveStyle(SafiIllustrationType type) {
    switch (type) {
      case SafiIllustrationType.welcome:
        return _IllustrationStyle(
          icon: Icons.public_rounded,
          accent: AppColors.primary,
          bgCircle: AppColors.secondarySurface,
          border: AppColors.border,
          badgeIcon: Icons.bolt_rounded,
          badgeColor: AppColors.primaryDark,
        );
      case SafiIllustrationType.onboardingGlobal:
        return _IllustrationStyle(
          icon: Icons.language_rounded,
          accent: AppColors.primary,
          bgCircle: AppColors.secondarySurface,
          border: AppColors.border,
          badgeIcon: Icons.sync_alt_rounded,
          badgeColor: AppColors.accentMint,
        );
      case SafiIllustrationType.onboardingCard:
        return _IllustrationStyle(
          icon: Icons.credit_card_rounded,
          accent: AppColors.primaryDark,
          bgCircle: AppColors.secondarySurface,
          border: AppColors.border,
          badgeIcon: Icons.check_rounded,
          badgeColor: AppColors.success,
        );
      case SafiIllustrationType.onboardingSecurity:
        return _IllustrationStyle(
          icon: Icons.verified_user_outlined,
          accent: AppColors.primary,
          bgCircle: AppColors.softMintSurface,
          border: AppColors.border,
          badgeIcon: Icons.lock_outline_rounded,
          badgeColor: AppColors.primaryDark,
        );
      case SafiIllustrationType.emailVerification:
        return _IllustrationStyle(
          icon: Icons.mark_email_read_outlined,
          accent: AppColors.info,
          bgCircle: AppColors.softBlueSurface,
          border: AppColors.info.withValues(alpha: 0.26),
          badgeIcon: Icons.pin_outlined,
          badgeColor: AppColors.primary,
        );
      case SafiIllustrationType.phoneVerification:
        return _IllustrationStyle(
          icon: Icons.phonelink_lock_outlined,
          accent: AppColors.primary,
          bgCircle: AppColors.softBlueSurface,
          border: AppColors.info.withValues(alpha: 0.26),
          badgeIcon: Icons.sms_outlined,
          badgeColor: AppColors.info,
        );
      case SafiIllustrationType.identityShield:
        return _IllustrationStyle(
          icon: Icons.badge_outlined,
          accent: AppColors.primary,
          bgCircle: AppColors.softBlueSurface,
          border: AppColors.info.withValues(alpha: 0.26),
          badgeIcon: Icons.verified_user_outlined,
          badgeColor: AppColors.success,
        );
      case SafiIllustrationType.passportScan:
        return _IllustrationStyle(
          icon: Icons.document_scanner_outlined,
          accent: AppColors.primaryDark,
          bgCircle: AppColors.softBlueSurface,
          border: AppColors.info.withValues(alpha: 0.26),
          badgeIcon: Icons.camera_alt_outlined,
          badgeColor: AppColors.primary,
        );
      case SafiIllustrationType.selfieLiveness:
        return _IllustrationStyle(
          icon: Icons.face_retouching_natural_outlined,
          accent: AppColors.primary,
          bgCircle: AppColors.softMintSurface,
          border: AppColors.border,
          badgeIcon: Icons.center_focus_strong_outlined,
          badgeColor: AppColors.primaryDark,
        );
      case SafiIllustrationType.addressLocation:
        return _IllustrationStyle(
          icon: Icons.location_on_outlined,
          accent: AppColors.info,
          bgCircle: AppColors.softBlueSurface,
          border: AppColors.info.withValues(alpha: 0.26),
          badgeIcon: Icons.home_outlined,
          badgeColor: AppColors.primary,
        );
      case SafiIllustrationType.verificationPending:
        return _IllustrationStyle(
          icon: Icons.hourglass_top_rounded,
          accent: AppColors.info,
          bgCircle: AppColors.softBlueSurface,
          border: AppColors.info.withValues(alpha: 0.26),
          badgeIcon: Icons.schedule_rounded,
          badgeColor: AppColors.warning,
        );
      case SafiIllustrationType.verificationApproved:
        return _IllustrationStyle(
          icon: Icons.verified_rounded,
          accent: AppColors.success,
          bgCircle: AppColors.successSoft,
          border: AppColors.success.withValues(alpha: 0.30),
          badgeIcon: Icons.check_rounded,
          badgeColor: AppColors.primaryDark,
        );
      case SafiIllustrationType.verificationRejected:
        return _IllustrationStyle(
          icon: Icons.gpp_bad_outlined,
          accent: AppColors.error,
          bgCircle: AppColors.errorSoft,
          border: AppColors.error.withValues(alpha: 0.30),
          badgeIcon: Icons.refresh_rounded,
          badgeColor: AppColors.error,
        );
      case SafiIllustrationType.cardSuccess:
        return _IllustrationStyle(
          icon: Icons.credit_score_rounded,
          accent: AppColors.success,
          bgCircle: AppColors.successSoft,
          border: AppColors.success.withValues(alpha: 0.30),
          badgeIcon: Icons.check_rounded,
          badgeColor: AppColors.primary,
        );
      case SafiIllustrationType.depositSuccess:
        return _IllustrationStyle(
          icon: Icons.account_balance_wallet_rounded,
          accent: AppColors.success,
          bgCircle: AppColors.successSoft,
          border: AppColors.success.withValues(alpha: 0.30),
          badgeIcon: Icons.arrow_downward_rounded,
          badgeColor: AppColors.primary,
        );
      case SafiIllustrationType.transferSuccess:
        return _IllustrationStyle(
          icon: Icons.send_rounded,
          accent: AppColors.success,
          bgCircle: AppColors.successSoft,
          border: AppColors.success.withValues(alpha: 0.30),
          badgeIcon: Icons.check_rounded,
          badgeColor: AppColors.primaryDark,
        );
      case SafiIllustrationType.emptyTransactions:
        return _IllustrationStyle(
          icon: Icons.receipt_long_outlined,
          accent: AppColors.textMuted,
          bgCircle: AppColors.secondarySurface,
          border: AppColors.border,
        );
      case SafiIllustrationType.errorState:
        return _IllustrationStyle(
          icon: Icons.error_outline_rounded,
          accent: AppColors.error,
          bgCircle: AppColors.errorSoft,
          border: AppColors.error.withValues(alpha: 0.30),
        );
      case SafiIllustrationType.supportHelp:
        return _IllustrationStyle(
          icon: Icons.support_agent_rounded,
          accent: AppColors.primary,
          bgCircle: AppColors.secondarySurface,
          border: AppColors.border,
          badgeIcon: Icons.chat_bubble_outline_rounded,
          badgeColor: AppColors.primaryDark,
        );
    }
  }
}

class _IllustrationStyle {
  final IconData icon;
  final Color accent;
  final Color bgCircle;
  final Color border;
  final IconData? badgeIcon;
  final Color? badgeColor;

  const _IllustrationStyle({
    required this.icon,
    required this.accent,
    required this.bgCircle,
    required this.border,
    this.badgeIcon,
    this.badgeColor,
  });
}

class _BackdropCirclesPainter extends CustomPainter {
  final Color outerColor;
  final Color accentColor;

  _BackdropCirclesPainter({required this.outerColor, required this.accentColor});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerPaint = Paint()..color = outerColor;
    canvas.drawCircle(center, size.width * 0.46, outerPaint);

    final ringPaint = Paint()
      ..color = accentColor.withValues(alpha: 0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawCircle(center, size.width * 0.36, ringPaint);

    final dotPaint = Paint()..color = accentColor.withValues(alpha: 0.35);
    canvas.drawCircle(
      Offset(center.dx - size.width * 0.34, center.dy - size.height * 0.22),
      4,
      dotPaint,
    );
    canvas.drawCircle(
      Offset(center.dx + size.width * 0.35, center.dy + size.height * 0.16),
      3,
      dotPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Dedicated light-blue & mint geometric background wrapper for Auth & KYC Verification pages
class DedicatedLightSceneBackground extends StatelessWidget {
  final Widget child;
  final Color? tintColor;

  const DedicatedLightSceneBackground({
    super.key,
    required this.child,
    this.tintColor,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveTint = tintColor ??
        (AppColors.isDark
            ? AppColors.darkAccentPrimary.withValues(alpha: 0.08)
            : AppColors.softBlueSurface);
    return Stack(
      children: [
        Container(color: AppColors.background),
        PositionedDirectional(
          top: -90,
          end: -70,
          child: Container(
            width: 260,
            height: 260,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: effectiveTint.withValues(alpha: AppColors.isDark ? 0.5 : 0.85),
            ),
          ),
        ),
        PositionedDirectional(
          top: 90,
          start: -100,
          child: Container(
            width: 220,
            height: 220,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.secondarySurface
                  .withValues(alpha: AppColors.isDark ? 0.35 : 0.70),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// Organic concentric pattern painter for the SafiPay Emerald Virtual Visa Card
class CardWavePatternPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    for (var i = 1; i <= 7; i++) {
      canvas.drawArc(
        Rect.fromCircle(
          center: Offset(size.width * 0.88, size.height * 0.15),
          radius: i * 28.0,
        ),
        math.pi * 0.5,
        math.pi,
        false,
        paint,
      );
    }
    for (var i = 1; i <= 5; i++) {
      canvas.drawArc(
        Rect.fromCircle(
          center: Offset(size.width * 0.15, size.height * 0.95),
          radius: i * 24.0,
        ),
        -math.pi * 0.5,
        math.pi,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
