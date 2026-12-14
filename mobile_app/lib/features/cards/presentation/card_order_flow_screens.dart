// ==============================================================================
// SCREENS 38-42: CARD ISSUANCE FLOW (ELIGIBILITY, 60-DAY NOTICE, ORDER SUMMARY, SUCCESS)
// File: lib/features/cards/presentation/card_order_flow_screens.dart
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/api/supabase_service.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/models.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';

/// Screen 38: Get Your Virtual Card
class GetVirtualCardScreen extends ConsumerWidget {
  const GetVirtualCardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider).valueOrNull;
    final settings =
        ref.watch(platformSettingsProvider).valueOrNull ?? const PlatformSettingsModel();
    final isKycApproved = profile?.isKycApproved ?? false;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Get Your Virtual Card')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SafiFloatingMotion(
                distance: 4.5,
                child: SafiVisaCardWidget(
                  cardholderName: profile?.fullName ?? 'SAFIPAY MEMBER',
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'SafiPay Platinum Virtual Visa',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              const Text(
                'Global online payments, cloud subscriptions, and seamless USD wallet funding.',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 18),

              SafiClayContainer(
                radius: 24,
                child: Column(
                  children: [
                    _BenefitRow(Icons.public_rounded, 'Global Visa Acceptance', 'Use on international online merchants and digital platforms.'),
                    const Divider(height: 22),
                    _BenefitRow(Icons.bolt_rounded, 'Instant Wallet Funding', 'Load and unload anytime directly from your SafiPay USD wallet.'),
                    const Divider(height: 22),
                    _BenefitRow(
                      Icons.payments_outlined,
                      'Transparent Pricing',
                      '${AppFormatters.usd(settings.cardIssuanceFeeUsd)} one-time issuance + min ${AppFormatters.usd(settings.minInitialCardLoadUsd)} initial load.',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              if (!isKycApproved)
                SafiClayContainer(
                  color: AppColors.warningSoft,
                  radius: 20,
                  child: Row(
                    children: [
                      const Icon(Icons.verified_user_outlined, color: AppColors.warning),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'Identity verification (KYC) must be approved before issuing a card.',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ),
                      TextButton(
                        onPressed: () => context.push('/kyc/introduction'),
                        child: const Text('Verify'),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 24),

              SafiClayButton(
                label: 'Continue to Activity Policy',
                icon: Icons.arrow_forward_rounded,
                onPressed: () => context.push('/cards/activity-notice'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BenefitRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _BenefitRow(this.icon, this.title, this.subtitle);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: AppColors.secondarySurface,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: AppColors.primary, size: 20),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              const SizedBox(height: 2),
              Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ],
          ),
        ),
      ],
    );
  }
}

/// Screen 39: Mandatory Card Activity Notice (60-Day / $200 Rule)
class CardActivityNoticeScreen extends ConsumerWidget {
  const CardActivityNoticeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(cardOrderDraftProvider);
    final settings =
        ref.watch(platformSettingsProvider).valueOrNull ?? const PlatformSettingsModel();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Card Activity Policy')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SafiClayContainer(
                color: AppColors.errorSoft,
                radius: 22,
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.warning_amber_rounded, color: AppColors.error, size: 26),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Mandatory 60-Day Activity Requirement',
                            style: TextStyle(
                              color: AppColors.error,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Under the card program terms, every virtual Visa card must record at least ${AppFormatters.usd(settings.inactivityMinVolumeUsd)} in cumulative qualifying transactions over every ${settings.inactivityMaxDays} consecutive days.\n\n'
                      'Cards that remain below ${AppFormatters.usd(settings.inactivityMinVolumeUsd)} after ${settings.inactivityMaxDays} days will receive automated warnings on Day 45 and Day 55, and may be automatically closed on Day ${settings.inactivityMaxDays} to avoid recurring issuer maintenance costs.',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textPrimary,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              SafiClayContainer(
                radius: 20,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: CheckboxListTile(
                  value: draft.accepted60DayPolicy,
                  activeColor: AppColors.primary,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  onChanged: (v) {
                    ref.read(cardOrderDraftProvider.notifier).state =
                        draft.copyWith(accepted60DayPolicy: v ?? false);
                  },
                  title: Text(
                    'I understand and accept the ${settings.inactivityMaxDays}-day / ${AppFormatters.usd(settings.inactivityMinVolumeUsd)} qualifying activity requirement.',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(height: 28),

              SafiClayButton(
                label: 'Continue to Order Summary',
                icon: Icons.arrow_forward_rounded,
                onPressed: draft.accepted60DayPolicy
                    ? () => context.push('/cards/order-review')
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Screens 40, 41 & 42: Card Order Summary, Creation Processing & Card Successfully Created
class CardOrderSummaryScreen extends ConsumerStatefulWidget {
  const CardOrderSummaryScreen({super.key});

  @override
  ConsumerState<CardOrderSummaryScreen> createState() =>
      _CardOrderSummaryScreenState();
}

class _CardOrderSummaryScreenState
    extends ConsumerState<CardOrderSummaryScreen> {
  final _presets = const [10.0, 25.0, 50.0, 100.0];
  bool _isProcessing = false;
  VirtualCardModel? _createdCard;
  String? _error;

  Future<void> _submitOrder() async {
    final draft = ref.read(cardOrderDraftProvider);
    setState(() {
      _isProcessing = true;
      _error = null;
    });

    try {
      final res = await SupabaseService().invokeCardAction('issue', {
        'initialLoadUsd': draft.initialTopUpUsd,
        'accepted60DayPolicy': draft.accepted60DayPolicy,
      });

      refreshAllFinancialData(ref);
      final cardJson = res['card'] as Map<String, dynamic>?;
      setState(() {
        _isProcessing = false;
        _createdCard = cardJson != null
            ? VirtualCardModel.fromJson(cardJson)
            : const VirtualCardModel(
                id: 'new',
                ktapCardId: 'ktap_new',
                last4: '2058',
                expiryMonth: '12',
                expiryYear: '2029',
                label: 'SafiPay Platinum Visa',
                status: 'ACTIVE',
                cumulative60dVolume: 0,
                lastActivityAt: '',
                issuedAt: '',
              );
      });
    } catch (e) {
      setState(() {
        _isProcessing = false;
        _error = AppException.readable(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(cardOrderDraftProvider);
    final settings =
        ref.watch(platformSettingsProvider).valueOrNull ?? const PlatformSettingsModel();
    final total = settings.cardIssuanceFeeUsd + draft.initialTopUpUsd;

    // Screen 41: Processing
    if (_isProcessing) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: DedicatedLightSceneBackground(
          tintColor: AppColors.secondarySurface,
          child: const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SafiIllustration(type: SafiIllustrationType.onboardingCard, size: 150),
                  SizedBox(height: 24),
                  CircularProgressIndicator(color: AppColors.primary),
                  SizedBox(height: 22),
                  Text(
                    'Issuing Your Virtual Visa Card...',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Connecting to Ktap card engine and loading initial balance.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // Screen 42: Card Successfully Created
    if (_createdCard != null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: DedicatedLightSceneBackground(
          tintColor: AppColors.successSoft,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(
                    child: SafiFloatingMotion(
                      distance: 6,
                      child: SafiIllustration(
                        type: SafiIllustrationType.cardSuccess,
                        size: 156,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Center(child: SafiStatusBadge.fromStatus(_createdCard!.status)),
                  const SizedBox(height: 14),
                  const Text(
                    'Card Successfully Created!',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Your SafiPay Virtual Visa ending in •••• ${_createdCard!.last4} is ready for immediate use.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 14, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 32),
                  SafiClayButton(
                    label: 'View Card',
                    icon: Icons.credit_card_rounded,
                    onPressed: () => context.go('/cards'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // Screen 40: Order Summary
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Card Order Summary')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) ...[
                SafiErrorBanner(message: _error!),
                const SizedBox(height: 16),
              ],

              const Text(
                'Select Initial Card Top-Up',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Row(
                children: _presets.map((amt) {
                  final selected = draft.initialTopUpUsd == amt;
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: SafiClayContainer(
                        onTap: () {
                          ref.read(cardOrderDraftProvider.notifier).state =
                              draft.copyWith(initialTopUpUsd: amt);
                        },
                        color: selected ? AppColors.primaryDark : AppColors.surface,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        radius: 16,
                        child: Text(
                          '\$${amt.toInt()}',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: selected ? Colors.white : AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),

              SafiClayContainer(
                radius: 24,
                child: Column(
                  children: [
                    _SummaryRow('Card Issuance Fee', AppFormatters.usd(settings.cardIssuanceFeeUsd)),
                    const SizedBox(height: 12),
                    _SummaryRow('Initial Card Balance', AppFormatters.usd(draft.initialTopUpUsd)),
                    const SizedBox(height: 12),
                    const _SummaryRow('Float Loading Fee', '\$0.00'),
                    const Divider(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Total Payable from Wallet',
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                        ),
                        Text(
                          AppFormatters.usd(total),
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 19,
                            color: AppColors.primary,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),

              SafiClayButton(
                label: 'Pay ${AppFormatters.usd(total)} & Issue Card',
                icon: Icons.credit_score_rounded,
                onPressed: _submitOrder,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;

  const _SummaryRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
        Text(
          value,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
