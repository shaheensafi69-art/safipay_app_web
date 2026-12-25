import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../app/theme/app_theme.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../data/digital_catalog_service.dart';

import '../../../shared/widgets/app_back_navigation_scope.dart';

class DigitalCheckoutScreen extends ConsumerStatefulWidget {
  final DigitalProductItem product;
  final bool salesEnabled;
  final DigitalPackageOption? selectedPackage;
  final int quantity;
  final String phoneNumber;

  const DigitalCheckoutScreen({
    super.key,
    required this.product,
    required this.salesEnabled,
    this.selectedPackage,
    this.quantity = 1,
    this.phoneNumber = '',
  });

  @override
  ConsumerState<DigitalCheckoutScreen> createState() =>
      _DigitalCheckoutScreenState();
}

class _DigitalCheckoutScreenState extends ConsumerState<DigitalCheckoutScreen> {
  String _walletType = 'TATUM_AUTO';
  bool _submitting = false;
  bool _detailsExpanded = false;
  String? _error;

  double get _unitUsd =>
      widget.selectedPackage?.priceUsd ?? widget.product.priceUsd;
  double get _unitOrigUsd =>
      widget.selectedPackage?.originalPriceUsd ??
      widget.product.originalPriceUsd;
  double get _discountPct =>
      widget.selectedPackage?.discountPercent ?? widget.product.discountPercent;
  double get _totalUsd => _unitUsd * widget.quantity;
  double get _origUsd => _unitOrigUsd * widget.quantity;

