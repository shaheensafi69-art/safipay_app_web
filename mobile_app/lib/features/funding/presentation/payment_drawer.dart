import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import '../../../app/constants/app_config.dart';
import '../../../app/localization/app_localizations.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/utils/payment_amount.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/brand_logos.dart';
import '../../transfers/presentation/transfer_screens.dart'
    show createTransferKey;

import '../../../shared/widgets/app_back_navigation_scope.dart';

enum PaymentRail { card, applePay, googlePay, paypal }

void openPaymentDrawer(
  BuildContext context, {
  bool crypto = false,
  PaymentRail? initialRail,
}) {
  Navigator.of(context, rootNavigator: true).push<void>(
    MaterialPageRoute<void>(
      builder: (_) =>
          _FullScreenPaymentPage(crypto: crypto, initialRail: initialRail),
    ),
  );
}

class _FullScreenPaymentPage extends StatelessWidget {
  const _FullScreenPaymentPage({
    required this.crypto,
    this.initialRail,
  });
  final bool crypto;
  final PaymentRail? initialRail;

  @override
  Widget build(BuildContext context) {
    final pageTitle = crypto
        ? context.tr('Buy Crypto')
        : switch (initialRail) {
            PaymentRail.paypal => context.tr('PayPal'),
            PaymentRail.applePay => context.tr('Apple Pay'),
            PaymentRail.googlePay => context.tr('Google Pay'),
            PaymentRail.card => context.tr('Credit / Debit Card'),
            null => context.t('addFunds'),
          };
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          pageTitle,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        centerTitle: true,
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 16),
            child: Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.secondarySurface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.verified_user_rounded,
                        size: 13, color: AppColors.primaryDark),
                    const SizedBox(width: 4),
                    Text(
                      'TLS',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: PaymentDrawer(
              crypto: crypto,
              initialRail: initialRail,
            ),
          ),
        ),
      ),
    );
  }
}

int fundingNet(int cents) => cents - (cents * 6 + 50) ~/ 100;
String money(int cents) => '\$${(cents / 100).toStringAsFixed(2)}';

class PaymentDrawer extends ConsumerStatefulWidget {
  const PaymentDrawer({
    super.key,
    required this.crypto,
    this.initialRail,
  });
  final bool crypto;
  final PaymentRail? initialRail;
  @override
  ConsumerState<PaymentDrawer> createState() => _PaymentState();
}

class _PaymentState extends ConsumerState<PaymentDrawer> {
  final _amountController = TextEditingController();
  String? selection, error;
  late bool _isCrypto;
  String cryptoAsset = 'USDC';
  int cents = 0;
  bool busy = false;
  String key = createTransferKey();

  @override
  void initState() {
    super.initState();
    _isCrypto = widget.crypto;
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  void _setQuickAmount(int dollars) {
    if (busy) return;
    _amountController.text = dollars.toString();
    setState(() {
      cents = dollars * 100;
      key = createTransferKey();
      error = null;
    });
  }

  Future<void> start(String? card, PaymentRail rail) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final session =
          ref.read(supabaseServiceProvider).client.auth.currentSession;
      if (session == null) throw StateError('Sign in');
      final endpoint =
          Uri.parse(AppConfig.backendApiBaseUrl).resolve('/api/wallet/pay');
      if (endpoint.scheme != 'https' ||
          endpoint.host != 'adminpanelmanage.safipay.net') {
        throw StateError('Invalid host');
      }
      final r = await http
          .post(
            endpoint,
            headers: {
              'Authorization': 'Bearer ${session.accessToken}',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'kind': _isCrypto ? 'crypto' : 'card',
              if (_isCrypto) 'asset': cryptoAsset,
              if (!_isCrypto) 'cardId': card,
              'requestId': key,
              'cents': cents,
            }),
          )
          .timeout(const Duration(seconds: 25));
      if (!mounted) return;
      final data = jsonDecode(r.body);
      if (r.statusCode != 200) {
        setState(() => error = data['error'] ?? 'Unable to prepare payment.');
        return;
      }

