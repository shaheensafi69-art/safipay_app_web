// ==============================================================================
// SCREEN 01: CLAYMORPHIC 5-SLIDE WELCOME EXPERIENCE (FIRST SCREEN)
// File: lib/features/onboarding/presentation/welcome_screen.dart
// - Starts directly as the first screen (no redundant splash screen)
// - No language button in top bar (English-only)
// - 5 animated Claymorphism slides explaining the complete SafiPay platform
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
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
          'Top up your SafiPay wallet effortlessly using USDT or USDC across TRC20, BEP20, and ERC20 networks with upfront, transparent fee previews.',
      bullets: [
        _Bullet(Icons.qr_code_2_rounded, 'Instant QR deposit addresses & network guides'),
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
    final isLast = _currentSlide == _slides.length - 1;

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
                    const Row(
                      children: [
                        SafiPayBrandMark(size: 40),
                        SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'SafiPay',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                                letterSpacing: -0.4,
                              ),
                            ),
                            Text(
                              'SAFI INTERNATIONAL CAPITAL',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textMuted,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    if (!isLast)
                      TextButton(
                        onPressed: () {
                          _pageController.animateToPage(
                            _slides.length - 1,
                            duration: const Duration(milliseconds: 420),
                            curve: Curves.easeOutCubic,
                          );
                        },
                        child: const Text(
                          'Skip',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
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
                                  color: Colors.white.withValues(alpha: 0.9),
                                  width: 1.2,
                                ),
                                boxShadow: AppShadows.softCard,
                              ),
                              child: Text(
                                '${index + 1}/5 • ${slide.badge}',
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primary,
                                  letterSpacing: 0.7,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),

                            Text(
                              slide.title,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                                height: 1.15,
                                letterSpacing: -0.7,
                              ),
                            ),
                            const SizedBox(height: 10),

                            Text(
                              slide.description,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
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
                                                b.text,
                                                style: const TextStyle(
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
                    label: 'Next',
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
                    label: 'Get Started — Create Account',
                    icon: Icons.person_add_alt_1_rounded,
                    onPressed: () => context.go('/auth/register'),
                  ),
                const SizedBox(height: 10),
                SafiClayButton(
                  label: 'I Already Have an Account',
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