  Future<void> _confirmAndPay(double selectedWalletBalance) async {
    if (!widget.salesEnabled || _submitting) return;
    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final quote = await DigitalCatalogService.createQuote(
        offerId: widget.product.offerId,
        quantity: widget.quantity,
        walletId: _walletType,
        packageId: widget.selectedPackage?.externalPackageId,
      );
      final order = await DigitalCatalogService.placeOrder(
        quoteId: quote['quoteId'].toString(),
        packageId: widget.selectedPackage?.externalPackageId,
        phoneNumber: widget.phoneNumber,
      );

      // Refresh wallet balances, cards, and transaction history immediately
      ref.invalidate(walletSummaryProvider);
      ref.invalidate(stablecoinWalletProvider);
      ref.invalidate(virtualCardsProvider);
      ref.invalidate(transactionsProvider);

      if (!mounted) return;
      final tracking = (order['trackingNumber'] ?? order['orderId'] ?? '').toString();
      final state = (order['state'] ?? 'PROCESSING').toString();
      await _showReceiptDialog(
        success: state != 'FAILED',
        trackingNumber: tracking,
        orderId: (order['orderId'] ?? '').toString(),
        status: state,
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      ref.invalidate(walletSummaryProvider);
      ref.invalidate(transactionsProvider);
      if (!mounted) return;
      setState(() => _error = e.toString().replaceFirst('Bad state: ', ''));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _showReceiptDialog({
    required bool success,
    required String trackingNumber,
    required String orderId,
    required String status,
  }) async {
    final c = context.safiColors;
    final accent = c.primary;
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Receipt',
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (ctx, anim, _) => const SizedBox.shrink(),
      transitionBuilder: (ctx, anim, _, __) {
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutBack);
        return ScaleTransition(
          scale: curved,
          child: FadeTransition(
            opacity: anim,
            child: AlertDialog(
              backgroundColor: c.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
              ),
              contentPadding: const EdgeInsets.all(22),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: (success ? c.success : c.error)
                          .withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      success
                          ? Icons.check_circle_rounded
                          : Icons.error_outline_rounded,
                      color: success ? c.success : c.error,
                      size: 36,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    success
                        ? context.tr('Payment Successful')
                        : context.tr('Order Failed'),
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    widget.product.cleanTitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: c.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: c.secondarySurface,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              context.tr('Tracking ID'),
                              style: TextStyle(
                                  fontSize: 12, color: c.textSecondary),
                            ),
                            InkWell(
                              onTap: () {
                                Clipboard.setData(
                                    ClipboardData(text: trackingNumber));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                      content: Text(
                                          context.tr('Tracking ID copied'))),
                                );
                              },
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    trackingNumber,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w900,
                                      color: accent,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(Icons.copy_rounded,
                                      size: 14, color: accent),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              context.tr('Status'),
                              style: TextStyle(
                                  fontSize: 12, color: c.textSecondary),
                            ),
                            Text(
                              status,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: success ? c.success : c.error,
                              ),
                            ),
                          ],
                        ),
                        if (widget.phoneNumber.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                context.tr('Recipient'),
                                style: TextStyle(
                                    fontSize: 12, color: c.textSecondary),
                              ),
                              Text(
                                widget.phoneNumber,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: c.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  SafiClayButton(
                    label: context.tr('Done'),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    final isDark = c.isDark;
    final accent = c.primary;
    final p = widget.product;

    final wallet = ref.watch(walletSummaryProvider).valueOrNull;
    final stablecoin = ref.watch(stablecoinWalletProvider).valueOrNull;
    final cards = ref.watch(virtualCardsProvider).valueOrNull ?? const [];

    final ktapBalanceUsd = cards
        .where((card) => !card.isClosed)
        .fold<double>(0.0, (sum, card) => sum + card.cardBalanceUsd);
    final stableUsdt = double.tryParse(stablecoin?.usdt.availableBalance ?? '');
    final stableUsdc = double.tryParse(stablecoin?.usdc.availableBalance ?? '');
    final usdtBalance = (stableUsdt != null && stableUsdt > 0)
        ? stableUsdt
        : (wallet?.usdtAvailable ?? 0.0);
    final usdcBalance = (stableUsdc != null && stableUsdc > 0)
        ? stableUsdc
        : (wallet?.usdcAvailable ?? 0.0);
    final tatumBalance = usdtBalance + usdcBalance;
    final usdWalletBalance =
        cards.isNotEmpty ? ktapBalanceUsd : (wallet?.usdAvailable ?? 0.0);
    final selectedBalance =
        _walletType == 'TATUM_AUTO' ? tatumBalance : usdWalletBalance;
    final hasEnoughFunds = selectedBalance >= _totalUsd;

    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(leading: const SafiBackButton(), 
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(context.tr('Checkout')),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            // 1. Animated Order Summary Claymorphic Card
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: 1.0),
              duration: const Duration(milliseconds: 360),
              curve: Curves.easeOutCubic,
              builder: (_, v, child) => Opacity(
                opacity: v,
                child: Transform.translate(
                  offset: Offset(0, 14 * (1 - v)),
                  child: child,
                ),
              ),
              child: SafiClayContainer(
                radius: 26,
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.receipt_long_rounded,
                            size: 18, color: accent),
                        const SizedBox(width: 8),
                        Text(
                          context.tr('Order Summary'),
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w900,
                            color: accent,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        if (p.imageRef != null && p.imageRef!.isNotEmpty) ...[
                          Container(
                            width: 64,
                            height: 46,
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.06),
                                  blurRadius: 8,
                                ),
                              ],
                            ),
                            child: Image.network(p.imageRef!, fit: BoxFit.contain),
                          ),
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.cleanTitle,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  color: c.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${widget.quantity}x • ${widget.selectedPackage?.displayLabel ?? p.region}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: c.textSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (widget.phoneNumber.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  widget.phoneNumber,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: accent,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    _PriceRow(
                      label: context.tr('Subtotal'),
                      value: '\$${_origUsd.toStringAsFixed(2)} USD',
                      c: c,
                    ),
                    if (_discountPct > 0 && _origUsd > _totalUsd) ...[
                      const SizedBox(height: 6),
                      _PriceRow(
                        label:
                            '${context.tr('Discount')} (${_discountPct.toStringAsFixed(1)}%)',
                        value:
                            '-\$${(_origUsd - _totalUsd).toStringAsFixed(2)} USD',
                        c: c,
                        highlight: c.success,
                      ),
                    ],
                    const SizedBox(height: 8),
                    _PriceRow(
                      label: context.tr('Total Due'),
                      value: '\$${_totalUsd.toStringAsFixed(2)} USD',
                      c: c,
                      bold: true,
                      highlight: accent,
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // 1B. Structured Claymorphic Plan & Product Details Card
            SafiClayContainer(
              radius: 26,
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(
                          p.isEsim
                              ? Icons.sim_card_rounded
                              : (p.isRefill
                                  ? Icons.phone_android_rounded
                                  : Icons.card_giftcard_rounded),
                          size: 18,
                          color: accent,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          context.tr('Plan & Product Details'),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: c.textPrimary,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: c.success.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          context.tr('Instant'),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: c.success,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Clean 2-column Claymorphic Spec Tiles
                  Row(
                    children: [
                      Expanded(
                        child: _CheckoutSpecTile(
                          icon: Icons.public_rounded,
                          accent: accent,
                          label: context.tr('Destination'),
                          value: p.countryName.isNotEmpty
                              ? p.countryName
                              : p.region,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _CheckoutSpecTile(
                          icon: p.isEsim
                              ? Icons.data_usage_rounded
                              : Icons.confirmation_number_rounded,
                          accent: accent,
                          label: p.isEsim
                              ? context.tr('Data Plan')
                              : context.tr('Package'),
                          value: widget.selectedPackage?.displayLabel ??
                              p.region,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _CheckoutSpecTile(
                          icon: p.isEsim
                              ? Icons.qr_code_2_rounded
                              : Icons.bolt_rounded,
                          accent: c.success,
                          label: context.tr('Delivery'),
                          value: p.isEsim
                              ? context.tr('Instant QR Code')
                              : context.tr('Direct & Instant'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _CheckoutSpecTile(
                          icon: Icons.devices_rounded,
                          accent: accent,
                          label: p.isEsim
                              ? context.tr('Network')
                              : context.tr('Protection'),
                          value: p.isEsim
                              ? context.tr('4G / 5G Unlocked')
                              : context.tr('SafiPay Verified'),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),
                  // Clean Scannable Key Highlights
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.04)
                          : c.secondarySurface,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _HighlightLine(
                          icon: Icons.check_circle_rounded,
                          color: c.success,
                          text: p.isEsim
                              ? context.tr(
                                  'QR code & manual activation delivered inside SafiPay right after payment.')
                              : context.tr(
                                  'Processed automatically with a unique SafiPay tracking number.'),
                        ),
                        const SizedBox(height: 8),
                        _HighlightLine(
                          icon: Icons.verified_user_rounded,
                          color: accent,
                          text: p.isEsim
                              ? context.tr(
                                  'Works on eSIM-compatible unlocked iPhone & Android devices.')
                              : context.tr(
                                  'Zero hidden fees — wallet balance is verified before fulfillment.'),
                        ),
                      ],
                    ),
                  ),

                  if (p.formattedDescriptionBlocks.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    GestureDetector(
                      onTap: () =>
                          setState(() => _detailsExpanded = !_detailsExpanded),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 9),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: accent.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _detailsExpanded
                                  ? context.tr('Hide Terms & Legal Details')
                                  : context.tr('See More (Terms & Details)'),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: accent,
                              ),
                            ),
                            Icon(
                              _detailsExpanded
                                  ? Icons.keyboard_arrow_up_rounded
                                  : Icons.keyboard_arrow_down_rounded,
                              size: 18,
                              color: accent,
                            ),
                          ],
                        ),
                      ),
                    ),
                    AnimatedCrossFade(
                      duration: const Duration(milliseconds: 240),
                      crossFadeState: _detailsExpanded
                          ? CrossFadeState.showSecond
                          : CrossFadeState.showFirst,
                      firstChild: const SizedBox.shrink(),
                      secondChild: Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final block in p.formattedDescriptionBlocks)
                              _StyledTermBlock(
                                block: block,
                                accent: accent,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),

            // 2. Two-Wallet Claymorphic Payment Selector (Tatum Crypto Vault + USD Wallet)
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: 1.0),
              duration: const Duration(milliseconds: 440),
              curve: Curves.easeOutCubic,
              builder: (_, v, child) => Opacity(
                opacity: v,
                child: Transform.translate(
                  offset: Offset(0, 18 * (1 - v)),
                  child: child,
                ),
              ),
              child: SafiClayContainer(
                radius: 26,
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('Select Payment Wallet'),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      context.tr(
                          'SafiPay Crypto Vault automatically uses whichever USDT or USDC balance is available.'),
                      style: TextStyle(
                        fontSize: 11.5,
                        color: c.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    for (final w in [
                      (
                        'TATUM_AUTO',
                        context.tr('SafiPay Crypto Vault (USDT / USDC)'),
                        Icons.currency_bitcoin_rounded,
                        tatumBalance,
                      ),
                      (
                        'USD_WALLET',
                        context.tr('SafiPay Card USD Wallet'),
                        Icons.credit_card_rounded,
                        usdWalletBalance,
                      ),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: GestureDetector(
                          onTap: () => setState(() => _walletType = w.$1),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutCubic,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 14),
                            decoration: BoxDecoration(
                              color: _walletType == w.$1
                                  ? accent.withValues(alpha: isDark ? 0.14 : 0.09)
                                  : c.secondarySurface,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: _walletType == w.$1
                                    ? accent
                                    : Colors.transparent,
                                width: 1.6,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: accent.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(w.$3, color: accent, size: 20),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        w.$2,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13.5,
                                          color: c.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${context.tr('Available')}: \$${w.$4.toStringAsFixed(2)}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: w.$4 >= _totalUsd
                                              ? c.success
                                              : c.warning,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  _walletType == w.$1
                                      ? Icons.check_circle_rounded
                                      : Icons.radio_button_off_rounded,
                                  color: _walletType == w.$1
                                      ? accent
                                      : c.textMuted,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),

            if (!widget.salesEnabled) ...[
              const SizedBox(height: 16),
              SafiClayContainer(
                radius: 20,
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Icon(Icons.shield_outlined, color: c.warning),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        context.tr(
                            'Live purchasing is paused until Bitrefill Business API activation is completed.'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: c.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            if (!hasEnoughFunds && widget.salesEnabled) ...[
              const SizedBox(height: 14),
              SafiClayContainer(
                radius: 18,
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Icon(Icons.warning_amber_rounded, color: c.warning),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        context.tr(
                            'Selected wallet balance is lower than the order total. Submitting will fail without charging Bitrefill.'),
                        style: TextStyle(fontSize: 12, color: c.warning),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            if (_error != null) ...[
              const SizedBox(height: 14),
              SafiClayContainer(
                radius: 18,
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Icon(Icons.error_outline_rounded, color: c.error),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _error!,
                        style: TextStyle(color: c.error, fontSize: 12.5),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 22),

            // 3. Animated Claymorphic Pay Button
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: SafiClayButton(
                key: ValueKey('pay_$_submitting'),
                label: _submitting
                    ? context.tr('Processing...')
                    : '${context.tr('Pay')} \$${_totalUsd.toStringAsFixed(2)} USD',
                icon: Icons.verified_user_rounded,
                isLoading: _submitting,
                onPressed: widget.salesEnabled && !_submitting
                    ? () => _confirmAndPay(selectedBalance)
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PriceRow extends StatelessWidget {
  final String label;
  final String value;
  final SafiColorPalette c;
  final bool bold;
  final Color? highlight;

  const _PriceRow({
    required this.label,
    required this.value,
    required this.c,
    this.bold = false,
    this.highlight,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: bold ? 14.5 : 12.5,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
            color: bold ? c.textPrimary : c.textSecondary,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: bold ? 17 : 13,
            fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
            color: highlight ?? (bold ? c.primary : c.textPrimary),
          ),
        ),
      ],
    );
  }
}

class _CheckoutSpecTile extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String label;
  final String value;

  const _CheckoutSpecTile({
    required this.icon,
    required this.accent,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.isDark
            ? Colors.white.withValues(alpha: 0.04)
            : c.secondarySurface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: c.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: c.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _HighlightLine extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;

  const _HighlightLine({
    required this.icon,
    required this.color,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 12,
              color: c.textSecondary,
              height: 1.4,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _StyledTermBlock extends StatelessWidget {
  final String block;
  final Color accent;

  const _StyledTermBlock({
    required this.block,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    final clean = block.replaceFirst(RegExp(r'^•\s*'), '').trim();
    final isBullet = block.startsWith('•');

    // Bold key term prefix before "means" or ":"
    String? leadTerm;
    String body = clean;
    final meansIdx = clean.indexOf(' means ');
    final colonIdx = clean.indexOf(': ');
    if (meansIdx > 0 && meansIdx < 42) {
      leadTerm = clean.substring(0, meansIdx);
      body = clean.substring(meansIdx);
    } else if (colonIdx > 0 && colonIdx < 36) {
      leadTerm = clean.substring(0, colonIdx + 1);
      body = clean.substring(colonIdx + 1);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.isDark
            ? Colors.white.withValues(alpha: 0.03)
            : c.secondarySurface.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(14),
        border: Border(
          left: BorderSide(
            color: accent.withValues(alpha: isBullet ? 0.8 : 0.4),
            width: 3,
          ),
        ),
      ),
      child: RichText(
        text: TextSpan(
          style: TextStyle(
            fontSize: 12,
            color: c.textSecondary,
            height: 1.5,
          ),
          children: [
            if (leadTerm != null)
              TextSpan(
                text: leadTerm,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: c.textPrimary,
                ),
              ),
            TextSpan(text: body),
          ],
        ),
      ),
    );
  }
}
