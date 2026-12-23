import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../app/theme/app_theme.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../data/digital_catalog_service.dart';

import '../../../shared/widgets/app_back_navigation_scope.dart';

class OperatorPackagesScreen extends StatelessWidget {
  final DigitalProductItem operatorProduct;
  final List<DigitalPackageOption> packages;
  final String phoneNumber;
  final bool salesEnabled;

  const OperatorPackagesScreen({
    super.key,
    required this.operatorProduct,
    required this.packages,
    required this.phoneNumber,
    required this.salesEnabled,
  });

  bool get _isAfghanistan =>
      operatorProduct.region.toUpperCase() == 'AF' ||
      (packages.isNotEmpty &&
          (packages.first.faceCurrency ?? '').toUpperCase() == 'AFN');

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    final isDark = c.isDark;
    final accent = c.primary;

    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(leading: const SafiBackButton(), 
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(operatorProduct.title),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            // 1. Claymorphic Operator Hero Header
            SafiClayContainer(
              radius: 26,
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 72,
                        height: 54,
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.07),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: operatorProduct.imageRef != null
                            ? Image.network(
                                operatorProduct.imageRef!,
                                fit: BoxFit.contain,
                                errorBuilder: (_, __, ___) => Icon(
                                  Icons.cell_tower_rounded,
                                  color: accent,
                                ),
                              )
                            : Icon(Icons.cell_tower_rounded, color: accent),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              operatorProduct.title,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: c.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              phoneNumber.isNotEmpty
                                  ? phoneNumber
                                  : operatorProduct.countryName,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: accent,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 11, vertical: 6),
                        decoration: BoxDecoration(
                          color: c.success.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          context.tr('Instant'),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: c.success,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (operatorProduct.description.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      operatorProduct.description,
                      maxLines: 4,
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

            // Afghanistan 10% Gov Telecom Tax Transparency Notice
            if (_isAfghanistan) ...[
              const SizedBox(height: 14),
              SafiClayContainer(
                radius: 20,
                padding: const EdgeInsets.all(15),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.account_balance_rounded,
                          size: 19, color: accent),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        context.tr(
                            'Afghanistan Telecom Tax (10%): 5 AFN per 50 AFN is collected by the government (e.g. 500 AFN delivers 450 AFN net balance + 50 AFN telecom tax).'),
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

            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr('Available Packages'),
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
                    '${packages.length}',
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

            if (packages.isEmpty)
              SafiClayContainer(
                radius: 22,
                padding: const EdgeInsets.all(20),
                child: Text(
                  context.tr('No packages available for this operator.'),
                  style: TextStyle(fontSize: 13, color: c.textSecondary),
                ),
              )
            else
              ...packages.map((pkg) {
                final faceVal = pkg.faceValue;
                final currency = (pkg.faceCurrency ?? '').toUpperCase();
                final faceLabel = faceVal != null
                    ? '${faceVal.toStringAsFixed(faceVal % 1 == 0 ? 0 : 2)} $currency'
                        .trim()
                    : pkg.externalPackageId;
                final usd = pkg.priceUsd ?? operatorProduct.priceUsd;
                final origUsd =
                    pkg.originalPriceUsd ?? operatorProduct.originalPriceUsd;
                final disc =
                    pkg.discountPercent ?? operatorProduct.discountPercent;

                final isAfn =
                    _isAfghanistan && faceVal != null && faceVal > 0;
                final taxAfn = isAfn ? faceVal * 0.10 : 0.0;
                final netAfn = isAfn ? faceVal - taxAfn : 0.0;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: SafiClayContainer(
                    radius: 26,
                    padding: const EdgeInsets.all(18),
                    onTap: () {
                      context.push('/topup-package', extra: {
                        'product': operatorProduct,
                        'package': pkg,
                        'phoneNumber': phoneNumber,
                        'salesEnabled': salesEnabled,
                      });
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            // Large Operator Logo Badge
                            Container(
                              width: 66,
                              height: 52,
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.07),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: operatorProduct.imageRef != null
                                  ? Image.network(
                                      operatorProduct.imageRef!,
                                      fit: BoxFit.contain,
                                      errorBuilder: (_, __, ___) => Icon(
                                        Icons.cell_tower_rounded,
                                        color: accent,
                                        size: 24,
                                      ),
                                    )
                                  : Icon(
                                      Icons.cell_tower_rounded,
                                      color: accent,
                                      size: 24,
                                    ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    faceLabel,
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w900,
                                      color: c.textPrimary,
                                      letterSpacing: -0.3,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    operatorProduct.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: c.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            // Highlighted USD Price Pill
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

                        const SizedBox(height: 14),
                        Divider(
                          height: 1,
                          color: c.border.withValues(alpha: 0.5),
                        ),
                        const SizedBox(height: 12),

                        if (isAfn)
                          Row(
                            children: [
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 7),
                                  decoration: BoxDecoration(
                                    color: c.success.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.check_circle_rounded,
                                          size: 14, color: c.success),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          '${context.tr('Net')}: ${netAfn.toStringAsFixed(netAfn % 1 == 0 ? 0 : 1)} AFN',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w800,
                                            color: c.success,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 7),
                                  decoration: BoxDecoration(
                                    color: c.warning.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.account_balance_rounded,
                                          size: 14, color: c.warning),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          '${context.tr('Tax')}: ${taxAfn.toStringAsFixed(taxAfn % 1 == 0 ? 0 : 1)} AFN',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w800,
                                            color: c.warning,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          )
                        else
                          Text(
                            operatorProduct.description.isNotEmpty
                                ? operatorProduct.description
                                : '${operatorProduct.title} • ${context.tr('Instant direct recharge to')} $phoneNumber',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: c.textSecondary,
                              height: 1.4,
                            ),
                          ),

                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(
                              context.tr('View details & continue'),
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
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
