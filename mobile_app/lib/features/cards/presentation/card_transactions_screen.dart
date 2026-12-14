// ==============================================================================
// SCREENS 46 & 47: CARD TRANSACTION HISTORY & DETAILS
// File: lib/features/cards/presentation/card_transactions_screen.dart
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/models.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';

class CardTransactionsScreen extends ConsumerWidget {
  const CardTransactionsScreen({super.key});

  void _showDetailSheet(BuildContext context, TransactionModel tx) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Center(child: SafiStatusBadge.fromStatus(tx.status)),
            const SizedBox(height: 12),
            Text(
              '${tx.isCredit ? '+' : '-'}${AppFormatters.usd(tx.amountUsd)}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w900,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              tx.title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 22),
            _DetailLine('Merchant / Description', tx.title),
            _DetailLine('Category', tx.category),
            _DetailLine('Date', AppFormatters.shortDate(tx.createdAt)),
            _DetailLine(
              'Fees',
              tx.status.toUpperCase() == 'DECLINED'
                  ? '\$0.00'
                  : AppFormatters.usd(tx.feeUsd),
            ),
            _DetailLine('Reference ID', tx.referenceId),
            if (tx.status.toUpperCase() == 'PENDING') ...[
              const SizedBox(height: 12),
              SafiClayContainer(
                color: AppColors.warningSoft,
                radius: 16,
                padding: const EdgeInsets.all(12),
                child: const Text(
                  'Authorization pending settlement. Final settled amount may update once merchant clears.',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ],
            if (tx.status.toUpperCase() == 'DECLINED') ...[
              const SizedBox(height: 12),
              SafiClayContainer(
                color: AppColors.errorSoft,
                borderColor: AppColors.error.withValues(alpha: 0.35),
                radius: 16,
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Declined Transaction Details',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.error,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      tx.declineReason ??
                          'Declined at point of sale (no card fee charged).',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final txAsync = ref.watch(transactionsProvider);
    final cardTxs = (txAsync.valueOrNull ?? [])
        .where((t) {
          final cat = t.category.toUpperCase();
          return cat == 'CARD_PURCHASE' ||
              cat == 'VISA_DIRECT' ||
              cat == 'REFUND' ||
              cat == 'DECLINED' ||
              cat.startsWith('CARD_');
        })
        .toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Card Transactions')),
      body: SafeArea(
        child: txAsync.isLoading
            ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
            : cardTxs.isEmpty
                ? const SafiEmptyState(
                    illustration: SafiIllustrationType.emptyTransactions,
                    title: 'No Card Transactions',
                    subtitle: 'Authorizations, settlements, and refunds on your Visa card will appear here.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(20),
                    itemCount: cardTxs.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, i) {
                      final tx = cardTxs[i];
                      return SafiClayContainer(
                        onTap: () => _showDetailSheet(context, tx),
                        radius: 20,
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: tx.status == 'DECLINED'
                                    ? AppColors.errorSoft
                                    : AppColors.secondarySurface,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                Icons.credit_card_rounded,
                                color: tx.status == 'DECLINED'
                                    ? AppColors.error
                                    : AppColors.primary,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    tx.title,
                                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                                  ),
                                  Text(
                                    AppFormatters.shortDate(tx.createdAt),
                                    style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '${tx.isCredit ? '+' : '-'}${AppFormatters.usd(tx.amountUsd)}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: tx.isCredit ? AppColors.success : AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                SafiStatusBadge.fromStatus(tx.status),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}

class _DetailLine extends StatelessWidget {
  final String label;
  final String value;

  const _DetailLine(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
