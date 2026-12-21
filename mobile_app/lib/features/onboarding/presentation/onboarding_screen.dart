// ==============================================================================
// SCREENS 03-07: 5-SLIDE COMPREHENSIVE ONBOARDING TOUR
// File: lib/features/onboarding/presentation/onboarding_screen.dart
// Explains all core SafiPay features: Wallet, Virtual Visa, P2P, Visa Direct, Security.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../app/localization/app_localizations.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/security/app_security.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pageController = PageController();
  int _currentPage = 0;

  static const _slides = [
    _OnboardingSlideData(
      illustration: SafiIllustrationType.onboardingGlobal,
      badge: '1 OF 5 • GLOBAL WALLET',
      title: 'One Account,\nGlobal Possibilities.',
      description:
          'Hold a USD-denominated wallet designed for international commerce. Track your available and pending balances in real time with transparent ledger records.',
      highlights: [
        'USD, USDT & USDC unified wallet overview',
        'Multi-network deposits (TRC20, BEP20, ERC20)',
        'Clear upfront fee breakdowns with zero surprises',
      ],
    ),
    _OnboardingSlideData(
      illustration: SafiIllustrationType.onboardingCard,
      badge: '2 OF 5 • VIRTUAL VISA',
      title: 'Your International\nVirtual Visa Card.',
      description:
          'Issue a SafiPay Platinum Virtual Visa card for global e-commerce, software subscriptions, travel bookings, and online services.',
      highlights: [
        'Instant load & unload from your SafiPay wallet',
        'Biometric & PIN-protected PAN and CVV reveal',
        'One-tap freeze, unfreeze, and 60-day activity monitor',
      ],
    ),
    _OnboardingSlideData(
      illustration: SafiIllustrationType.transferSuccess,
      badge: '3 OF 5 • INSTANT P2P',
      title: 'Zero-Fee Internal\nSafiPay Transfers.',
      description:
          'Send USD to family, teammates, and freelancers on SafiPay in seconds using their @SafiTag, email address, or phone number.',
      highlights: [
        'Instant settlement with \$0.00 internal transfer fee',
        'Verified recipient lookup before you confirm',
        'Shareable official receipts for every transfer',
      ],
    ),
    _OnboardingSlideData(
      illustration: SafiIllustrationType.depositSuccess,
      badge: '4 OF 5 • VISA DIRECT',
      title: 'Push-to-Card &\nGlobal Payouts.',
      description:
          'Use eligible Visa Direct rails to receive supported push-to-card settlements or send USD directly to external 16-digit Visa cards.',
      highlights: [
        'Direct Visa card settlement visibility',
        'Upfront fee & processing status tracking',
        'Full transaction audit trail and receipts',
      ],
    ),
    _OnboardingSlideData(
      illustration: SafiIllustrationType.onboardingSecurity,
      badge: '5 OF 5 • BANK-GRADE SECURITY',
      title: 'Simple. Secure.\nCompliance-First.',
      description:
          'Every financial operation is backed by an ACID double-entry ledger, encrypted KYC document storage, 6-digit PIN, and biometric authentication.',
      highlights: [
        'Private encrypted KYC document & selfie vault',
        '6-digit security PIN + Face ID / Fingerprint unlock',
        '24/7 card freeze controls & real-time activity alerts',
      ],
    ),
  ];

  Future<void> _finishOnboarding() async {
    await AppSecurity.setOnboardingDone(true);
    if (!mounted) return;
    context.go('/auth/register');
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _currentPage == _slides.length - 1;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: DedicatedLightSceneBackground(
        tintColor: AppColors.secondarySurface,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            child: Column(
              children: [
                // Top Row: Back + Brand Logo + Skip
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      onPressed: () {
                        if (_currentPage > 0) {
                          _pageController.previousPage(
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeOut,
                          );
                        } else {
                          context.go('/welcome');
                        }
                      },
                      icon: Icon(Icons.arrow_back_rounded, color: AppColors.textPrimary),
                    ),
                    Row(
                      children: [
                        SafiPayBrandMark(size: 26, showContainer: false),
                        SizedBox(width: 6),
                        Text(
                          context.t('appName'),
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    TextButton(
                      onPressed: _finishOnboarding,
                      child: Text(
                        context.tr('Skip'),
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),

                // 5-Slide PageView
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: _slides.length,
                    onPageChanged: (index) => setState(() => _currentPage = index),
                    itemBuilder: (context, index) {
                      final slide = _slides[index];
                      return SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const SizedBox(height: 8),
                            SafiIllustration(type: slide.illustration, size: 158),
                            const SizedBox(height: 24),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                              decoration: BoxDecoration(
                                color: AppColors.secondarySurface,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                context.tr(slide.badge),
                                style: TextStyle(
                                  color: AppColors.primary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.7,
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              context.tr(slide.title),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 27,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                                height: 1.18,
                                letterSpacing: -0.6,
                              ),
                            ),
                            const SizedBox(height: 12),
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
                            SafiCardContainer(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                children: slide.highlights
                                    .map(
                                      (h) => Padding(
                                        padding: const EdgeInsets.symmetric(vertical: 5),
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.check_circle_rounded,
                                              size: 18,
                                              color: AppColors.success,
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Text(
                                                context.tr(h),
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

                // 5 Progress Dots
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(_slides.length, (i) {
                    final active = i == _currentPage;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: active ? 28 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: active ? AppColors.primary : AppColors.border,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 20),

                ElevatedButton(
                  onPressed: () {
                    if (isLast) {
                      _finishOnboarding();
                    } else {
                      _pageController.nextPage(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOut,
                      );
                    }
                  },
                  child: Text(isLast
                      ? context.tr('Create SafiPay Account')
                      : context.tr('Next')),
                ),
                const SizedBox(height: 8),
                if (isLast)
                  TextButton(
                    onPressed: () => context.go('/auth/login'),
                    child: Text(
                      context.t('alreadyHaveAccount'),
                      style: TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OnboardingSlideData {
  final SafiIllustrationType illustration;
  final String badge;
  final String title;
  final String description;
  final List<String> highlights;

  const _OnboardingSlideData({
    required this.illustration,
    required this.badge,
    required this.title,
    required this.description,
    required this.highlights,
  });
}
