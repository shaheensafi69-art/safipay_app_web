// ==============================================================================
// SCREEN 01: CLAYMORPHIC 5-SLIDE WELCOME EXPERIENCE (FIRST SCREEN)
// File: lib/features/onboarding/presentation/welcome_screen.dart
// - Starts directly as the first screen (no redundant splash screen)
// - No language button in top bar (English-only)
// - 5 animated Claymorphism slides explaining the complete SafiPay platform
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/localization/app_localizations.dart';
import '../../../app/theme/app_theme.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/desktop_auth_shell.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';

class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  final _pageController = PageController();
  int _currentSlide = 0;

  static const _slides = [
    _WelcomeSlide(
      useAppIcon: true,
      illustration: SafiIllustrationType.welcome,
      badge: 'WELCOME TO SAFIPAY',
      title: 'Your Money.\nYour World.',
      description:
          'Borderless digital banking engineered by SAFI INTERNATIONAL CAPITAL LTD. Manage USD balances, stablecoins, and virtual Visa cards from one clean app.',
      bullets: [
        _Bullet(Icons.account_balance_wallet_outlined, 'USD-based multi-asset digital wallet'),
        _Bullet(Icons.credit_card_rounded, 'International Platinum Virtual Visa cards'),
        _Bullet(Icons.verified_user_outlined, 'Encrypted KYC & bank-grade PIN security'),
      ],
    ),
    _WelcomeSlide(
      illustration: SafiIllustrationType.onboardingGlobal,
      badge: 'WALLET & CRYPTO FUNDING',
      title: 'Hold USD Value.\nFund with Stablecoins.',
      description:
          'Top up your SafiPay vault effortlessly using USDT on TRON (TRC-20) or Circle Native USDC on Polygon with dedicated permanent deposit addresses.',
      bullets: [
        _Bullet(Icons.qr_code_2_rounded, 'Permanent personal TRON & Polygon deposit QR codes'),
        _Bullet(Icons.receipt_long_outlined, 'Real-time pending & confirmed balance tracking'),
        _Bullet(Icons.account_balance_outlined, 'ACID-compliant double-entry ledger protection'),
      ],
    ),
    _WelcomeSlide(
      illustration: SafiIllustrationType.onboardingCard,
      badge: 'VIRTUAL VISA ENGINE',
      title: 'Shop Globally with\nVirtual Visa Cards.',
      description:
          'Issue an international virtual Visa card in seconds for global e-commerce, cloud subscriptions, ads, and online checkout worldwide.',
      bullets: [
        _Bullet(Icons.visibility_outlined, 'Biometric-protected PAN, Expiry & CVV reveal'),
        _Bullet(Icons.ac_unit_rounded, 'One-tap instant Freeze, Unfreeze & Load/Unload'),
        _Bullet(Icons.track_changes_rounded, 'Built-in 60-day / \$200 qualifying activity tracker'),
      ],
    ),
    _WelcomeSlide(
      illustration: SafiIllustrationType.transferSuccess,
      badge: 'P2P & VISA DIRECT',
      title: 'Instant Transfers.\nZero Border Friction.',
      description:
          'Send USD instantly to any SafiPay user with \$0.00 internal fees using their unique @SafiTag, or move funds globally via Visa Direct.',
      bullets: [
        _Bullet(Icons.alternate_email_rounded, 'Instant zero-fee transfers by unique @SafiTag'),
        _Bullet(Icons.bolt_rounded, 'Visa Direct push-to-card payouts & settlements'),
        _Bullet(Icons.download_done_rounded, 'Verifiable official receipts for every transfer'),
      ],
    ),
    _WelcomeSlide(
      illustration: SafiIllustrationType.onboardingSecurity,
      badge: 'SECURITY & COMPLIANCE',
      title: 'Protected at\nEvery Tap.',
      description:
          'Your identity and funds are safeguarded by private Cloudflare R2 document encryption, 6-digit PIN security, Face ID, and continuous risk monitoring.',
      bullets: [
        _Bullet(Icons.shield_outlined, 'Private encrypted KYC passport & selfie vault'),
        _Bullet(Icons.fingerprint_rounded, '6-digit PIN + Face ID / Fingerprint unlock'),
        _Bullet(Icons.notifications_active_outlined, 'Instant alerts for every card & wallet event'),
      ],
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(localeProvider);
    ref.watch(themeModeProvider);
    final isLast = _currentSlide == _slides.length - 1;
    if (isDesktopViewport(context)) {
      return _buildDesktopWelcome(context, isLast);
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: DedicatedLightSceneBackground(
        tintColor: AppColors.secondarySurface,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top Brand Header (No Language Button)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(child: Row(
                      children: [
                        SafiPayBrandMark(size: 40),
                        SizedBox(width: 10),
                        Flexible(child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.t('appName'),
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                                letterSpacing: -0.4,
                              ),
                            ),
                            Text(
                              context.tr('SAFI INTERNATIONAL CAPITAL'),
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textMuted,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ],
                        )),
                      ],
                    )),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _WelcomeQuickControls(ref: ref),
                        if (!isLast) ...[
                          const SizedBox(width: 4),
                          TextButton(
                            onPressed: () {
                              _pageController.animateToPage(
                                _slides.length - 1,
                                duration: const Duration(milliseconds: 420),
                                curve: Curves.easeOutCubic,
                              );
                            },
                            child: Text(
                              context.tr('Skip'),
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // 5-Slide Interactive Claymorphic PageView
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: _slides.length,
                    onPageChanged: (i) => setState(() => _currentSlide = i),
                    itemBuilder: (context, index) {
                      final slide = _slides[index];
                      return SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Column(
                          children: [
                            const SizedBox(height: 8),
                            SafiFloatingMotion(
                              distance: 6,
                              child: slide.useAppIcon
                                  ? SafiClayContainer(
                                      padding: const EdgeInsets.all(20),
                                      radius: 34,
                                      child: const SafiPayAppIcon(size: 88),
                                    )
                                  : SafiClayContainer(
                                      padding: const EdgeInsets.all(14),
                                      radius: 34,
                                      child: SafiIllustration(
                                        type: slide.illustration,
                                        size: 136,
                                      ),
                                    ),
                            ),
                            const SizedBox(height: 22),

                            // Badge Pill
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                              decoration: BoxDecoration(
                                color: AppColors.secondarySurface,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: AppColors.border,
                                  width: 1.2,
                                ),
                                boxShadow: AppShadows.softCard,
                              ),
                              child: Text(
                                '${index + 1}/5 • ${context.tr(slide.badge)}',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primary,
                                  letterSpacing: 0.7,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),

                            Text(
                              context.tr(slide.title),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                                height: 1.15,
                                letterSpacing: -0.7,
                              ),
                            ),
                            const SizedBox(height: 10),

                            Text(
                              context.tr(slide.description),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 14,
                                color: AppColors.textSecondary,
                                height: 1.48,
                              ),
                            ),
                            const SizedBox(height: 20),

                            // Claymorphic Feature Card
                            SafiClayContainer(
                              padding: const EdgeInsets.all(16),
                              radius: 22,
                              child: Column(
                                children: slide.bullets
                                    .map(
                                      (b) => Padding(
                                        padding: const EdgeInsets.symmetric(vertical: 6),
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 34,
                                              height: 34,
                                              decoration: BoxDecoration(
                                                color: AppColors.secondarySurface,
                                                borderRadius: BorderRadius.circular(10),
                                              ),
                                              child: Icon(
                                                b.icon,
                                                size: 18,
                                                color: AppColors.primary,
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Text(
                                                context.tr(b.text),
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppColors.textPrimary,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    )
                                    .toList(),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),

                // 5-Slide Progress Indicator Dots
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(_slides.length, (i) {
                      final active = i == _currentSlide;
                      return GestureDetector(
                        onTap: () {
                          _pageController.animateToPage(
                            i,
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeOut,
                          );
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: active ? 28 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: active ? AppColors.primary : AppColors.border,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      );
                    }),
                  ),
                ),

                // Claymorphic Action Buttons (Sign Up & Log In)
                if (!isLast)
                  SafiClayButton(
                    label: AppLocalizations.tr('Next'),
                    icon: Icons.arrow_forward_rounded,
                    onPressed: () {
                      _pageController.nextPage(
                        duration: const Duration(milliseconds: 320),
                        curve: Curves.easeOutCubic,
                      );
                    },
                  )
                else
                  SafiClayButton(
                    label: AppLocalizations.tr('Get Started — Create Account'),
                    icon: Icons.person_add_alt_1_rounded,
                    onPressed: () => context.go('/auth/register'),
                  ),
                const SizedBox(height: 10),
                SafiClayButton(
                  label: AppLocalizations.tr('I Already Have an Account'),
                  isSecondary: true,
                  onPressed: () => context.go('/auth/login'),
                ),
                const SizedBox(height: 6),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static const _desktopNavLabels = [
    'Overview',
    'Stablecoin Vault',
    'Virtual Visa',
    'Transfers',
    'Security',
  ];

  void _selectSlide(int index) {
    setState(() => _currentSlide = index);
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Widget _buildDesktopWelcome(BuildContext context, bool isLast) {
    final slide = _slides[_currentSlide];

    return Scaffold(
      backgroundColor: AppColors.background,
      body: DedicatedLightSceneBackground(
        tintColor: AppColors.secondarySurface,
        child: SafeArea(
          child: Column(
            children: [
              // Desktop Navigation Header (No language selector)
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1320),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 18, 24, 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SafiPayBrandMark(size: 42),
                            SizedBox(width: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppLocalizations.tr('SafiPay'),
                                  style: TextStyle(
                                    fontSize: 21,
                                    fontWeight: FontWeight.w900,
                                    color: AppColors.textPrimary,
                                    letterSpacing: -0.4,
                                  ),
                                ),
                                Text(
                                  AppLocalizations.tr('SAFI INTERNATIONAL CAPITAL'),
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textMuted,
                                    letterSpacing: 0.7,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        // 5-Chapter Pill Selector
                        Flexible(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: AppColors.surface,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(color: AppColors.border),
                                  boxShadow: AppShadows.softCard,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: List.generate(_desktopNavLabels.length, (i) {
                                    final active = i == _currentSlide;
                                    return InkWell(
                                      borderRadius: BorderRadius.circular(13),
                                      onTap: () => _selectSlide(i),
                                      child: AnimatedContainer(
                                        duration: const Duration(milliseconds: 200),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 7,
                                        ),
                                        decoration: BoxDecoration(
                                          gradient: active
                                              ? AppColors.primaryGradient
                                              : null,
                                          borderRadius: BorderRadius.circular(13),
                                        ),
                                        child: Text(
                                          context.tr(_desktopNavLabels[i]),
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: active
                                                ? FontWeight.w800
                                                : FontWeight.w600,
                                            color: active
                                                ? AppColors.onPrimary
                                                : AppColors.textSecondary,
                                          ),
                                        ),
                                      ),
                                    );
                                  }),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _WelcomeQuickControls(ref: ref),
                            const SizedBox(width: 8),
                            OutlinedButton(
                          onPressed: () => context.go('/auth/login'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 44),
                            foregroundColor: AppColors.primaryDark,
                            side: BorderSide(color: AppColors.border),
                            backgroundColor: AppColors.surface,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 13,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: Text(
                            context.tr('Sign In'),
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                          ),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton(
                          onPressed: () => context.go('/auth/register'),
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(0, 44),
                            backgroundColor: AppColors.primary,
                            foregroundColor: AppColors.onPrimary,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 13,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: Text(
                            context.tr('Create Account'),
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                          ),
                        ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Main 2-Column Hero Stage
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(32, 18, 32, 28),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1160),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          // Left Hero Storytelling & CTAs
                          Expanded(
                            flex: 11,
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 280),
                              child: Column(
                                key: ValueKey('desk_text_$_currentSlide'),
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.secondarySurface,
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: AppColors.border,
                                        width: 1.2,
                                      ),
                                      boxShadow: AppShadows.softCard,
                                    ),
                                    child: Text(
                                      '${_currentSlide + 1}/5 • ${context.tr(slide.badge)}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.primary,
                                        letterSpacing: 0.7,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 18),

                                  Text(
                                    context.tr(slide.title).replaceAll('\n', ' '),
                                    style: TextStyle(
                                      fontSize: 42,
                                      fontWeight: FontWeight.w900,
                                      color: AppColors.textPrimary,
                                      height: 1.12,
                                      letterSpacing: -1.1,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    context.tr(slide.description),
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      color: AppColors.textSecondary,
                                      height: 1.55,
                                    ),
                                  ),
                                  const SizedBox(height: 24),

                                  // Bullets Card
                                  SafiClayContainer(
                                    padding: const EdgeInsets.all(18),
                                    radius: 24,
                                    child: Column(
                                      children: slide.bullets
                                          .map(
                                            (b) => Padding(
                                              padding: const EdgeInsets.symmetric(
                                                vertical: 7,
                                              ),
                                              child: Row(
                                                children: [
                                                  Container(
                                                    width: 38,
                                                    height: 38,
                                                    decoration: BoxDecoration(
                                                      color: AppColors.secondarySurface,
                                                      borderRadius:
                                                          BorderRadius.circular(12),
                                                    ),
                                                    child: Icon(
                                                      b.icon,
                                                      size: 20,
                                                      color: AppColors.primary,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 14),
                                                  Expanded(
                                                    child: Text(
                                                      context.tr(b.text),
                                                      style: TextStyle(
                                                        fontSize: 14,
                                                        fontWeight: FontWeight.w700,
                                                        color: AppColors.textPrimary,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          )
                                          .toList(),
                                    ),
                                  ),
                                  const SizedBox(height: 24),

                                  Wrap(
                                    spacing: 14,
                                    runSpacing: 12,
                                    children: [
                                      SizedBox(
                                        width: 280,
                                        child: !isLast
                                            ? SafiClayButton(
                                                label: AppLocalizations.tr('Next'),
                                                icon: Icons.arrow_forward_rounded,
                                                onPressed: () =>
                                                    _selectSlide(_currentSlide + 1),
                                              )
                                            : SafiClayButton(
                                                label: AppLocalizations.tr('Get Started — Create Account'),
                                                icon: Icons.person_add_alt_1_rounded,
                                                onPressed: () =>
                                                    context.go('/auth/register'),
                                              ),
                                      ),
                                      SizedBox(
                                        width: 270,
                                        child: SafiClayButton(
                                          label: AppLocalizations.tr('I Already Have an Account'),
                                          isSecondary: true,
                                          onPressed: () => context.go('/auth/login'),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 16),

                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Row(
                                        children: List.generate(_slides.length, (i) {
                                          final active = i == _currentSlide;
                                          return GestureDetector(
                                            onTap: () => _selectSlide(i),
                                            child: AnimatedContainer(
                                              duration:
                                                  const Duration(milliseconds: 220),
                                              margin: const EdgeInsetsDirectional.only(end: 8),
                                              width: active ? 32 : 10,
                                              height: 8,
                                              decoration: BoxDecoration(
                                                color: active
                                                    ? AppColors.primary
                                                    : AppColors.border,
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                            ),
                                          );
                                        }),
                                      ),
                                      if (!isLast)
                                        TextButton(
                                          onPressed: () =>
                                              _selectSlide(_slides.length - 1),
                                          child: Text(
                                            context.tr('Skip to Final Step'),
                                            style: TextStyle(
                                              color: AppColors.textSecondary,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 44),

                          // Right Column: Emerald Claymorphic Product Visual Stage
                          Expanded(
                            flex: 10,
                            child: Container(
                              padding: const EdgeInsets.all(28),
                              decoration: BoxDecoration(
                                gradient: AppColors.heroShowcaseGradient,
                                borderRadius: BorderRadius.circular(36),
                                border: AppColors.isDark
                                    ? Border.all(
                                        color: AppColors.darkAccentPrimary
                                            .withValues(alpha: 0.25),
                                      )
                                    : null,
                                boxShadow: [
                                  BoxShadow(
                                    color: (AppColors.isDark
                                            ? Colors.black
                                            : AppColors.primaryDark)
                                        .withValues(alpha: 0.30),
                                    blurRadius: 42,
                                    offset: const Offset(0, 22),
                                  ),
                                ],
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Wrap(
                                    spacing: 10,
                                    runSpacing: 8,
                                    alignment: WrapAlignment.center,
                                    children: [
                                      _HeroMetricChip(
                                        label: 'USDT • TRON (TRC-20)',
                                        active: _currentSlide == 1,
                                      ),
                                      _HeroMetricChip(
                                        label: 'USDC • POLYGON NATIVE',
                                        active: _currentSlide == 2,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 30),

                                  AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 300),
                                    child: SafiFloatingMotion(
                                      key: ValueKey('desk_art_$_currentSlide'),
                                      distance: 6,
                                      child: slide.useAppIcon
                                          ? SafiClayContainer(
                                              padding: const EdgeInsets.all(28),
                                              radius: 38,
                                              child: const SafiPayAppIcon(size: 130),
                                            )
                                          : SafiClayContainer(
                                              padding: const EdgeInsets.all(22),
                                              radius: 38,
                                              child: SafiIllustration(
                                                type: slide.illustration,
                                                size: 190,
                                              ),
                                            ),
                                    ),
                                  ),
                                  const SizedBox(height: 28),

                                  const DesktopEmeraldVisaPreview(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroMetricChip extends StatelessWidget {
  final String label;
  final bool active;

  const _HeroMetricChip({required this.label, required this.active});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: active
            ? AppColors.primary.withValues(alpha: 0.35)
            : Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: active
              ? AppColors.accentMint
              : Colors.white.withValues(alpha: 0.16),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: active
              ? (AppColors.isDark
                  ? AppColors.darkAccentBright
                  : const Color(0xFF9DF2DC))
              : Colors.white.withValues(alpha: 0.85),
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _WelcomeQuickControls extends StatelessWidget {
  final WidgetRef ref;
  const _WelcomeQuickControls({required this.ref});

  @override
  Widget build(BuildContext context) {
    final currentLocale = ref.watch(localeProvider);
    final isDark = context.isDarkMode;
    final langLabel = switch (currentLocale) {
      'fa_af' => 'دری',
      'ps' => 'پښتو',
      _ => 'EN',
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: context.tr('Appearance & Theme'),
          onPressed: () {
            ref
                .read(themeModeProvider.notifier)
                .setThemeMode(isDark ? ThemeMode.light : ThemeMode.dark);
          },
          icon: Icon(
            isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
            size: 19,
            color: AppColors.primary,
          ),
        ),
        PopupMenuButton<String>(
          tooltip: context.tr('Language'),
          onSelected: (code) {
            if (code == 'en') {
              ref.read(localeProvider.notifier).setLocale('en');
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'en', child: Text('English (Active)')),
            PopupMenuItem(enabled: false, value: 'fa', child: Text('دری / فارسی — Soon')),
            PopupMenuItem(enabled: false, value: 'ps', child: Text('پښتو — Soon')),
            PopupMenuItem(enabled: false, value: 'ar', child: Text('العربية — Soon')),
            PopupMenuItem(enabled: false, value: 'de', child: Text('Deutsch — Soon')),
            PopupMenuItem(enabled: false, value: 'fr', child: Text('Français — Soon')),
            PopupMenuItem(enabled: false, value: 'tr', child: Text('Türkçe — Soon')),
            PopupMenuItem(enabled: false, value: 'ru', child: Text('Русский — Soon')),
          ],
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.secondarySurface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.language_rounded, size: 15, color: AppColors.primary),
                const SizedBox(width: 5),
                Text(
                  langLabel,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryDark,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _WelcomeSlide {
  final bool useAppIcon;
  final SafiIllustrationType illustration;
  final String badge;
  final String title;
  final String description;
  final List<_Bullet> bullets;

  const _WelcomeSlide({
    this.useAppIcon = false,
    required this.illustration,
    required this.badge,
    required this.title,
    required this.description,
    required this.bullets,
  });
}

class _Bullet {
  final IconData icon;
  final String text;

  const _Bullet(this.icon, this.text);
}
