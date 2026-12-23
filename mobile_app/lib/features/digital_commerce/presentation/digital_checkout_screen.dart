import 'package:flutter/material.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../app/theme/app_theme.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../data/digital_catalog_service.dart';

class DigitalCheckoutScreen extends StatefulWidget {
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
  State<DigitalCheckoutScreen> createState() => _DigitalCheckoutScreenState();
}

class _DigitalCheckoutScreenState extends State<DigitalCheckoutScreen> {
  String _walletType = 'TATUM_USDC';
  bool _submitting = false;
  String? _error;

  Future<void> _confirmAndPay() async {
    if (!widget.salesEnabled) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final quote = await DigitalCatalogService.createQuote(
        offerId: widget.product.offerId,
        quantity: widget.quantity,
        walletId: _walletType,
      );
      final order = await DigitalCatalogService.placeOrder(
        quoteId: quote['quoteId'].toString(),
        packageId: widget.selectedPackage?.externalPackageId,
        phoneNumber: widget.phoneNumber,
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(context.tr('Order Submitted')),
          content: Text(
            'Order ID: ${order['orderId']}\nStatus: ${order['state']}',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(context.tr('Done')),
            ),
          ],
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    final p = widget.product;
    final totalUsd = p.priceUsd * widget.quantity;
    final origUsd = p.originalPriceUsd * widget.quantity;

    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(context.tr('Checkout')),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
          children: [
            // Order Summary Clay Card
            SafiClayContainer(
              radius: 26,
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr('Order Summary'),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: c.primary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      if (p.imageRef != null && p.imageRef!.isNotEmpty) ...[
                        Container(
                          width: 60,
                          height: 42,
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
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
                              p.title,
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w900,
                                color: c.textPrimary,
                              ),
                            ),
                            Text(
                              '${widget.quantity}x • ${widget.selectedPackage?.faceValue ?? ''} ${widget.selectedPackage?.faceCurrency ?? p.region}',
                              style: TextStyle(
                                fontSize: 12,
                                color: c.textSecondary,
                              ),
                            ),
                            if (widget.phoneNumber.isNotEmpty)
                              Text(
                                widget.phoneNumber,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: c.primary,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  _PriceRow(
                    label: context.tr('Subtotal'),
                    value: '\$${origUsd.toStringAsFixed(2)} USD',
                    c: c,
                  ),
                  if (p.discountPercent > 0) ...[
                    const SizedBox(height: 6),
                    _PriceRow(
                      label: '${context.tr('Discount')} (${p.discountPercent.toStringAsFixed(1)}%)',
                      value: '-\$${(origUsd - totalUsd).toStringAsFixed(2)} USD',
                      c: c,
                      highlight: Colors.red,
                    ),
                  ],
                  const SizedBox(height: 8),
                  _PriceRow(
                    label: context.tr('Total Due'),
                    value: '\$${totalUsd.toStringAsFixed(2)} USD',
                    c: c,
                    bold: true,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Wallet Payment Selector
            SafiClayContainer(
              radius: 24,
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr('Pay With SafiPay Wallet'),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (final w in const [
                    ('TATUM_USDC', 'Tatum USDC Vault (Polygon)', Icons.account_balance_wallet_rounded),
                    ('TATUM_USDT', 'Tatum USDT Vault (TRON)', Icons.currency_exchange_rounded),
                    ('USD_WALLET', 'SafiPay USD Wallet', Icons.wallet_rounded),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: InkWell(
                        onTap: () => setState(() => _walletType = w.$1),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 11),
                          decoration: BoxDecoration(
                            color: _walletType == w.$1
                                ? c.secondarySurface
                                : c.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: _walletType == w.$1
                                  ? c.primary
                                  : Colors.transparent,
                              width: 1.3,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(w.$3, color: c.primary, size: 20),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  w.$2,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                    color: c.textPrimary,
                                  ),
                                ),
                              ),
                              Icon(
                                _walletType == w.$1
                                    ? Icons.radio_button_checked_rounded
                                    : Icons.radio_button_off_rounded,
                                color: c.primary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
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

            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: c.error, fontSize: 12.5),
              ),
            ],

            const SizedBox(height: 22),

            SafiClayButton(
              label: _submitting
                  ? context.tr('Processing...')
                  : '${context.tr('Pay')} \$${totalUsd.toStringAsFixed(2)} USD',
              icon: Icons.verified_user_rounded,
              isLoading: _submitting,
              onPressed: widget.salesEnabled && !_submitting
                  ? _confirmAndPay
                  : null,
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
            fontSize: bold ? 16 : 13,
            fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
            color: highlight ?? (bold ? c.primary : c.textPrimary),
          ),
        ),
      ],
    );
  }
}
