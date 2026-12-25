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
import '../../../core/validators/app_validators.dart';
import '../../../shared/models/models.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../shared/widgets/app_back_navigation_scope.dart';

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
      appBar: AppBar(leading: const SafiBackButton(), title: Text(AppLocalizations.tr('Get Your Virtual Card'))),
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
              Text(
                AppLocalizations.tr('SafiPay Platinum Virtual Visa'),
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                AppLocalizations.tr('Global online payments, cloud subscriptions, and seamless USD wallet funding.'),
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
                      Icon(Icons.verified_user_outlined, color: AppColors.warning),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          AppLocalizations.tr('Identity verification (KYC) must be approved before issuing a card.'),
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ),
                      TextButton(
                        onPressed: () => context.push('/kyc/introduction'),
                        child: Text(AppLocalizations.tr('Verify')),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 24),

              SafiClayButton(
                label: AppLocalizations.tr('Continue to Activity Policy'),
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
              Text(subtitle, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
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
      appBar: AppBar(leading: const SafiBackButton(), title: Text(AppLocalizations.tr('Card Activity Policy'))),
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
                    Row(
                      children: [
                        Icon(Icons.warning_amber_rounded, color: AppColors.error, size: 26),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            AppLocalizations.tr('Mandatory 60-Day Activity Requirement'),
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
                      AppLocalizations.localizeSystemMessage(
                        'Under the card program terms, every virtual Visa card must record at least ${AppFormatters.usd(settings.inactivityMinVolumeUsd)} in cumulative qualifying transactions over every ${settings.inactivityMaxDays} consecutive days.\n\n'
                        'Cards that remain below ${AppFormatters.usd(settings.inactivityMinVolumeUsd)} after ${settings.inactivityMaxDays} days will receive automated warnings on Day 45 and Day 55, and may be automatically closed on Day ${settings.inactivityMaxDays} to avoid recurring issuer maintenance costs.',
                      ),
                      style: TextStyle(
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
                    AppLocalizations.localizeSystemMessage(
                        'I understand and accept the ${settings.inactivityMaxDays}-day / ${AppFormatters.usd(settings.inactivityMinVolumeUsd)} qualifying activity requirement.'),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(height: 28),

              SafiClayButton(
                label: AppLocalizations.tr('Continue to Order Summary'),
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
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _countryCodeCtrl = TextEditingController(text: '1');
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  bool _prefilled = false;
  bool _isProcessing = false;
  String _fundingSource = 'AUTO'; // AUTO, USDT, USDC, USD_WALLET
  VirtualCardModel? _createdCard;
  String? _error;
  String? _orderIdempotencyKey;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _countryCodeCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  void _prefillFromProfile(UserProfile? profile) {
    if (_prefilled || profile == null) return;
    _prefilled = true;
    final normalizedName = AppValidators.normalizeKtapName(profile.fullName);
    if (_nameCtrl.text.isEmpty && normalizedName.isNotEmpty) {
      _nameCtrl.text = normalizedName.length <= 26
          ? normalizedName
          : normalizedName.substring(0, 26).trim();
    }
    if (_emailCtrl.text.isEmpty && profile.email.isNotEmpty) {
      _emailCtrl.text = profile.email;
    }
    final profPhone = (profile.phone ?? '').replaceAll(RegExp(r'\D'), '');
    if (_phoneCtrl.text.isEmpty && profPhone.isNotEmpty) {
      _phoneCtrl.text = profPhone;
    }
  }

  Future<void> _submitOrder() async {
    if (!(_formKey.currentState?.validate() ?? true)) {
      return;
    }
    final ccInt = int.tryParse(_countryCodeCtrl.text.trim());
    if (ccInt == null || ccInt <= 0) {
      setState(() => _error = 'Phone country code must be a positive integer.');
      return;
    }

    final draft = ref.read(cardOrderDraftProvider);
    // Keep exact same Idempotency-Key across retries of the same card order!
    _orderIdempotencyKey ??=
        draft.idempotencyKey.isNotEmpty
            ? draft.idempotencyKey
            : 'order_${DateTime.now().millisecondsSinceEpoch}_${_emailCtrl.text.trim().hashCode.abs()}';

    setState(() {
      _isProcessing = true;
      _error = null;
    });

    try {
      final res = await SupabaseService().invokeCardAction('issue', {
        'initialLoadUsd': draft.initialTopUpUsd,
        'accepted60DayPolicy': draft.accepted60DayPolicy,
        'fundingSource': _fundingSource,
        'card_holder_name': AppValidators.normalizeKtapName(_nameCtrl.text),
        'phone_country_code': ccInt,
        'phone': _phoneCtrl.text.trim(),
        'email': _emailCtrl.text.trim(),
        'idempotencyKey': _orderIdempotencyKey,
      });

      final cardJson = res['card'] as Map<String, dynamic>?;
      if (cardJson == null) {
        throw const AppException(
          'Card issuance did not return a confirmed provider card record.',
        );
      }

      refreshAllFinancialData(ref);
      setState(() {
        _isProcessing = false;
        _orderIdempotencyKey = null;
        _createdCard = VirtualCardModel.fromJson(cardJson);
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
    final profile = ref.watch(userProfileProvider).valueOrNull;
    _prefillFromProfile(profile);
    final settings =
        ref.watch(platformSettingsProvider).valueOrNull ?? const PlatformSettingsModel();
    final usdWallet = ref.watch(walletSummaryProvider).valueOrNull;
    final cryptoOverview = ref.watch(stablecoinWalletProvider).valueOrNull;
    final total = settings.cardIssuanceFeeUsd + draft.initialTopUpUsd;
    final cryptoFeePct = settings.cryptoTopupFeePercent;
    final usdtAvail = cryptoOverview?.usdt.availableDouble ?? 0.0;
    final usdcAvail = cryptoOverview?.usdc.availableDouble ?? 0.0;
    final usdAvail = usdWallet?.usdAvailable ?? 0.0;

    double requiredCryptoFor(String asset) {
      final rate = asset == 'USDC' ? 1.0 : 0.9995;
      final netFactor = (1.0 - (cryptoFeePct / 100.0)) * rate;
      if (netFactor <= 0) return total;
      return total / netFactor;
    }

    final effectiveSource = _fundingSource != 'AUTO'
        ? _fundingSource
        : (usdAvail >= total
            ? 'USD_WALLET'
            : (usdtAvail >= requiredCryptoFor('USDT')
                ? 'USDT'
                : (usdcAvail >= requiredCryptoFor('USDC') ? 'USDC' : 'AUTO')));

    // Screen 41: Processing
    if (_isProcessing) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: DedicatedLightSceneBackground(
          tintColor: AppColors.secondarySurface,
          child: Center(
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
                    AppLocalizations.tr('Issuing Your Virtual Visa Card...'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                  SizedBox(height: 8),
                  Text(
                    AppLocalizations.tr('Connecting to Ktap card engine and loading initial balance.'),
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
                  Text(
                    AppLocalizations.tr('Card Successfully Created!'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    AppLocalizations.localizeSystemMessage(
                        'Your SafiPay Virtual Visa ending in •••• ${_createdCard!.last4} is ready for immediate use.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 32),
                  SafiClayButton(
                    label: AppLocalizations.tr('View Card'),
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
      appBar: AppBar(leading: const SafiBackButton(), title: Text(AppLocalizations.tr('Card Order Summary'))),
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

              Text(
                AppLocalizations.tr('Select Initial Card Top-Up'),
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
                            color: selected ? AppColors.onPrimary : AppColors.textPrimary,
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
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        AppLocalizations.tr('Cardholder Details (Latin Standard)'),
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        AppLocalizations.tr('Printed name must use Latin characters only (max 26 characters). Non-Latin scripts cannot be issued.'),
                        style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _nameCtrl,
                        textCapitalization: TextCapitalization.characters,
                        decoration: InputDecoration(
                          labelText: AppLocalizations.tr('Cardholder Name (Latin)'),
                          hintText: 'E.g. SHAHEEN SAFI',
                        ),
                        validator: AppValidators.ktapCardholderName,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          SizedBox(
                            width: 96,
                            child: TextFormField(
                              controller: _countryCodeCtrl,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText: AppLocalizations.tr('Code'),
                                hintText: '1',
                              ),
                              validator: (v) {
                                final n = int.tryParse((v ?? '').trim());
                                return (n == null || n <= 0)
                                    ? AppLocalizations.tr('Invalid')
                                    : null;
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: _phoneCtrl,
                              keyboardType: TextInputType.phone,
                              decoration: InputDecoration(
                                labelText: AppLocalizations.tr('Mobile Digits Only'),
                                hintText: '5551234567',
                              ),
                              validator: AppValidators.ktapSubscriberPhone,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          labelText: AppLocalizations.tr('Cardholder Email'),
                        ),
                        validator: AppValidators.email,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              SafiClayContainer(
                radius: 24,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppLocalizations.tr('Payment Source'),
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final opt in [
                          ('AUTO', 'Auto'),
                          ('USDT', 'USDT (${usdtAvail.toStringAsFixed(2)})'),
                          ('USDC', 'USDC (${usdcAvail.toStringAsFixed(2)})'),
                          ('USD_WALLET', 'USD (${AppFormatters.usd(usdAvail)})'),
                        ])
                          ChoiceChip(
                            label: Text(
                              opt.$2,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: _fundingSource == opt.$1
                                    ? AppColors.onPrimary
                                    : AppColors.textPrimary,
                              ),
                            ),
                            selected: _fundingSource == opt.$1,
                            selectedColor: AppColors.primaryDark,
                            backgroundColor: AppColors.secondarySurface,
                            onSelected: (_) =>
                                setState(() => _fundingSource = opt.$1),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              SafiClayContainer(
                radius: 24,
                child: Column(
                  children: [
                    _SummaryRow('Card Issuance Fee', AppFormatters.usd(settings.cardIssuanceFeeUsd)),
                    const SizedBox(height: 12),
                    _SummaryRow('Initial Card Balance', AppFormatters.usd(draft.initialTopUpUsd)),
                    if (effectiveSource == 'USDT' || effectiveSource == 'USDC') ...[
                      const SizedBox(height: 12),
                      _SummaryRow(
                        'Crypto Conversion Fee (${cryptoFeePct.toStringAsFixed(2)}%)',
                        AppFormatters.usd(requiredCryptoFor(effectiveSource) - total),
                      ),
                    ] else ...[
                      const SizedBox(height: 12),
                      const _SummaryRow('Float Loading Fee', '\$0.00'),
                    ],
                    const Divider(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          AppLocalizations.tr('Total Payable from Wallet'),
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              AppFormatters.usd(total),
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 19,
                                color: AppColors.primary,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                            if (effectiveSource == 'USDT' || effectiveSource == 'USDC')
                              Text(
                                '≈ ${requiredCryptoFor(effectiveSource).toStringAsFixed(2)} $effectiveSource',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),

              SafiClayButton(
                label:
                    '${AppLocalizations.tr('Pay')} ${AppFormatters.usd(total)} • ${AppLocalizations.tr('Issue Card')}',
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
        Text(AppLocalizations.tr(label), style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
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
