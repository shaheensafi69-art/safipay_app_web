import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../app/theme/app_theme.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../data/digital_catalog_service.dart';

import '../../../shared/widgets/app_back_navigation_scope.dart';

class TopUpPackageDetailScreen extends StatelessWidget {
  final DigitalProductItem product;
  final DigitalPackageOption package;
  final String phoneNumber;
  final bool salesEnabled;

  const TopUpPackageDetailScreen({
    super.key,
    required this.product,
    required this.package,
    required this.phoneNumber,
    required this.salesEnabled,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    final isDark = c.isDark;
    final accent = c.primary;

    final faceVal = package.faceValue;
    final currency = (package.faceCurrency ?? '').toUpperCase();
    final faceLabel = faceVal != null
        ? '${faceVal.toStringAsFixed(faceVal % 1 == 0 ? 0 : 2)} $currency'.trim()
        : package.externalPackageId;
    final usd = package.priceUsd ?? product.priceUsd;
    final origUsd = package.originalPriceUsd ?? product.originalPriceUsd;
    final disc = package.discountPercent ?? product.discountPercent;

    final isAfghanistan = (product.region.toUpperCase() == 'AF' ||
            currency == 'AFN') &&
        faceVal != null &&
        faceVal > 0;
    final govTax = isAfghanistan ? faceVal * 0.10 : 0.0;
    final netBalance = isAfghanistan ? faceVal - govTax : 0.0;

    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(leading: const SafiBackButton(), 
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(context.tr('Package Details')),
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
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Elevated Operator Logo
                      Container(
                        width: 76,
                        height: 58,
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: [
                            BoxShadow(
                              color: accent.withValues(alpha: 0.16),
                              blurRadius: 14,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: product.imageRef != null
                            ? Image.network(
                                product.imageRef!,
                                fit: BoxFit.contain,
                                errorBuilder: (_, __, ___) => Icon(
                                  Icons.cell_tower_rounded,
                                  color: accent,
                                  size: 26,
                                ),
                              )
                            : Icon(
                                Icons.cell_tower_rounded,
                                color: accent,
                                size: 26,
                              ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              product.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: c.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              faceLabel,
                              style: TextStyle(
                                fontSize: 25,
                                fontWeight: FontWeight.w900,
                                color: c.textPrimary,
                                letterSpacing: -0.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Recessed Claymorphic Price & Instant Delivery Strip
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.04)
                          : c.secondarySurface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.tr('Payable Total'),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: c.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  Text(
                                    '\$${usd.toStringAsFixed(2)} USD',
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w900,
                                      color: accent,
                                    ),
                                  ),
                                  if (disc > 0 && origUsd > usd) ...[
                                    const SizedBox(width: 8),
                                    Text(
                                      '\$${origUsd.toStringAsFixed(2)}',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: c.textMuted,
                                        decoration: TextDecoration.lineThrough,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 7),
                          decoration: BoxDecoration(
                            color: c.success.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.bolt_rounded,
                                  size: 15, color: c.success),
                              const SizedBox(width: 4),
                              Text(
                                context.tr('Instant'),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: c.success,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 2. Claymorphic Delivery & Number Summary Grid
            SafiClayContainer(
              radius: 24,
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr('Recharge Summary'),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  _ClayDetailTile(
                    icon: Icons.phone_android_rounded,
                    accent: accent,
                    label: context.tr('Recipient Number'),
                    value: phoneNumber.isNotEmpty ? phoneNumber : '-',
                  ),
                  const SizedBox(height: 10),
                  _ClayDetailTile(
                    icon: Icons.public_rounded,
                    accent: accent,
                    label: context.tr('Country'),
                    value: product.countryName.isNotEmpty
                        ? product.countryName
                        : product.region,
                  ),
                  const SizedBox(height: 10),
                  _ClayDetailTile(
                    icon: Icons.verified_user_rounded,
                    accent: c.success,
                    label: context.tr('Delivery Method'),
                    value: context.tr('Automatic Carrier Top-Up'),
                  ),
                ],
              ),
            ),

            // 3. Afghanistan 10% Gov Telecom Tax Transparency Breakdown
            if (isAfghanistan) ...[
              const SizedBox(height: 16),
              SafiClayContainer(
                radius: 24,
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(Icons.account_balance_rounded,
                              color: accent, size: 19),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            context.tr('Afghanistan Telecom Tax Breakdown'),
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w900,
                              color: c.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: c.success.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: c.success.withValues(alpha: 0.30),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  context.tr('Net Airtime Received'),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: c.success,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${netBalance.toStringAsFixed(netBalance % 1 == 0 ? 0 : 1)} AFN',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    color: c.success,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: c.warning.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: c.warning.withValues(alpha: 0.30),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  context.tr('Gov. Tax (10%)'),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: c.warning,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${govTax.toStringAsFixed(govTax % 1 == 0 ? 0 : 1)} AFN',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    color: c.warning,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      context.tr(
                          'Under Afghanistan telecom law, 5 AFN per 50 AFN (10%) is deducted by the government as telecom tax. The net credit shown above arrives directly in the recipient mobile balance.'),
                      style: TextStyle(
                        fontSize: 12,
                        color: c.textSecondary,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // 4. Full Product Description & Delivery Information
            const SizedBox(height: 16),
            SafiClayContainer(
              radius: 24,
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.description_outlined, color: accent, size: 19),
                      const SizedBox(width: 8),
                      Text(
                        context.tr('Product Information'),
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w900,
                          color: c.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    product.description.isNotEmpty
                        ? product.description
                        : '${product.title} — ${context.tr('Instant direct mobile recharge delivered automatically to the destination number.')}',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: c.textSecondary,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 22),

            // 5. Continue to Checkout Button
            SafiClayButton(
              label: context.tr('Continue to Checkout'),
              icon: Icons.lock_outline_rounded,
              onPressed: () {
                context.push('/digital-checkout', extra: {
                  'product': product,
                  'salesEnabled': salesEnabled,
                  'package': package,
                  'quantity': 1,
                  'phoneNumber': phoneNumber,
                });
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _ClayDetailTile extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String label;
  final String value;

  const _ClayDetailTile({
    required this.icon,
    required this.accent,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: c.isDark
            ? Colors.white.withValues(alpha: 0.04)
            : c.secondarySurface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 17, color: accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                color: c.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: c.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