      if (kIsWeb) {
        final ticket = data['ticket'] as String;
        if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(ticket)) {
          throw StateError('Invalid session');
        }
        if (!await launchUrl(
          endpoint.replace(fragment: ticket),
          mode: LaunchMode.platformDefault,
          webOnlyWindowName: '_self',
        )) {
          throw StateError('Could not launch');
        }
        if (mounted) Navigator.pop(context);
        return;
      }

      final paymentIntentId = (data['paymentIntentId'] as String?) ?? '';
      final clientSecret = (data['clientSecret'] as String?) ?? '';
      final publishableKey = (data['publishableKey'] as String?) ??
          AppConfig.stripePublishableKey;
      final testMode = data['testMode'] == true;
      if (clientSecret.isEmpty || publishableKey.isEmpty) {
        throw StateError('Missing payment session');
      }

      if (Stripe.publishableKey != publishableKey) {
        Stripe.publishableKey = publishableKey;
        Stripe.merchantIdentifier = 'merchant.net.safipay.app';
        await Stripe.instance.applySettings();
      }

      try {
        if (rail == PaymentRail.googlePay) {
          await Stripe.instance.confirmPlatformPayPaymentIntent(
            clientSecret: clientSecret,
            confirmParams: PlatformPayConfirmParams.googlePay(
              googlePay: GooglePayParams(
                testEnv: testMode,
                merchantName: 'SafiPay',
                merchantCountryCode: 'GB',
                currencyCode: 'USD',
              ),
            ),
          );
        } else if (rail == PaymentRail.applePay) {
          await Stripe.instance.confirmPlatformPayPaymentIntent(
            clientSecret: clientSecret,
            confirmParams: PlatformPayConfirmParams.applePay(
              applePay: ApplePayParams(
                merchantCountryCode: 'GB',
                currencyCode: 'USD',
                cartItems: [
                  ApplePayCartSummaryItem.immediate(
                    label: _isCrypto
                        ? 'SafiPay $cryptoAsset Vault'
                        : 'SafiPay Visa Top-up',
                    amount: (cents / 100).toStringAsFixed(2),
                  ),
                ],
              ),
            ),
          );
        } else if (rail == PaymentRail.paypal) {
          await Stripe.instance.confirmPayment(
            paymentIntentClientSecret: clientSecret,
            data: const PaymentMethodParams.payPal(
              paymentMethodData: PaymentMethodData(),
            ),
          );
        } else {
          if (!mounted) return;
          final cardOutcome = await Navigator.of(context).push<_CardFlowOutcome>(
            MaterialPageRoute<_CardFlowOutcome>(
              builder: (_) => _NativeCardCheckoutScreen(
                clientSecret: clientSecret,
                grossCents: cents,
                netCents: fundingNet(cents),
                crypto: _isCrypto,
                cryptoAsset: cryptoAsset,
              ),
            ),
          );
          if (cardOutcome == null) return;
          if (!cardOutcome.succeeded) {
            await _confirmOnServer(
              token: session.accessToken,
              paymentIntentId: paymentIntentId,
              outcome: cardOutcome.cancelled ? 'cancelled' : 'failed',
              reason: cardOutcome.reason,
            );
            _refreshProviders();
            if (!mounted) return;
            await _openResultScreen(
              success: false,
              cancelled: cardOutcome.cancelled,
              rail: rail,
              reason: cardOutcome.reason,
              reference: paymentIntentId,
            );
            return;
          }
        }
      } on StripeException catch (e) {
        final msg = e.error.localizedMessage;
        final isCancelled = e.error.code == FailureCode.Canceled;
        final reason = (msg != null && msg.isNotEmpty)
            ? msg
            : (isCancelled
                ? 'Payment was cancelled.'
                : 'Payment was declined by your bank or wallet.');
        await _confirmOnServer(
          token: session.accessToken,
          paymentIntentId: paymentIntentId,
          outcome: isCancelled ? 'cancelled' : 'failed',
          reason: reason,
        );
        _refreshProviders();
        if (!mounted) return;
        await _openResultScreen(
          success: false,
          cancelled: isCancelled,
          rail: rail,
          reason: reason,
          reference: paymentIntentId,
        );
        return;
      }

      await _confirmOnServer(
        token: session.accessToken,
        paymentIntentId: paymentIntentId,
        outcome: 'succeeded',
      );
      _refreshProviders();
      if (!mounted) return;
      await _openResultScreen(
        success: true,
        cancelled: false,
        rail: rail,
        reference: paymentIntentId,
      );
    } catch (_) {
      if (mounted) {
        setState(() => error =
            'Unable to open payment. Check your connection and sign-in.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _confirmOnServer({
    required String token,
    required String paymentIntentId,
    required String outcome,
    String? reason,
  }) async {
    if (paymentIntentId.isEmpty) return;
    try {
      final confirmUrl = Uri.parse(AppConfig.backendApiBaseUrl)
          .resolve('/api/wallet/pay/confirm');
      await http
          .post(
            confirmUrl,
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'paymentIntentId': paymentIntentId,
              'outcome': outcome,
              if (reason != null && reason.isNotEmpty) 'reason': reason,
            }),
          )
          .timeout(const Duration(seconds: 20));
    } catch (_) {
      // Webhook acts as idempotent backup if network drops right after payment.
    }
  }

  void _refreshProviders() {
    ref.invalidate(walletSummaryProvider);
    ref.invalidate(stablecoinWalletProvider);
    ref.invalidate(virtualCardsProvider);
    ref.invalidate(transactionsProvider);
  }

  Future<void> _openResultScreen({
    required bool success,
    required bool cancelled,
    required PaymentRail rail,
    String? reason,
    required String reference,
  }) async {
    if (!mounted) return;
    final methodLabel = switch (rail) {
      PaymentRail.applePay => 'Apple Pay',
      PaymentRail.googlePay => 'Google Pay',
      PaymentRail.paypal => 'PayPal',
      PaymentRail.card => 'Bank Card',
    };
    final done = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => _PaymentResultScreen(
          success: success,
          cancelled: cancelled,
          crypto: _isCrypto,
          cryptoAsset: cryptoAsset,
          grossCents: cents,
          netCents: fundingNet(cents),
          methodLabel: methodLabel,
          reason: reason,
          reference: reference,
        ),
      ),
    );
    if (done == true && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cards = _isCrypto ? null : ref.watch(virtualCardsProvider);
    final active = cards?.valueOrNull
        ?.where((c) => c.isActive && c.ktapCardId.isNotEmpty)
        .toList();
    final card = active?.where((c) => c.id == selection).firstOrNull ??
        active?.firstOrNull;
    final valid = _isCrypto ? cents >= 1000 : (card != null && cents >= 1000);
    final bottomPad = MediaQuery.viewInsetsOf(context).bottom +
        MediaQuery.viewPaddingOf(context).bottom +
        24;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(18, 6, 18, bottomPad),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _isCrypto
                      ? context.tr('SafiPay Crypto Vault')
                      : context.tr('Instant Card Funding'),
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _isCrypto
                      ? context.tr(
                          'Purchase USDC or USDT with instant SafiPay Treasury credit.')
                      : context.tr(
                          'Top up your SafiPay Visa card securely in seconds.'),
                  style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: busy
                              ? null
                              : () => setState(() {
                                    _isCrypto = true;
                                    error = null;
                                    key = createTransferKey();
                                  }),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: _isCrypto
                                  ? AppColors.primary
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              context.tr('SafiPay Vault'),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: _isCrypto
                                    ? AppColors.onPrimary
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: GestureDetector(
                          onTap: busy
                              ? null
                              : () => setState(() {
                                    _isCrypto = false;
                                    error = null;
                                    key = createTransferKey();
                                  }),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: !_isCrypto
                                  ? AppColors.primary
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              context.tr('SafiPay Visa Card'),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: !_isCrypto
                                    ? AppColors.onPrimary
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        _isCrypto
                            ? context.tr('SELECT ASSET')
                            : context.tr('DESTINATION CARD'),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (_isCrypto)
                        Row(
                          children: [
                            Expanded(
                              child: _CryptoAssetChip(
                                title: 'USDC',
                                subtitle: 'Polygon PoS',
                                selected: cryptoAsset == 'USDC',
                                onTap: busy
                                    ? null
                                    : () => setState(() {
                                          cryptoAsset = 'USDC';
                                          key = createTransferKey();
                                        }),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _CryptoAssetChip(
                                title: 'USDT',
                                subtitle: 'TRON TRC-20',
                                selected: cryptoAsset == 'USDT',
                                onTap: busy
                                    ? null
                                    : () => setState(() {
                                          cryptoAsset = 'USDT';
                                          key = createTransferKey();
                                        }),
                              ),
                            ),
                          ],
                        )
                      else if (cards!.isLoading)
                        const LinearProgressIndicator()
                      else if (card == null)
                        Text(cards.hasError
                            ? context.tr('Unable to load cards.')
                            : context.tr('An active SafiPay card is required.'))
                      else
                        DropdownButtonFormField<String>(
                          isExpanded: true,
                          initialValue: card.id,
                          dropdownColor: AppColors.surface,
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: AppColors.background,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 12),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(color: AppColors.border),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(color: AppColors.border),
                            ),
                          ),
                          items: [
                            for (final c in active!)
                              DropdownMenuItem(
                                value: c.id,
                                child: Text(
                                  'SafiPay Visa  ••••  ${c.last4}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                          ],
                          onChanged: busy
                              ? null
                              : (v) => setState(() {
                                    selection = v;
                                    key = createTransferKey();
                                  }),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        context.tr('AMOUNT TO PAY'),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _amountController,
                        enabled: !busy,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: InputDecoration(
                          prefixText: r'$ ',
                          hintText: '0.00',
                          helperText: context.tr('Minimum USD 10.00'),
                          filled: true,
                          fillColor: AppColors.background,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(color: AppColors.border),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(color: AppColors.border),
                          ),
                        ),
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                        onChanged: (v) => setState(() {
                          final n = parsePaymentAmount(v);
                          cents = n != null && n <= 999999.99
                              ? (n * 100).round()
                              : 0;
                          key = createTransferKey();
                          error = null;
                        }),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final preset in const [25, 50, 100, 250, 500])
                            ChoiceChip(
                              label: Text('\$$preset'),
                              selected: cents == preset * 100,
                              onSelected:
                                  busy ? null : (_) => _setQuickAmount(preset),
                              selectedColor: AppColors.secondarySurface,
                              backgroundColor: AppColors.background,
                              labelStyle: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: cents == preset * 100
                                    ? AppColors.primaryDark
                                    : AppColors.textPrimary,
                              ),
                              side: BorderSide(
                                color: cents == preset * 100
                                    ? AppColors.primary
                                    : AppColors.border,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    gradient: AppColors.primaryGradient,
                    boxShadow: AppShadows.clayPrimaryButton,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isCrypto
                            ? '${context.tr('Credited to your vault')}: $cryptoAsset'
                            : context.tr('Added to your card'),
                        style: TextStyle(
                            color: AppColors.onPrimary.withValues(alpha: 0.78),
                            fontSize: 12.5),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _isCrypto
                            ? '${(fundingNet(cents) / 100).toStringAsFixed(2)} $cryptoAsset'
                            : money(fundingNet(cents)),
                        style: TextStyle(
                          color: AppColors.onPrimary,
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Divider(
                          color: AppColors.onPrimary.withValues(alpha: 0.22),
                          height: 20),
                      Text(
                        '${context.tr('Total fee · 6%')}    ${money(cents - fundingNet(cents))}',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.onPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        context.tr('3% processing allocation · 3% SafiPay'),
                        style: TextStyle(
                            color: AppColors.onPrimary.withValues(alpha: 0.78),
                            fontSize: 12),
                      ),
                    ],
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.errorSoft,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                          color: AppColors.error.withValues(alpha: 0.4)),
                    ),
                    child: Text(
                      AppLocalizations.localizeSystemMessage(error!),
                      style: TextStyle(
                        color: AppColors.error,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                if (widget.initialRail == null ||
                    widget.initialRail == PaymentRail.card) ...[
                  _SmartPayButton(
                    title: _isCrypto
                        ? '${context.tr('Pay with Card')} (${money(cents)})'
                        : context.tr('Pay with Card'),
                    subtitle: context.tr('Visa, Mastercard & saved cards'),
                    icon: Icons.credit_card_rounded,
                    background: AppColors.primaryGradient,
                    foreground: AppColors.onPrimary,
                    loading: busy,
                    enabled: !busy && valid,
                    onTap: () => start(card?.id, PaymentRail.card),
                  ),
                  if (widget.initialRail == null) const SizedBox(height: 10),
                ],
                if (widget.initialRail == null ||
                    widget.initialRail == PaymentRail.applePay ||
                    widget.initialRail == PaymentRail.googlePay) ...[
                  Builder(builder: (context) {
                    final isApple = widget.initialRail == PaymentRail.applePay ||
                        (widget.initialRail == null &&
                            (defaultTargetPlatform == TargetPlatform.iOS ||
                                defaultTargetPlatform == TargetPlatform.macOS));
                    return _OfficialWalletPayButton(
                      isApple: isApple,
                      loading: busy,
                      enabled: !busy && valid,
                      onTap: () => start(
                        card?.id,
                        isApple ? PaymentRail.applePay : PaymentRail.googlePay,
                      ),
                    );
                  }),
                  if (widget.initialRail == null) const SizedBox(height: 10),
                ],
                if (widget.initialRail == null ||
                    widget.initialRail == PaymentRail.paypal)
                  _PayPalWalletButton(
                    loading: busy,
                    enabled: !busy && valid,
                    onTap: () => start(card?.id, PaymentRail.paypal),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CryptoAssetChip extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback? onTap;

  const _CryptoAssetChip({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? AppColors.secondarySurface : AppColors.background,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w900,
                color: selected ? AppColors.primaryDark : AppColors.textPrimary,
              ),
            ),
            Text(
              subtitle,
              style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _OfficialWalletPayButton extends StatelessWidget {
  final bool isApple;
  final bool loading;
  final bool enabled;
  final VoidCallback onTap;

  const _OfficialWalletPayButton({
    required this.isApple,
    required this.loading,
    required this.enabled,
    required this.onTap,
  });

  static const String _googleGSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
  <path fill="#4285F4" d="M23.745 12.27c0-.7-.06-1.4-.19-2.07H12v4.51h6.6c-.29 1.52-1.14 2.82-2.4 3.68v3.05h3.88c2.27-2.09 3.665-5.17 3.665-9.17Z"/>
  <path fill="#34A853" d="M12 24c3.3 0 6.08-1.09 8.1-2.96l-3.88-3.05c-1.1.74-2.51 1.18-4.22 1.18-3.24 0-5.99-2.19-6.97-5.13H1.03v3.14C3.05 21.2 7.21 24 12 24Z"/>
  <path fill="#FBBC05" d="M5.03 14.04c-.25-.74-.39-1.54-.39-2.36 0-.82.14-1.62.39-2.36V6.18H1.03C.37 7.49 0 8.96 0 10.68s.37 3.19 1.03 4.5l4-1.14Z"/>
  <path fill="#EA4335" d="M12 4.75c1.8 0 3.41.62 4.68 1.84l3.51-3.51C18.07 1.19 15.3 0 12 0 7.21 0 3.05 2.8 1.03 6.18l4 3.14C6.01 6.94 8.76 4.75 12 4.75Z"/>
</svg>
''';

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1.0 : 0.48,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(18),
          child: Ink(
            height: 54,
            decoration: BoxDecoration(
              color: const Color(0xFF000000),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFF2C2C2E)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x22000000),
                  blurRadius: 12,
                  offset: Offset(0, 5),
                ),
              ],
            ),
            child: Center(
              child: loading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : isApple
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.apple, color: Colors.white, size: 22),
                            SizedBox(width: 4),
                            Text(
                              AppLocalizations.tr('Pay'),
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ],
                        )
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SvgPicture.string(
                              _googleGSvg,
                              width: 19,
                              height: 19,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              AppLocalizations.tr('Pay'),
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ],
                        ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PayPalWalletButton extends StatelessWidget {
  final bool loading;
  final bool enabled;
  final VoidCallback onTap;

  const _PayPalWalletButton({
    required this.loading,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1.0 : 0.48,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(18),
          child: Ink(
            height: 54,
            decoration: BoxDecoration(
              color: const Color(0xFFFFC439),
              borderRadius: BorderRadius.circular(18),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x22000000),
                  blurRadius: 12,
                  offset: Offset(0, 5),
                ),
              ],
            ),
            child: Center(
              child: loading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Color(0xFF003087),
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 22,
                          height: 22,
                          child: BrandLogos.paypalBadge(size: 22),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          AppLocalizations.tr('Pay with PayPal'),
                          style: const TextStyle(
                            color: Color(0xFF003087),
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SmartPayButton extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Gradient background;
  final Color foreground;
  final bool loading;
  final bool enabled;
  final VoidCallback onTap;

  const _SmartPayButton({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.background,
    required this.foreground,
    required this.loading,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1.0 : 0.48,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(18),
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              gradient: background,
              borderRadius: BorderRadius.circular(18),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x1F000000),
                  blurRadius: 12,
                  offset: Offset(0, 5),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Icon(icon, color: foreground, size: 21),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        loading
                            ? context.tr('Preparing secure checkout…')
                            : title,
                        style: TextStyle(
                          color: foreground,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: foreground.withValues(alpha: 0.78),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: foreground.withValues(alpha: 0.8),
                  size: 15,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CardFlowOutcome {
  final bool succeeded;
  final bool cancelled;
  final String? reason;

  const _CardFlowOutcome({
    required this.succeeded,
    this.cancelled = false,
    this.reason,
  });
}

class _NativeCardCheckoutScreen extends StatefulWidget {
  final String clientSecret;
  final int grossCents;
  final int netCents;
  final bool crypto;
  final String cryptoAsset;

  const _NativeCardCheckoutScreen({
    required this.clientSecret,
    required this.grossCents,
    required this.netCents,
    required this.crypto,
    required this.cryptoAsset,
  });

  @override
  State<_NativeCardCheckoutScreen> createState() =>
      _NativeCardCheckoutScreenState();
}

class _NativeCardCheckoutScreenState extends State<_NativeCardCheckoutScreen> {
  static const _nfcChannel = MethodChannel('net.safipay.app/nfc');
  final _formKey = GlobalKey<FormState>();
  final _holderController = TextEditingController();
  final _numberController = TextEditingController();
  final _expiryController = TextEditingController();
  final _cvcController = TextEditingController();
  bool _submitting = false;
  bool _obscureCvc = true;
  String? _error;
  String? _infoBanner;

  String get _rawDigits =>
      _numberController.text.replaceAll(RegExp(r'\D'), '');

  String get _detectedBrand {
    final d = _rawDigits;
    if (d.startsWith('4')) return 'VISA';
    if (RegExp(r'^(5[1-5]|2[2-7])').hasMatch(d)) return 'MASTERCARD';
    if (RegExp(r'^3[47]').hasMatch(d)) return 'AMEX';
    if (d.startsWith('6')) return 'DISCOVER';
    return 'CARD';
  }

  bool get _isFormReady {
    final digits = _rawDigits;
    final exp = _parseExpiry(_expiryController.text);
    final cvc = _cvcController.text.trim();
    return digits.length >= 13 &&
        _passesLuhn(digits) &&
        exp != null &&
        cvc.length >= 3;
  }

  static bool _passesLuhn(String digits) {
    if (digits.length < 13) return false;
    var sum = 0;
    var alt = false;
    for (var i = digits.length - 1; i >= 0; i--) {
      var n = int.tryParse(digits[i]) ?? 0;
      if (alt) {
        n *= 2;
        if (n > 9) n -= 9;
      }
      sum += n;
      alt = !alt;
    }
    return sum % 10 == 0;
  }

  static ({int month, int year})? _parseExpiry(String raw) {
    final clean = raw.replaceAll(RegExp(r'\D'), '');
    if (clean.length != 4) return null;
    final m = int.tryParse(clean.substring(0, 2));
    final yy = int.tryParse(clean.substring(2, 4));
    if (m == null || yy == null || m < 1 || m > 12) return null;
    final fullYear = 2000 + yy;
    final now = DateTime.now();
    if (fullYear < now.year || (fullYear == now.year && m < now.month)) {
      return null;
    }
    return (month: m, year: fullYear);
  }

  @override
  void dispose() {
    _holderController.dispose();
    _numberController.dispose();
    _expiryController.dispose();
    _cvcController.dispose();
    super.dispose();
  }

  Future<void> _openNfcTapSheet() async {
    final result = await showModalBottomSheet<Map<String, String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _NfcTapCardSheet(channel: _nfcChannel),
    );
    if (result == null || !mounted) return;
    final pan = result['number'] ?? '';
    final exp = result['expiry'] ?? '';
    final holder = result['holder'] ?? '';
    if (pan.isNotEmpty) {
      _numberController.text = _formatPanDigits(pan);
    }
    if (exp.isNotEmpty) {
      _expiryController.text = exp;
    }
    if (holder.isNotEmpty && _holderController.text.trim().isEmpty) {
      _holderController.text = holder;
    }
    setState(() {
      _error = null;
      _infoBanner = context.tr('Card read via NFC');
    });
  }

  Future<void> _openCameraScanSheet() async {
    final result = await showModalBottomSheet<Map<String, String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _CardCameraScannerSheet(),
    );
    if (result == null || !mounted) return;
    final pan = result['number'] ?? '';
    final exp = result['expiry'] ?? '';
    final holder = result['holder'] ?? '';
    if (pan.isNotEmpty) {
      _numberController.text = _formatPanDigits(pan);
    }
    if (exp.isNotEmpty) {
      _expiryController.text = exp;
    }
    if (holder.isNotEmpty && _holderController.text.trim().isEmpty) {
      _holderController.text = holder;
    }
    setState(() {
      _error = null;
      if (pan.isNotEmpty) {
        _infoBanner = context.tr('Card scanned successfully');
      }
    });
  }

  static String _formatPanDigits(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && i % 4 == 0) buf.write(' ');
      buf.write(digits[i]);
    }
    return buf.toString();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final exp = _parseExpiry(_expiryController.text);
    if (exp == null) return;

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await Stripe.instance.dangerouslyUpdateCardDetails(
        CardDetails(
          number: _rawDigits,
          expirationMonth: exp.month,
          expirationYear: exp.year,
          cvc: _cvcController.text.trim(),
        ),
      );
      final holderName = _holderController.text.trim();
      await Stripe.instance.confirmPayment(
        paymentIntentClientSecret: widget.clientSecret,
        data: PaymentMethodParams.card(
          paymentMethodData: PaymentMethodData(
            billingDetails: BillingDetails(
              name: holderName.isNotEmpty ? holderName : null,
            ),
          ),
        ),
      );
      if (mounted) {
        Navigator.pop(context, const _CardFlowOutcome(succeeded: true));
      }
    } on StripeException catch (e) {
      final isCancelled = e.error.code == FailureCode.Canceled;
      final msg = e.error.localizedMessage;
      final reason = (msg != null && msg.isNotEmpty)
          ? msg
          : (isCancelled
              ? 'Card payment was cancelled.'
              : 'Card payment was declined.');
      if (mounted) {
        Navigator.pop(
          context,
          _CardFlowOutcome(
            succeeded: false,
            cancelled: isCancelled,
            reason: reason,
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Unable to complete card payment.');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final creditedText = widget.crypto
        ? '${(widget.netCents / 100).toStringAsFixed(2)} ${widget.cryptoAsset}'
        : money(widget.netCents);
    final digits = _rawDigits;
    final previewPan = digits.isEmpty
        ? '••••  ••••  ••••  ••••'
        : _formatPanDigits(digits.padRight(16, '•').substring(0, digits.length > 16 ? digits.length : 16));
    final previewExp = _expiryController.text.trim().isEmpty
        ? 'MM/YY'
        : _expiryController.text.trim();
    final previewHolder = _holderController.text.trim().isEmpty
        ? context.tr('Cardholder Name').toUpperCase()
        : _holderController.text.trim().toUpperCase();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: _submitting
              ? null
              : () => Navigator.of(context).pop(null),
        ),
        title: Text(
          context.tr('Card Checkout'),
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        centerTitle: true,
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 16),
            child: Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.secondarySurface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                      color: AppColors.border.withValues(alpha: 0.6)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.lock_rounded,
                        size: 12, color: AppColors.primaryDark),
                    const SizedBox(width: 4),
                    Text(
                      '3DS',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Order Summary Pill
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                            color: AppColors.border.withValues(alpha: 0.7)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: AppColors.secondarySurface,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              widget.crypto
                                  ? Icons.account_balance_wallet_rounded
                                  : Icons.credit_card_rounded,
                              size: 20,
                              color: AppColors.primaryDark,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.crypto
                                      ? 'SafiPay ${widget.cryptoAsset} Vault'
                                      : context.tr('SafiPay Visa Card'),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                Text(
                                  '+ $creditedText',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w900,
                                    color: AppColors.primaryDark,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                context.tr('AMOUNT TO PAY'),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textMuted,
                                ),
                              ),
                              Text(
                                money(widget.grossCents),
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Live Interactive Payment Card Preview
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xFF0A2420),
                            Color(0xFF0F3D34),
                            Color(0xFF134E4A),
                          ],
                        ),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.14),
                        ),
                        boxShadow: AppShadows.elevatedCard,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  // EMV Metallic Chip
                                  Container(
                                    width: 38,
                                    height: 28,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(6),
                                      gradient: const LinearGradient(
                                        colors: [
                                          Color(0xFFFDE68A),
                                          Color(0xFFD97706),
                                        ],
                                      ),
                                      border: Border.all(
                                        color: Colors.white.withValues(alpha: 0.35),
                                      ),
                                    ),
                                    child: Center(
                                      child: Container(
                                        width: 22,
                                        height: 14,
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(3),
                                          border: Border.all(
                                            color: const Color(0xFF78350F)
                                                .withValues(alpha: 0.45),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Icon(
                                    Icons.contactless_rounded,
                                    color: Colors.white.withValues(alpha: 0.72),
                                    size: 22,
                                  ),
                                ],
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 11, vertical: 5),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.18),
                                  ),
                                ),
                                child: Text(
                                  _detectedBrand,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.9,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 22),
                          Text(
                            previewPan,
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.6,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          const SizedBox(height: 18),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      context.tr('Cardholder Name').toUpperCase(),
                                      style: TextStyle(
                                        color:
                                            Colors.white.withValues(alpha: 0.55),
                                        fontSize: 9,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.8,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      previewHolder,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color:
                                            Colors.white.withValues(alpha: 0.9),
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.6,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    'EXPIRES',
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.55),
                                      fontSize: 9,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    previewExp,
                                    textDirection: TextDirection.ltr,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      fontFeatures: [
                                        FontFeature.tabularFigures()
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Quick Scan & NFC Contactless Tap Row
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed:
                                _submitting ? null : _openCameraScanSheet,
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 48),
                              backgroundColor: AppColors.surface,
                              foregroundColor: AppColors.primaryDark,
                              side: BorderSide(
                                color: AppColors.primary.withValues(alpha: 0.35),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: const Icon(Icons.document_scanner_outlined,
                                size: 18),
                            label: Text(
                              context.tr('Scan Card'),
                              style: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _submitting ? null : _openNfcTapSheet,
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 48),
                              backgroundColor: AppColors.surface,
                              foregroundColor: AppColors.primaryDark,
                              side: BorderSide(
                                color: AppColors.primary.withValues(alpha: 0.35),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: const Icon(Icons.contactless_rounded,
                                size: 19),
                            label: Text(
                              context.tr('Tap Card (NFC)'),
                              style: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_infoBanner != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppColors.successSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.check_circle_rounded,
                                color: AppColors.success, size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _infoBanner!,
                                style: TextStyle(
                                  color: AppColors.success,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),

                    Text(
                      context.tr('Cardholder Details'),
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _holderController,
                      enabled: !_submitting,
                      onChanged: (_) => setState(() {}),
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        labelText: context.tr('Cardholder Name'),
                        hintText: context.tr('Full name on card'),
                        prefixIcon: const Icon(Icons.person_outline_rounded),
                      ),
                    ),
                    const SizedBox(height: 16),

                    Text(
                      context.tr('Card Information'),
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _numberController,
                      enabled: !_submitting,
                      keyboardType: TextInputType.number,
                      textDirection: TextDirection.ltr,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(19),
                        _CardNumberFormatter(),
                      ],
                      onChanged: (_) => setState(() {}),
                      validator: (v) {
                        final d = (v ?? '').replaceAll(RegExp(r'\D'), '');
                        if (d.length < 13 || !_passesLuhn(d)) {
                          return context.tr('Enter a valid card number');
                        }
                        return null;
                      },
                      decoration: InputDecoration(
                        labelText: context.tr('Card Number'),
                        hintText: '4532 1234 5678 9010',
                        prefixIcon: const Icon(Icons.credit_card_rounded),
                        suffixIcon: Padding(
                          padding: const EdgeInsetsDirectional.only(end: 12),
                          child: Center(
                            widthFactor: 1,
                            child: Text(
                              _detectedBrand,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                color: AppColors.primaryDark,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _expiryController,
                            enabled: !_submitting,
                            keyboardType: TextInputType.number,
                            textDirection: TextDirection.ltr,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(4),
                              _CardExpiryFormatter(),
                            ],
                            onChanged: (_) => setState(() {}),
                            validator: (v) {
                              if (_parseExpiry(v ?? '') == null) {
                                return context.tr('Enter a valid expiry (MM/YY)');
                              }
                              return null;
                            },
                            decoration: InputDecoration(
                              labelText: context.tr('MM/YY'),
                              hintText: '12/28',
                              prefixIcon: const Icon(Icons.date_range_rounded),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _cvcController,
                            enabled: !_submitting,
                            obscureText: _obscureCvc,
                            keyboardType: TextInputType.number,
                            textDirection: TextDirection.ltr,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(4),
                            ],
                            onChanged: (_) => setState(() {}),
                            validator: (v) {
                              if ((v ?? '').trim().length < 3) {
                                return context.tr('Enter a valid 3 or 4 digit CVC');
                              }
                              return null;
                            },
                            decoration: InputDecoration(
                              labelText: context.tr('CVC'),
                              hintText: '123',
                              prefixIcon: const Icon(Icons.lock_outline_rounded),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscureCvc
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  size: 18,
                                ),
                                onPressed: () =>
                                    setState(() => _obscureCvc = !_obscureCvc),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        AppLocalizations.localizeSystemMessage(_error!),
                        style: TextStyle(
                          color: AppColors.error,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Text(
                      context.tr(
                          'Protected by 256-bit TLS encryption and 3D Secure verification.'),
                      textAlign: TextAlign.center,
                      style:
                          TextStyle(fontSize: 12, color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border(
              top: BorderSide(color: AppColors.border.withValues(alpha: 0.6))),
        ),
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(18, 12, 18, 14),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.onPrimary,
                    disabledBackgroundColor:
                        AppColors.primary.withValues(alpha: 0.35),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  onPressed: (_submitting || !_isFormReady) ? null : _submit,
                  child: _submitting
                      ? SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: AppColors.onPrimary,
                          ),
                        )
                      : Text(
                          '${context.tr('Pay')} ${money(widget.grossCents)}',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.onPrimary,
                          ),
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CardNumberFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && i % 4 == 0) buf.write(' ');
      buf.write(digits[i]);
    }
    final formatted = buf.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

class _CardExpiryFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    var formatted = digits;
    if (digits.length > 2) {
      formatted = '${digits.substring(0, 2)}/${digits.substring(2)}';
    }
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

class _NfcTapCardSheet extends StatefulWidget {
  final MethodChannel channel;

  const _NfcTapCardSheet({required this.channel});

  @override
  State<_NfcTapCardSheet> createState() => _NfcTapCardSheetState();
}

class _NfcTapCardSheetState extends State<_NfcTapCardSheet>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseCtrl;
  String? _statusError;
  bool _scanning = true;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
    _startNfc();
  }

  Future<void> _startNfc() async {
    try {
      final res = await widget.channel
          .invokeMapMethod<String, dynamic>('startCardScan');
      if (!mounted) return;
      if (res != null && (res['number']?.toString().isNotEmpty ?? false)) {
        Navigator.of(context).pop(<String, String>{
          'number': res['number']?.toString() ?? '',
          'expiry': res['expiry']?.toString() ?? '',
        });
      }
    } on MissingPluginException {
      if (mounted) {
        setState(() {
          _scanning = false;
          _statusError = 'NFC is only supported on mobile NFC hardware.';
        });
      }
    } on PlatformException catch (e) {
      if (mounted) {
        setState(() {
          _scanning = false;
          _statusError = e.message ?? 'NFC unavailable on this device.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _scanning = false;
          _statusError = 'Unable to start NFC reader.';
        });
      }
    }
  }

  @override
  void dispose() {
    widget.channel.invokeMethod<void>('stopCardScan').catchError((_) {});
    _pulseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 32),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.border,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          const SizedBox(height: 22),
          AnimatedBuilder(
            animation: _pulseCtrl,
            builder: (_, __) => Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primary
                    .withValues(alpha: 0.12 + 0.12 * _pulseCtrl.value),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.45),
                  width: 2,
                ),
              ),
              child: Icon(
                Icons.contactless_rounded,
                size: 48,
                color: AppColors.primaryDark,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            context.tr('Tap Card (NFC)'),
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _statusError != null
                ? AppLocalizations.localizeSystemMessage(_statusError!)
                : (_scanning
                    ? context.tr(
                        'Hold your contactless card flat against the back of your phone.')
                    : context.tr('Reading card...')),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              color: _statusError != null
                  ? AppColors.error
                  : AppColors.textSecondary,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(AppLocalizations.tr('Cancel')),
            ),
          ),
        ],
      ),
    );
  }
}

class _CardCameraScannerSheet extends StatefulWidget {
  const _CardCameraScannerSheet();

  @override
  State<_CardCameraScannerSheet> createState() =>
      _CardCameraScannerSheetState();
}

class _CardCameraScannerSheetState extends State<_CardCameraScannerSheet> {
  static const MethodChannel _ocrChannel = MethodChannel('net.safipay.app/card_ocr');
  CameraController? _camera;
  Timer? _ocrTimer;
  bool _initializing = true;
  bool _scanningFrame = false;
  bool _torchOn = false;
  String? _scanHint;
  final _numCtrl = TextEditingController();
  final _expCtrl = TextEditingController();
  String _detectedHolder = '';

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  Future<void> _initCamera() async {
    try {
      final cams = await availableCameras();
      if (cams.isEmpty) {
        if (mounted) setState(() => _initializing = false);
        return;
      }
      final back = cams.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cams.first,
      );
      final ctrl = CameraController(back, ResolutionPreset.high,
          enableAudio: false);
      await ctrl.initialize();
      if (!mounted) {
        ctrl.dispose();
        return;
      }
      setState(() {
        _camera = ctrl;
        _initializing = false;
      });
      _ocrTimer = Timer.periodic(const Duration(milliseconds: 1400), (_) {
        _captureAndRecognize(autoClose: true);
      });
    } catch (_) {
      if (mounted) setState(() => _initializing = false);
    }
  }

  Future<void> _captureAndRecognize({bool autoClose = false}) async {
    final cam = _camera;
    if (!mounted || cam == null || !cam.value.isInitialized || _scanningFrame) {
      return;
    }
    _scanningFrame = true;
    String? tempPath;
    try {
      final pic = await cam.takePicture();
      tempPath = pic.path;
      final res = await _ocrChannel.invokeMapMethod<String, dynamic>(
        'scanCardImage',
        <String, dynamic>{'path': pic.path},
      );
      if (!mounted || res == null) return;
      final num = (res['number']?.toString() ?? '').replaceAll(RegExp(r'\D'), '');
      final exp = res['expiry']?.toString() ?? '';
      final holder = res['holder']?.toString() ?? '';
      if (num.isNotEmpty) {
        _numCtrl.text = _NativeCardCheckoutScreenState._formatPanDigits(num);
      }
      if (exp.isNotEmpty) {
        _expCtrl.text = exp;
      }
      if (holder.isNotEmpty) {
        _detectedHolder = holder;
      }
      if (num.length >= 13 && autoClose) {
        _ocrTimer?.cancel();
        HapticFeedback.mediumImpact();
        Navigator.of(context).pop(<String, String>{
          'number': num,
          'expiry': _expCtrl.text.trim(),
          'holder': _detectedHolder,
        });
        return;
      }
      if (mounted && (num.isNotEmpty || exp.isNotEmpty)) {
        setState(() => _scanHint = null);
      }
    } on MissingPluginException {
      _ocrTimer?.cancel();
      if (mounted) {
        setState(() => _scanHint = 'Camera OCR is active on Android devices.');
      }
    } catch (_) {
      // Keep scanning silently on transient frames
    } finally {
      _scanningFrame = false;
      if (tempPath != null) {
        try {
          await File(tempPath).delete();
        } catch (_) {}
      }
    }
  }

  @override
  void dispose() {
    _ocrTimer?.cancel();
    _camera?.dispose();
    _numCtrl.dispose();
    _expCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(20, 14, 20, 24 + bottom),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr('Scan Card'),
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                ),
                if (_camera != null)
                  IconButton(
                    icon: Icon(
                      _torchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                      color: AppColors.primary,
                    ),
                    onPressed: () async {
                      final next = !_torchOn;
                      await _camera!
                          .setFlashMode(next ? FlashMode.torch : FlashMode.off);
                      if (mounted) setState(() => _torchOn = next);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: SizedBox(
                height: 200,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (_camera != null && _camera!.value.isInitialized)
                      CameraPreview(_camera!)
                    else
                      Container(
                        color: const Color(0xFF0A1118),
                        child: Center(
                          child: _initializing
                              ? const CircularProgressIndicator()
                              : Icon(Icons.credit_card_rounded,
                                  size: 54,
                                  color: Colors.white.withValues(alpha: 0.45)),
                        ),
                      ),
                    Center(
                      child: Container(
                        width: 260,
                        height: 150,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.9),
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 10,
                      left: 12,
                      right: 12,
                      child: Text(
                        context.tr('Align your card front inside the frame'),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.9),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_scanHint != null) ...[
              const SizedBox(height: 8),
              Text(
                _scanHint!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            ],
            const SizedBox(height: 14),
            TextField(
              controller: _numCtrl,
              keyboardType: TextInputType.number,
              textDirection: TextDirection.ltr,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(19),
                _CardNumberFormatter(),
              ],
              decoration: InputDecoration(
                labelText: context.tr('Card Number'),
                hintText: '4532 1234 5678 9010',
                prefixIcon: const Icon(Icons.credit_card_rounded),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _expCtrl,
              keyboardType: TextInputType.number,
              textDirection: TextDirection.ltr,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(4),
                _CardExpiryFormatter(),
              ],
              decoration: InputDecoration(
                labelText: context.tr('MM/YY'),
                hintText: '12/28',
                prefixIcon: const Icon(Icons.date_range_rounded),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                if (_camera != null && _camera!.value.isInitialized) ...[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _captureAndRecognize(autoClose: false),
                      icon: const Icon(Icons.document_scanner_outlined, size: 18),
                      label: Text(context.tr('Scan Card')),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: FilledButton(
                    onPressed: () {
                      Navigator.of(context).pop(<String, String>{
                        'number': _numCtrl.text.trim(),
                        'expiry': _expCtrl.text.trim(),
                        'holder': _detectedHolder,
                      });
                    },
                    child: Text(AppLocalizations.tr('Continue')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PaymentResultScreen extends StatelessWidget {
  final bool success;
  final bool cancelled;
  final bool crypto;
  final String cryptoAsset;
  final int grossCents;
  final int netCents;
  final String methodLabel;
  final String? reason;
  final String reference;

  const _PaymentResultScreen({
    required this.success,
    required this.cancelled,
    required this.crypto,
    required this.cryptoAsset,
    required this.grossCents,
    required this.netCents,
    required this.methodLabel,
    this.reason,
    required this.reference,
  });

  @override
  Widget build(BuildContext context) {
    final accent = success
        ? AppColors.primary
        : (cancelled ? AppColors.warning : AppColors.error);
    final heroGradient = success
        ? AppColors.primaryGradient
        : cancelled
            ? const LinearGradient(
                colors: [Color(0xFF78350F), Color(0xFFB45309)],
              )
            : const LinearGradient(
                colors: [Color(0xFF7F1D1D), Color(0xFFC62828)],
              );
    final heroFg = success ? AppColors.onPrimary : Colors.white;
    final creditedText = crypto
        ? '${(netCents / 100).toStringAsFixed(2)} $cryptoAsset'
        : money(netCents);
    final feeText = money(grossCents - netCents);
    final statusLabel = AppLocalizations.localizeStatus(
      success ? 'COMPLETED' : (cancelled ? 'CANCELLED' : 'DECLINED'),
    );
    final headline = success
        ? context.tr('Payment Successful')
        : (cancelled
            ? context.tr('Payment Cancelled')
            : context.tr('Payment Declined'));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(leading: const SafiBackButton(), 
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Text(
          context.tr('Payment Receipt'),
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(26),
                      gradient: heroGradient,
                      boxShadow: AppShadows.elevatedCard,
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            color: heroFg.withValues(alpha: 0.16),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            success
                                ? Icons.check_rounded
                                : (cancelled
                                    ? Icons.close_rounded
                                    : Icons.error_outline_rounded),
                            color: heroFg,
                            size: 38,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          headline,
                          style: TextStyle(
                            color: heroFg,
                            fontSize: 23,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          success
                              ? (crypto
                                  ? '$creditedText — ${context.tr('Crypto Vault')} ($cryptoAsset)'
                                  : '$creditedText — ${context.tr('SafiPay Visa Card')}')
                              : (reason != null
                                  ? AppLocalizations.localizeSystemMessage(
                                      reason!)
                                  : context.tr(
                                      'Your payment was not completed. No funds were added.')),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: heroFg.withValues(alpha: 0.80),
                            fontSize: 13.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      children: [
                        _ReceiptRow(
                          label: context.tr('Status'),
                          value: statusLabel,
                          valueColor: accent,
                        ),
                        const Divider(height: 20),
                        _ReceiptRow(
                          label: context.tr('Payment Method'),
                          value: context.tr(methodLabel),
                        ),
                        const Divider(height: 20),
                        _ReceiptRow(
                          label: context.tr('Charged Amount'),
                          value: money(grossCents),
                        ),
                        const Divider(height: 20),
                        _ReceiptRow(
                          label: context.tr('Total Fee (6%)'),
                          value: feeText,
                        ),
                        const Divider(height: 20),
                        _ReceiptRow(
                          label: success
                              ? context.tr('Credited')
                              : context.tr('Target Credit'),
                          value: creditedText,
                          valueColor: AppColors.primaryDark,
                        ),
                        if (reference.isNotEmpty) ...[
                          const Divider(height: 20),
                          _ReceiptRow(
                            label: context.tr('Reference'),
                            value: reference.length > 18
                                ? '${reference.substring(0, 18)}…'
                                : reference,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(18, 12, 18, 14),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!success) ...[
                    SizedBox(
                      height: 54,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: AppColors.onPrimary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        onPressed: () => Navigator.of(context).pop(false),
                        child: Text(
                          context.tr('Try Another Method'),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.onPrimary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  SizedBox(
                    height: 54,
                    child: success
                        ? FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: AppColors.onPrimary,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                            ),
                            onPressed: () => Navigator.of(context).pop(true),
                            child: Text(
                              context.tr('Done'),
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: AppColors.onPrimary,
                              ),
                            ),
                          )
                        : OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: AppColors.border),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                            ),
                            onPressed: () => Navigator.of(context).pop(true),
                            child: Text(
                              context.tr('Close'),
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReceiptRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _ReceiptRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: valueColor ?? AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}
