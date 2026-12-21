// ==============================================================================
// SAFIPAY DESKTOP RESPONSIVE SPLIT AUTHENTICATION & ONBOARDING SHELL
// File: lib/shared/widgets/desktop_auth_shell.dart
// Applies full-bleed 2-column Emerald Claymorphic desktop layout at width >= 920
// while preserving the mobile layout verbatim below 920px.
// ==============================================================================

import 'package:flutter/material.dart';
import '../../app/localization/app_localizations.dart';
import '../../app/theme/app_theme.dart';
import 'safipay_illustrations.dart';

bool isDesktopViewport(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= 920;

class DesktopTrustItem {
  final IconData icon;
  final String title;
  final String subtitle;

  const DesktopTrustItem({
    required this.icon,
    required this.title,
    required this.subtitle,
  });
}

class DesktopAuthSplitShell extends StatelessWidget {
  final String badge;
  final String headline;
  final String subtitle;
  final List<DesktopTrustItem> highlights;
  final Widget? leftShowcase;
  final Widget child;
  final double maxFormWidth;
  final VoidCallback? onBack;
  final String backLabel;
  final Widget? topRightAction;

  const DesktopAuthSplitShell({
    super.key,
    required this.badge,
    required this.headline,
    required this.subtitle,
    required this.highlights,
    required this.child,
    this.leftShowcase,
    this.maxFormWidth = 520,
    this.onBack,
    this.backLabel = 'Back to Overview',
    this.topRightAction,
  });

  @override
  Widget build(BuildContext context) {
    if (!isDesktopViewport(context)) {
      return child;
    }

    final size = MediaQuery.sizeOf(context);
    final leftWidth = (size.width * 0.44).clamp(400.0, 560.0);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Row(
        children: [
          // Left Column: Brand & Security Showcase Panel (Emerald in Light, Midnight Obsidian in Dark)
          Container(
            width: leftWidth,
            height: double.infinity,
            decoration: BoxDecoration(
              gradient: AppColors.heroShowcaseGradient,
              border: AppColors.isDark
                  ? BorderDirectional(
                      end: BorderSide(
                        color: AppColors.darkAccentPrimary.withValues(alpha: 0.18),
                      ),
                    )
                  : null,
            ),
            child: Stack(
              children: [
                PositionedDirectional(
                  top: -90,
                  end: -70,
                  child: Container(
                    width: 280,
                    height: 280,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          AppColors.primary.withValues(alpha: 0.30),
                          AppColors.primary.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),
                PositionedDirectional(
                  bottom: -110,
                  start: -80,
                  child: Container(
                    width: 320,
                    height: 320,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          (AppColors.isDark
                                  ? AppColors.darkAccentBright
                                  : const Color(0xFF34D399))
                              .withValues(alpha: 0.15),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),

                SafeArea(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(36, 32, 36, 28),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: (size.height - 64).clamp(480, 1400),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Top Brand Identity
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    padding: const EdgeInsets.all(7),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: Colors.white.withValues(alpha: 0.2),
                                      ),
                                    ),
                                    child: Image.asset(
                                      'assets/images/bgr_logo.png',
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        context.t('appName'),
                                        style: const TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.white,
                                          letterSpacing: -0.4,
                                        ),
                                      ),
                                      Text(
                                        AppLocalizations.tr('SAFI INTERNATIONAL CAPITAL LTD'),
                                        style: TextStyle(
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white.withValues(alpha: 0.65),
                                          letterSpacing: 0.7,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 28),

                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.18),
                                  ),
                                ),
                                child: Text(
                                  context.tr(badge),
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.isDark
                                        ? AppColors.darkAccentBright
                                        : const Color(0xFF7BE3CA),
                                    letterSpacing: 0.7,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),

                              Text(
                                context.tr(headline),
                                style: const TextStyle(
                                  fontSize: 32,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                  height: 1.15,
                                  letterSpacing: -0.8,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                context.tr(subtitle),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: Colors.white.withValues(alpha: 0.76),
                                  height: 1.5,
                                ),
                              ),

                              if (leftShowcase != null) ...[
                                const SizedBox(height: 24),
                                leftShowcase!,
                              ],

                              if (highlights.isNotEmpty) ...[
                                const SizedBox(height: 24),
                                ...highlights.map(
                                  (h) => Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: Container(
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(alpha: 0.08),
                                        borderRadius: BorderRadius.circular(18),
                                        border: Border.all(
                                          color: Colors.white.withValues(alpha: 0.12),
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 36,
                                            height: 36,
                                            decoration: BoxDecoration(
                                              color: AppColors.primary.withValues(alpha: 0.25),
                                              borderRadius: BorderRadius.circular(11),
                                            ),
                                            child: Icon(
                                              h.icon,
                                              size: 18,
                                              color: AppColors.isDark
                                                  ? AppColors.darkAccentBright
                                                  : const Color(0xFF7BE3CA),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  context.tr(h.title),
                                                  style: const TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w800,
                                                    color: Colors.white,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  context.tr(h.subtitle),
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    color: Colors.white.withValues(alpha: 0.68),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),

                          const SizedBox(height: 20),
                          // Bottom Compliance Strip
                          Row(
                            children: [
                              Icon(
                                Icons.verified_user_outlined,
                                size: 15,
                                color: AppColors.isDark
                                    ? AppColors.darkAccentBright
                                    : const Color(0xFF7BE3CA),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  context.tr(
                                      'UK Reg. Co. No. 17063286 • Encrypted KYC & Double-Entry Ledger'),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white.withValues(alpha: 0.62),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Right Column: Crisp Centered Light Emerald Workspace
          Expanded(
            child: DedicatedLightSceneBackground(
              tintColor: AppColors.secondarySurface,
              child: SafeArea(
                child: Column(
                  children: [
                    // Subtle Top Bar
                    Padding(
                      padding: const EdgeInsets.fromLTRB(28, 18, 28, 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (onBack != null)
                            TextButton.icon(
                              onPressed: onBack,
                              icon: const Icon(Icons.arrow_back_rounded, size: 18),
                              label: Text(
                                context.tr(backLabel),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.primaryDark,
                                backgroundColor: AppColors.surface,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  side: BorderSide(color: AppColors.border),
                                ),
                              ),
                            )
                          else
                            const SizedBox.shrink(),
                          if (topRightAction != null) topRightAction!,
                        ],
                      ),
                    ),
                    Expanded(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: maxFormWidth),
                          child: child,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Reusable Mini Emerald Virtual Visa Card Showcase used on Desktop Auth Panels
class DesktopEmeraldVisaPreview extends StatelessWidget {
  const DesktopEmeraldVisaPreview({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: AppColors.isDark
              ? const [Color(0xFF102428), Color(0xFF0A1118)]
              : const [Color(0xFF2EA08A), Color(0xFF174F45)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppColors.isDark
              ? AppColors.darkAccentBright.withValues(alpha: 0.34)
              : Colors.white.withValues(alpha: 0.25),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Image.asset(
                    'assets/images/bgr_logo.png',
                    width: 22,
                    height: 22,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    AppLocalizations.tr('SafiPay Platinum'),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  AppLocalizations.tr('VISA VIRTUAL'),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    letterSpacing: 0.7,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              '4532  ••••  ••••  8914',
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                letterSpacing: 1.6,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppLocalizations.tr('FUNDING RAIL'),
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        color: Colors.white.withValues(alpha: 0.7),
                      ),
                    ),
                    const Text(
                      'USDT (TRC-20) • USDC (Polygon)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              const Text(
                '\$12,840.50',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
