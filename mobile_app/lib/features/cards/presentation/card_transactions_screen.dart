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
import '../../transactions/presentation/transaction_detail_screen.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../shared/widgets/app_back_navigation_scope.dart';

class CardTransactionsScreen extends ConsumerWidget {
  const CardTransactionsScreen({super.key});

  void _showDetailSheet(BuildContext context, TransactionModel tx) {
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => TransactionDetailScreen(tx: tx),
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
              cat == 'CARD_DEPOSIT' ||
              cat == 'VISA_DIRECT' ||
              cat == 'REFUND' ||
              cat == 'DECLINED' ||
              cat.startsWith('CARD_') ||
              t.source == 'card_transactions' ||
              t.source == 'ktap_ledger_entries';
        })
        .toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(leading: const SafiBackButton(), title: Text(AppLocalizations.tr('Card Transactions'))),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async {
            await ref
                .read(supabaseServiceProvider)
                .syncAllActiveCards(force: true);
            ref.invalidate(virtualCardsProvider);
            ref.invalidate(transactionsProvider);
            await ref.read(transactionsProvider.future);
          },
          child: txAsync.isLoading && cardTxs.isEmpty
              ? Center(child: CircularProgressIndicator(color: AppColors.primary))
              : cardTxs.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        const SizedBox(height: 60),
                        SafiEmptyState(
                          illustration: SafiIllustrationType.emptyTransactions,
                          title: AppLocalizations.tr('No Card Transactions'),
                          subtitle: AppLocalizations.tr(
                              'Authorizations, settlements, and refunds on your Visa card will appear here.'),
                        ),
                      ],
                    )
                  : ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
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
                                    AppLocalizations.localizeSystemMessage(tx.title),
                                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                                  ),
                                  Text(
                                    AppFormatters.shortDate(tx.createdAt),
                                    style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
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
      ),
    );
  }
}
