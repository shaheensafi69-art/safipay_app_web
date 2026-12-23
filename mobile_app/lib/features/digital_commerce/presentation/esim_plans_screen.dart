import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../app/theme/app_theme.dart';
import '../../../shared/widgets/country_picker.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../data/digital_catalog_service.dart';

import '../../../shared/widgets/app_back_navigation_scope.dart';

class EsimPlansScreen extends StatelessWidget {
  final DigitalProductItem esimProduct;
  final bool salesEnabled;

  const EsimPlansScreen({
    super.key,
    required this.esimProduct,
    required this.salesEnabled,
  });

  bool get _hasValidCountryIso {
    final r = esimProduct.region.toUpperCase();
    return r.length == 2 && r != 'XI' && r != 'XX' && r != 'GL';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    final isDark = c.isDark;
    final accent = c.primary;

    final sortedPackages = [...esimProduct.packages]..sort((a, b) {
        final pa = a.priceUsd ?? esimProduct.priceUsd;
        final pb = b.priceUsd ?? esimProduct.priceUsd;
        return pa.compareTo(pb);
      });

    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(leading: const SafiBackButton(), 
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(esimProduct.cleanTitle),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            // 1. Flagship Claymorphic eSIM Destination Hero Card
            SafiClayContainer(
              radius: 26,
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (_hasValidCountryIso)
                        CircularCountryFlag(
                          isoCode: esimProduct.region,
                          size: 52,
                          showBorder: true,
                        )
                      else
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.public_rounded,
                              color: accent, size: 28),
                        ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              esimProduct.cleanTitle,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: c.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              esimProduct.countryName.isNotEmpty
                                  ? esimProduct.countryName
                                  : esimProduct.region,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: accent,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: c.success.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          context.tr('Instant QR'),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: c.success,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (esimProduct.cleanDescription.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      esimProduct.cleanDescription,
                      maxLines: 5,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: c.textSecondary,
                        height: 1.45,
                      ),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 14),

            // 2. Compatibility Notice
            SafiClayContainer(
              radius: 20,
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.qr_code_2_rounded,
                        size: 20, color: accent),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      context.tr(
                          'Instant eSIM QR code & manual activation delivered in SafiPay immediately after payment.'),
                      style: TextStyle(
                        fontSize: 12,
                        color: c.textSecondary,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr('Select Data Plan'),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: c.textPrimary,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${sortedPackages.length}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: accent,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            if (sortedPackages.isEmpty)
              SafiClayContainer(
                radius: 22,
                padding: const EdgeInsets.all(18),
                child: Text(
                  context.tr('No eSIM plans available for this destination.'),
                  style: TextStyle(fontSize: 13, color: c.textSecondary),
                ),
              )
            else
              ...sortedPackages.map((pkg) {
                final planTitle = pkg.displayLabel;
                final usd = pkg.priceUsd ?? esimProduct.priceUsd;
                final origUsd =
                    pkg.originalPriceUsd ?? esimProduct.originalPriceUsd;
                final disc =
                    pkg.discountPercent ?? esimProduct.discountPercent;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: SafiClayContainer(
                    radius: 26,
                    padding: const EdgeInsets.all(18),
                    onTap: () {
                      context.push('/digital-checkout', extra: {
                        'product': esimProduct,
                        'salesEnabled': salesEnabled,
                        'package': pkg,
                        'quantity': 1,
                        'phoneNumber': '',
                      });
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            if (_hasValidCountryIso)
                              CircularCountryFlag(
                                isoCode: esimProduct.region,
                                size: 46,
                                showBorder: true,
                              )
                            else
                              Container(
                                width: 46,
                                height: 46,
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.14),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(Icons.sim_card_rounded,
                                    color: accent, size: 22),
                              ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    planTitle,
                                    style: TextStyle(
                                      fontSize: 17.5,
                                      fontWeight: FontWeight.w900,
                                      color: c.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${esimProduct.cleanTitle} • ${context.tr('4G / 5G Roaming Data')}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: c.textSecondary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 9),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: isDark
                                      ? const [
                                          AppColors.darkAccentPrimary,
                                          Color(0xFFC59B3E)
                                        ]
                                      : [c.primary, const Color(0xFF0E7A60)],
                                ),
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: [
                                  BoxShadow(
                                    color: accent.withValues(alpha: 0.25),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '\$${usd.toStringAsFixed(2)}',
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w900,
                                      color: isDark
                                          ? Colors.black
                                          : Colors.white,
                                    ),
                                  ),
                                  if (disc > 0 && origUsd > usd)
                                    Text(
                                      '\$${origUsd.toStringAsFixed(2)}',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: (isDark
                                                ? Colors.black
                                                : Colors.white)
                                            .withValues(alpha: 0.72),
                                        decoration: TextDecoration.lineThrough,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: c.success.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                context.tr('Instant QR Activation'),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: c.success,
                                ),
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  context.tr('Continue to Checkout'),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: accent,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  AppLocalizations.chevronForward(context),
                                  size: 16,
                                  color: accent,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
