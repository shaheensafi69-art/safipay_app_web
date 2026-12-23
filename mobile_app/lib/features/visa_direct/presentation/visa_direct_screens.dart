// ==============================================================================
// SCREENS 49-53: VISA DIRECT RECEIVE, SEND, REVIEW, PROCESSING & RESULT
// File: lib/features/visa_direct/presentation/visa_direct_screens.dart
// ==============================================================================

import 'package:safipay_app/core/utils/payment_amount.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

/// Screen 49: Receive Money via Visa Direct
class VisaDirectReceiveScreen extends ConsumerWidget {
  const VisaDirectReceiveScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cards = ref.watch(virtualCardsProvider).valueOrNull ?? [];
    final settings =
        ref.watch(platformSettingsProvider).valueOrNull ?? const PlatformSettingsModel();
    final activeCard = cards.isNotEmpty ? cards.first : null;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(leading: const SafiBackButton(), 
        title: Text(AppLocalizations.tr('Receive via Visa Direct')),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SafiClayContainer(
                radius: 26,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        Text(
                          AppLocalizations.tr('Push-to-Card Deposits'),
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                        ),
                        SafiStatusBadge.fromStatus(
                          activeCard != null ? 'ELIGIBLE' : 'NO CARD',
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      AppLocalizations.tr('Receive eligible Visa Direct payouts to your virtual Visa card number where supported by the sending platform and issuer.'),
                      style: TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.45),
                    ),
                    const SizedBox(height: 18),
                    if (activeCard != null) ...[
                      Text(
                        AppLocalizations.tr('Your Card Reference'),
                        style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              AppFormatters.maskPan(activeCard.last4),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () => context.go('/cards'),
                              icon: const Icon(Icons.visibility_outlined, size: 17),
                              label: Text(AppLocalizations.tr('Reveal Full PAN')),
                            ),
                          ],
                        ),
                      ),
                    ] else
                      SafiClayButton(
                        label: AppLocalizations.tr('Issue a Virtual Visa Card First'),
                        icon: Icons.credit_card_rounded,
                        onPressed: () => context.push('/cards/order'),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              SafiClayContainer(
                radius: 24,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppLocalizations.tr('Fees & Restrictions'),
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                    ),
                    const SizedBox(height: 12),
                    _InfoLine('Applicable Fee', '${settings.visaDirectFeePercent.toStringAsFixed(2)}% per settled deposit'),
                    const Divider(height: 20),
                    const _InfoLine('Settlement Currency', 'USD'),
                    const Divider(height: 20),
                    Text(
                      AppLocalizations.tr('Important Note: Availability depends on the external sender platform, regional rules, and issuer permissions.'),
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              SafiClayButton(
                label: AppLocalizations.tr('Receive via @SafiTag QR Instead'),
                icon: Icons.qr_code_2_rounded,
                isSecondary: true,
                onPressed: () => context.push('/receive'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  final String label;
  final String value;

  const _InfoLine(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.spaceBetween,
      children: [
        Text(AppLocalizations.tr(label), style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
        Text(AppLocalizations.localizeSystemMessage(value), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
      ],
    );
  }
}

/// Screen 50: Send Money to Another Visa Card
class VisaDirectSendScreen extends ConsumerStatefulWidget {
  const VisaDirectSendScreen({super.key});

  @override
  ConsumerState<VisaDirectSendScreen> createState() =>
      _VisaDirectSendScreenState();
}

class _VisaDirectSendScreenState extends ConsumerState<VisaDirectSendScreen> {
  final _formKey = GlobalKey<FormState>();
  final _cardCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();

  void _review() {
    if (!_formKey.currentState!.validate()) return;
    final amount = parsePaymentAmount(_amountCtrl.text) ?? 0.0;
    ref.read(transferDraftProvider.notifier).state = TransferDraft(
      destinationCardNumber: _cardCtrl.text.replaceAll(RegExp(r'\s+'), ''),
      recipientName: _nameCtrl.text.trim(),
      amountUsd: amount,
    );
    context.push('/visa-direct/review');
  }

  @override
  void dispose() {
    _cardCtrl.dispose();
    _nameCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(leading: const SafiBackButton(), title: Text(AppLocalizations.tr('Visa Direct Send'))),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  AppLocalizations.tr('Send to External Visa Card'),
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(
                  AppLocalizations.tr('Transfer USD directly to an eligible external 16-digit Visa card.'),
                  style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 20),

                SafiCardContainer(
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _cardCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        maxLength: 16,
                        validator: AppValidators.cardNumber16,
                        decoration: InputDecoration(
                          labelText: AppLocalizations.tr('Destination 16-Digit Visa Card Number'),
                          counterText: '',
                          prefixIcon: Icon(Icons.credit_card_rounded, size: 20),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _nameCtrl,
                        textCapitalization: TextCapitalization.words,
                        validator: (v) => AppValidators.requiredField(v, label: AppLocalizations.tr('Recipient name')),
                        decoration: InputDecoration(
                          labelText: AppLocalizations.tr('Cardholder Name'),
                          prefixIcon: Icon(Icons.person_outline_rounded, size: 20),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _amountCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        validator: (v) => AppValidators.positiveAmount(v, min: 5.0),
                        decoration: InputDecoration(
                          labelText: AppLocalizations.tr('Amount (USD)'),
                          prefixText: '\$ ',
                          prefixIcon: Icon(Icons.attach_money_rounded, size: 20),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                ElevatedButton(
                  onPressed: _review,
                  child: Text(AppLocalizations.tr('Review Visa Direct Transfer')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Screens 51, 52 & 53: Visa Direct Review, Processing & Result
class VisaDirectReviewScreen extends ConsumerStatefulWidget {
  const VisaDirectReviewScreen({super.key});

  @override
  ConsumerState<VisaDirectReviewScreen> createState() =>
      _VisaDirectReviewScreenState();
}

class _VisaDirectReviewScreenState
    extends ConsumerState<VisaDirectReviewScreen> {
  bool _processing = false;
  Map<String, dynamic>? _result;
  String? _error;

  Future<void> _execute() async {
    if (_processing || _result != null) return;
    final draft = ref.read(transferDraftProvider);
    setState(() {
      _processing = true;
      _error = null;
    });

    try {
      final res = await SupabaseService().sendVisaDirect(
        destinationCardNumber: draft.destinationCardNumber,
        recipientName: draft.recipientName,
        amountUsd: draft.amountUsd,
      );
      if (!mounted) return;
      refreshAllFinancialData(ref);
      setState(() {
        _processing = false;
        _result = res;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _processing = false;
        _error = AppException.readable(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(transferDraftProvider);
    final settings =
        ref.watch(platformSettingsProvider).valueOrNull ?? const PlatformSettingsModel();
    final fee = draft.amountUsd * (settings.visaDirectFeePercent / 100);
    final total = draft.amountUsd + fee;
    final maskedDest = draft.destinationCardNumber.length >= 4
        ? AppFormatters.maskPan(
            draft.destinationCardNumber.substring(draft.destinationCardNumber.length - 4),
          )
        : draft.destinationCardNumber;

    if (_processing) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: AppColors.primary),
              SizedBox(height: 20),
              Text(
                AppLocalizations.tr('Processing Visa Direct Transfer...'),
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
      );
    }

    if (_result != null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: DedicatedLightSceneBackground(
          tintColor: AppColors.successSoft,
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(
                    child: SafiIllustration(
                      type: SafiIllustrationType.transferSuccess,
                      size: 152,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Center(
                    child: SafiStatusBadge.fromStatus(
                      _result!['status']?.toString() ?? 'PROCESSING',
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    AppLocalizations.tr(_result!['simulationMode'] == true
                        ? 'Test only · No funds moved'
                        : 'Visa Direct Submitted'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${AppLocalizations.tr('Reference')}: ${_result!['providerRef']}',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 28),
                  ElevatedButton(
                    onPressed: () => context.go('/home'),
                    child: Text(AppLocalizations.tr('Done')),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(leading: const SafiBackButton(), title: Text(AppLocalizations.tr('Review Transfer'))),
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
              SafiCardContainer(
                child: Column(
                  children: [
                    _InfoLine('Destination Card', maskedDest),
                    const Divider(height: 22),
                    _InfoLine('Cardholder', draft.recipientName),
                    const Divider(height: 22),
                    _InfoLine('Transfer Amount', AppFormatters.usd(draft.amountUsd)),
                    const Divider(height: 22),
                    _InfoLine(
                      'Visa Direct Fee (${settings.visaDirectFeePercent.toStringAsFixed(2)}%)',
                      AppFormatters.usd(fee),
                    ),
                    const Divider(height: 22),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(AppLocalizations.tr('Total Debit'), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                        Text(
                          AppFormatters.usd(total),
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 18,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _execute,
                child: Text(AppLocalizations.tr('Confirm & Send via Visa Direct')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
