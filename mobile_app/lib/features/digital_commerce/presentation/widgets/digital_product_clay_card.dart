import 'package:flutter/material.dart';

import '../../../../app/localization/app_localizations.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../shared/widgets/safipay_components.dart';
import '../../data/digital_catalog_service.dart';

class DigitalProductClayCard extends StatelessWidget {
  final DigitalProductItem product;
  final VoidCallback onTap;

  const DigitalProductClayCard({
    super.key,
    required this.product,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SafiClayContainer(
        radius: 22,
        padding: const EdgeInsets.all(14),
        onTap: onTap,
        child: Row(
          children: [
            Container(
              width: 64,
              height: 46,
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: c.border.withValues(alpha: 0.7),
                ),
              ),
              child: product.imageRef != null && product.imageRef!.isNotEmpty
                  ? Image.network(
                      product.imageRef!,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => Icon(
                        product.isRefill
                            ? Icons.phone_android_rounded
                            : product.isEsim
                                ? Icons.sim_card_rounded
                                : Icons.card_giftcard_rounded,
                        color: c.primary,
                      ),
                    )
                  : Icon(
                      product.isRefill
                          ? Icons.phone_android_rounded
                          : product.isEsim
                              ? Icons.sim_card_rounded
                              : Icons.card_giftcard_rounded,
                      color: c.primary,
                    ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: c.textPrimary,
                    ),
                  ),
                  if (product.description.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      product.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: c.textSecondary,
                      ),
                    ),
                  ],
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: c.secondarySurface,
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Text(
                          product.countryName.isNotEmpty
                              ? product.countryName
                              : product.region,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: c.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      if (product.packages.isNotEmpty)
                        Text(
                          '${product.packages.length} ${context.tr('plans')}',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: c.textMuted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (product.discountPercent > 0)
                  Container(
                    margin: const EdgeInsets.only(bottom: 4),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '-${product.discountPercent.toStringAsFixed(1)}%',
                      style: const TextStyle(
                        color: Colors.red,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                Text(
                  '\$${product.priceUsd.toStringAsFixed(2)}',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: c.primary,
                  ),
                ),
                Icon(
                  AppLocalizations.chevronForward(context),
                  size: 16,
                  color: c.textMuted,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
