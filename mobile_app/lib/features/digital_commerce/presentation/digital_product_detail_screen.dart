import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../app/theme/app_theme.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../data/digital_catalog_service.dart';

class DigitalProductDetailScreen extends StatefulWidget {
  final DigitalProductItem product;
  final bool salesEnabled;
  final String? initialPhone;

  const DigitalProductDetailScreen({
    super.key,
    required this.product,
    required this.salesEnabled,
    this.initialPhone,
  });

  @override
  State<DigitalProductDetailScreen> createState() =>
      _DigitalProductDetailScreenState();
}

class _DigitalProductDetailScreenState
    extends State<DigitalProductDetailScreen> {
  int _selectedPackageIdx = 0;
  int _quantity = 1;
  late final TextEditingController _phoneCtrl;

  @override
  void initState() {
    super.initState();
    _phoneCtrl = TextEditingController(text: widget.initialPhone ?? '');
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    final p = widget.product;
    final packages = p.packages;
    final selectedPkg =
        packages.isNotEmpty ? packages[_selectedPackageIdx] : null;
    final totalUsd = p.priceUsd * _quantity;

    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          p.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
          children: [
            // Hero Product Clay Card
            SafiClayContainer(
              radius: 26,
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 84,
                        height: 58,
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: c.border.withValues(alpha: 0.6),
                          ),
                        ),
                        child: p.imageRef != null && p.imageRef!.isNotEmpty
                            ? Image.network(
                                p.imageRef!,
                                fit: BoxFit.contain,
                                errorBuilder: (_, __, ___) => Icon(
                                  Icons.card_giftcard_rounded,
                                  color: c.primary,
                                  size: 28,
                                ),
                              )
                            : Icon(
                                Icons.card_giftcard_rounded,
                                color: c.primary,
                                size: 28,
                              ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.title,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: c.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                _MetaPill(
                                  label: p.category.toUpperCase(),
                                  bg: c.secondarySurface,
                                  fg: c.primary,
                                ),
                                _MetaPill(
                                  label: p.countryName.isNotEmpty
                                      ? p.countryName
                                      : p.region,
                                  bg: c.secondarySurface,
                                  fg: c.textSecondary,
                                ),
                                if (p.discountPercent > 0)
                                  _MetaPill(
                                    label:
                                        '-${p.discountPercent.toStringAsFixed(1)}%',
                                    bg: Colors.red.withValues(alpha: 0.14),
                                    fg: Colors.red,
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr('Estimated Price'),
                            style: TextStyle(
                              fontSize: 11.5,
                              color: c.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '\$${totalUsd.toStringAsFixed(2)} USD',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              color: c.primary,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: (p.inStock > 0 ? c.success : c.error)
                              .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          p.inStock > 0
                              ? context.tr('In Stock')
                              : context.tr('Out of Stock'),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: p.inStock > 0 ? c.success : c.error,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Package / Denomination Selector
            if (packages.isNotEmpty) ...[
              Text(
                context.tr('Select Amount / Package'),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: c.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: List.generate(packages.length, (i) {
                  final pkg = packages[i];
                  final selected = i == _selectedPackageIdx;
                  final label = pkg.faceValue != null
                      ? '${pkg.faceValue!.toStringAsFixed(pkg.faceValue! % 1 == 0 ? 0 : 2)} ${pkg.faceCurrency ?? ''}'
                      : pkg.externalPackageId;
                  return ChoiceChip(
                    label: Text(
                      label.trim(),
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: selected ? c.onPrimary : c.textPrimary,
                      ),
                    ),
                    selected: selected,
                    selectedColor: c.primary,
                    backgroundColor: c.surface,
                    onSelected: (_) =>
                        setState(() => _selectedPackageIdx = i),
                  );
                }),
              ),
              const SizedBox(height: 16),
            ],

            // Phone number field if Mobile Top-Up
            if (p.isRefill) ...[
              SafiClayContainer(
                radius: 22,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('Recipient Phone Number (E.164)'),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        hintText: '+93700123456',
                        prefixIcon: const Icon(Icons.phone_android_rounded),
                        filled: true,
                        fillColor: c.secondarySurface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Quantity Selector
            SafiClayContainer(
              radius: 22,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    context.tr('Quantity'),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: c.textPrimary,
                    ),
                  ),
                  Row(
                    children: [
                      IconButton(
                        onPressed: _quantity > 1
                            ? () => setState(() => _quantity -= 1)
                            : null,
                        icon: const Icon(Icons.remove_circle_outline_rounded),
                      ),
                      Text(
                        '$_quantity',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: c.textPrimary,
                        ),
                      ),
                      IconButton(
                        onPressed: _quantity < 5
                            ? () => setState(() => _quantity += 1)
                            : null,
                        icon: const Icon(Icons.add_circle_outline_rounded),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Description / Terms
            if (p.description.isNotEmpty) ...[
              const SizedBox(height: 16),
              SafiClayContainer(
                radius: 22,
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('Details & Redemption Terms'),
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      p.description,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.55,
                        color: c.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 22),

            SafiClayButton(
              label: context.tr('Continue to Checkout'),
              icon: Icons.lock_outline_rounded,
              onPressed: p.inStock > 0
                  ? () {
                      context.push('/digital-checkout', extra: {
                        'product': p,
                        'salesEnabled': widget.salesEnabled,
                        'package': selectedPkg,
                        'quantity': _quantity,
                        'phoneNumber': _phoneCtrl.text.trim(),
                      });
                    }
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  final String label;
  final Color bg;
  final Color fg;

  const _MetaPill({
    required this.label,
    required this.bg,
    required this.fg,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: fg,
        ),
      ),
    );
  }
}
