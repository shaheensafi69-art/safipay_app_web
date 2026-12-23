import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../app/theme/app_theme.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../data/digital_catalog_service.dart';

import '../../../shared/widgets/app_back_navigation_scope.dart';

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
  bool _termsExpanded = false;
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
    final isDark = c.isDark;
    final accent = c.primary;
    final p = widget.product;

    final sortedPackages = [...p.packages]..sort((a, b) {
        final pa = a.priceUsd ?? p.priceUsd;
        final pb = b.priceUsd ?? p.priceUsd;
        return pa.compareTo(pb);
      });
    final selectedPkg = sortedPackages.isNotEmpty
        ? sortedPackages[_selectedPackageIdx.clamp(0, sortedPackages.length - 1)]
        : null;
    final unitUsd = selectedPkg?.priceUsd ?? p.priceUsd;
    final totalUsd = unitUsd * _quantity;

    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(leading: const SafiBackButton(), 
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          p.cleanTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            // 1. Flagship Claymorphic Hero Card
            SafiClayContainer(
              radius: 28,
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 92,
                        height: 64,
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: [
                            BoxShadow(
                              color: accent.withValues(alpha: 0.14),
                              blurRadius: 14,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: p.imageRef != null && p.imageRef!.isNotEmpty
                            ? Image.network(
                                p.imageRef!,
                                fit: BoxFit.contain,
                                errorBuilder: (_, __, ___) => Icon(
                                  Icons.card_giftcard_rounded,
                                  color: accent,
                                  size: 28,
                                ),
                              )
                            : Icon(Icons.card_giftcard_rounded,
                                color: accent, size: 28),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.cleanTitle,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: c.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                _MiniBadge(
                                  label: p.countryName.isNotEmpty
                                      ? p.countryName
                                      : p.region,
                                  color: accent,
                                ),
                                _MiniBadge(
                                  label: context.tr('Instant Delivery'),
                                  color: c.success,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.04)
                          : c.secondarySurface,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          context.tr('Total Price'),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: c.textSecondary,
                          ),
                        ),
                        Text(
                          '\$${totalUsd.toStringAsFixed(2)} USD',
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w900,
                            color: accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // 2. Amount / Package Selector Grid
            if (sortedPackages.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text(
                context.tr('Select Amount'),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: c.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: sortedPackages.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 2.15,
                ),
                itemBuilder: (_, i) {
                  final pkg = sortedPackages[i];
                  final selected = i == _selectedPackageIdx;
                  final price = pkg.priceUsd ?? p.priceUsd;
                  return GestureDetector(
                    onTap: () => setState(() => _selectedPackageIdx = i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: selected
                            ? accent.withValues(alpha: isDark ? 0.16 : 0.10)
                            : c.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: selected
                              ? accent
                              : c.border.withValues(alpha: 0.7),
                          width: selected ? 1.6 : 1,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            pkg.displayLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                              color: c.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '\$${price.toStringAsFixed(2)} USD',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],

            // 3. Recipient Phone Input (only for refills)
            if (p.isRefill) ...[
              const SizedBox(height: 16),
              SafiClayContainer(
                radius: 20,
                padding: const EdgeInsets.all(14),
                child: TextField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    filled: false,
                    fillColor: Colors.transparent,
                    border: InputBorder.none,
                    icon: Icon(Icons.phone_android_rounded, color: accent),
                    hintText: context.tr('Recipient phone (+93...)'),
                  ),
                ),
              ),
            ],

            // 4. Quantity Stepper
            const SizedBox(height: 16),
            SafiClayContainer(
              radius: 20,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  Text(
                    context.tr('Quantity'),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: c.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: _quantity > 1
                        ? () => setState(() => _quantity--)
                        : null,
                    icon: Icon(Icons.remove_circle_outline_rounded,
                        color: _quantity > 1 ? accent : c.textMuted),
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
                    onPressed: _quantity < 10
                        ? () => setState(() => _quantity++)
                        : null,
                    icon: Icon(Icons.add_circle_outline_rounded,
                        color: _quantity < 10 ? accent : c.textMuted),
                  ),
                ],
              ),
            ),

            // 5. Structured Product Details & Expandable Terms
            if (p.formattedDescriptionBlocks.isNotEmpty) ...[
              const SizedBox(height: 16),
              SafiClayContainer(
                radius: 24,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          context.tr('How to Redeem & Details'),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: c.textPrimary,
                          ),
                        ),
                        GestureDetector(
                          onTap: () =>
                              setState(() => _termsExpanded = !_termsExpanded),
                          child: Text(
                            _termsExpanded
                                ? context.tr('Show Less')
                                : context.tr('See More'),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: accent,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    for (final block in (_termsExpanded
                        ? p.formattedDescriptionBlocks
                        : p.formattedDescriptionBlocks.take(2).toList()))
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.03)
                              : c.secondarySurface.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(12),
                          border: Border(
                            left: BorderSide(
                              color: accent.withValues(alpha: 0.65),
                              width: 3,
                            ),
                          ),
                        ),
                        child: Text(
                          block,
                          maxLines: _termsExpanded ? null : 3,
                          overflow: _termsExpanded
                              ? TextOverflow.visible
                              : TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: c.textSecondary,
                            height: 1.45,
                          ),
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
              onPressed: () {
                context.push('/digital-checkout', extra: {
                  'product': p,
                  'salesEnabled': widget.salesEnabled,
                  'package': selectedPkg,
                  'quantity': _quantity,
                  'phoneNumber': _phoneCtrl.text.trim(),
                });
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _MiniBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}
