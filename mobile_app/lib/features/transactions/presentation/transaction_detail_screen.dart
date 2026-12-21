// ==============================================================================
// TRANSACTION RECEIPT & DETAILS FULL-SCREEN PAGE
// File: lib/features/transactions/presentation/transaction_detail_screen.dart
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/models.dart';
import '../../../shared/widgets/merchant_logo_avatar.dart';
import '../../../shared/widgets/safipay_components.dart';

import '../../../app/localization/app_localizations.dart';

class TransactionDetailScreen extends StatelessWidget {
  final TransactionModel tx;
  final bool flagged;

  const TransactionDetailScreen({
    super.key,
    required this.tx,
    this.flagged = false,
  });

  void _copyReceipt(BuildContext context) {
    final feeText = tx.status.toUpperCase() == 'DECLINED'
        ? '\$0.00'
        : AppFormatters.usd(tx.feeUsd);
    final receiptText =
        '${AppLocalizations.tr('SafiPay')} • ${AppLocalizations.tr('Transaction Details')}\n'
        '${tx.title}\n'
        '${tx.isCredit ? '+' : '-'}${AppFormatters.usd(tx.amountUsd)}\n'
        '${AppLocalizations.tr('Fee')}: $feeText\n'
        '${AppLocalizations.tr('Status')}: ${AppLocalizations.localizeStatus(tx.status)}\n'
        '${AppLocalizations.tr('Date & Time')}: ${AppFormatters.shortDate(tx.createdAt)}\n'
        '${AppLocalizations.tr('Reference ID')}: ${tx.referenceId}';
    Clipboard.setData(ClipboardData(text: receiptText));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.tr('Transaction receipt copied to clipboard')),
        backgroundColor: AppColors.success,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final upperStatus = tx.status.toUpperCase();
    final isDeclined = upperStatus == 'DECLINED';
    final isPending = upperStatus == 'PENDING';
    final feeValue = isDeclined ? '\$0.00' : AppFormatters.usd(tx.feeUsd);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded,
              color: AppColors.textPrimary, size: 20),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        centerTitle: true,
        title: Text(
          AppLocalizations.tr('Transaction Details'),
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        actions: [
          IconButton(
            tooltip: AppLocalizations.tr('Copy Receipt'),
            icon: Icon(Icons.copy_all_rounded,
                color: AppColors.primary, size: 21),
            onPressed: () => _copyReceipt(context),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (flagged) ...[
                          SafiClayContainer(
                            color: AppColors.errorSoft,
                            borderColor:
                                AppColors.error.withValues(alpha: 0.35),
                            radius: 18,
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              children: [
                                Icon(Icons.gpp_maybe_rounded,
                                    color: AppColors.error, size: 20),
                                SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    AppLocalizations.tr('Transaction under account review'),
                                    style: TextStyle(
                                      color: AppColors.error,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],

                        // Hero Receipt Card
                        SafiClayContainer(
                          radius: 28,
                          color: AppColors.isDark
                              ? const Color(0xFF121A24)
                              : const Color(0xFFFFFFFF),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 26),
                          child: Column(
                            children: [
                              Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  MerchantLogoAvatar(
                                    merchantName: tx.title,
                                    size: 72,
                                    radius: 22,
                                    isSystem:
                                        MerchantLogoAvatar.isSystemTransaction(
                                      title: tx.title,
                                      category: tx.category,
                                    ),
                                  ),
                                  PositionedDirectional(
                                    bottom: -4,
                                    end: -4,
                                    child: Container(
                                      width: 26,
                                      height: 26,
                                      decoration: BoxDecoration(
                                        color: isDeclined
                                            ? AppColors.error
                                            : tx.isCredit
                                                ? AppColors.success
                                                : AppColors.primary,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: AppColors.surface,
                                          width: 2.2,
                                        ),
                                      ),
                                      child: Icon(
                                        isDeclined
                                            ? Icons.close_rounded
                                            : tx.isCredit
                                                ? Icons.south_west_rounded
                                                : Icons.north_east_rounded,
                                        size: 13,
                                        color: tx.isCredit || isDeclined
                                            ? Colors.white
                                            : AppColors.onPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              SafiStatusBadge.fromStatus(tx.status),
                              const SizedBox(height: 14),
                              Text(
                                '${tx.isCredit ? '+' : '-'}${AppFormatters.usd(tx.amountUsd)}',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 38,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -1.1,
                                  color: isDeclined
                                      ? AppColors.error
                                      : tx.isCredit
                                          ? AppColors.success
                                          : AppColors.textPrimary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ],
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                AppLocalizations.localizeSystemMessage(tx.title),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.secondarySurface,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  AppFormatters.shortDate(tx.createdAt),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        if (isPending) ...[
                          SafiClayContainer(
                            color: AppColors.warningSoft,
                            borderColor:
                                AppColors.warning.withValues(alpha: 0.35),
                            radius: 18,
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(Icons.schedule_rounded,
                                    color: AppColors.warning, size: 19),
                                SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    AppLocalizations.tr('Authorization pending settlement. Final settled amount may update once merchant clears.'),
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],

                        if (isDeclined) ...[
                          SafiClayContainer(
                            color: AppColors.errorSoft,
                            borderColor:
                                AppColors.error.withValues(alpha: 0.35),
                            radius: 18,
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.info_outline_rounded,
                                        color: AppColors.error, size: 18),
                                    SizedBox(width: 8),
                                    Text(
                                      AppLocalizations.tr('Declined Transaction Details'),
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.error,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  (tx.declineReason != null &&
                                          tx.declineReason!.trim().isNotEmpty)
                                      ? AppLocalizations.localizeSystemMessage(
                                          tx.declineReason!.trim())
                                      : AppLocalizations.tr(
                                          'Declined at point of sale (no card fee charged).'),
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.textPrimary,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],

                        // Receipt Breakdown Card
                        SafiClayContainer(
                          radius: 22,
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            children: [
                              _DetailRow(
                                AppLocalizations.tr('Category'),
                                AppLocalizations.localizeStatus(
                                    tx.category.replaceAll('_', ' ')),
                              ),
                              const Divider(height: 22),
                              _DetailRow(
                                AppLocalizations.tr('Date & Time'),
                                AppFormatters.shortDate(tx.createdAt),
                              ),
                              const Divider(height: 22),
                              _DetailRow(AppLocalizations.tr('Fee'), feeValue),
                              const Divider(height: 22),
                              _DetailRow(
                                AppLocalizations.tr('Reference ID'),
                                tx.referenceId,
                                copyable: true,
                                onCopy: () {
                                  Clipboard.setData(
                                      ClipboardData(text: tx.referenceId));
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(AppLocalizations.tr('Reference ID copied')),
                                      duration: Duration(seconds: 2),
                                    ),
                                  );
                                },
                              ),
                              if (!isDeclined &&
                                  tx.declineReason != null &&
                                  tx.declineReason!.trim().isNotEmpty) ...[
                                const Divider(height: 22),
                                _DetailRow(
                                  AppLocalizations.tr('Notes'),
                                  AppLocalizations.localizeSystemMessage(
                                      tx.declineReason!.trim()),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Sticky Bottom CTA
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              decoration: BoxDecoration(
                color: AppColors.surface,
                border: Border(
                  top: BorderSide(
                    color: AppColors.border.withValues(alpha: 0.6),
                  ),
                ),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: SafiClayButton(
                  label: AppLocalizations.tr('Copy Official Receipt'),
                  icon: Icons.copy_all_rounded,
                  onPressed: () => _copyReceipt(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final bool copyable;
  final VoidCallback? onCopy;

  const _DetailRow(
    this.label,
    this.value, {
    this.copyable = false,
    this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(width: 14),
        Flexible(
          child: GestureDetector(
            onTap: copyable ? onCopy : null,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    value,
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                if (copyable) ...[
                  const SizedBox(width: 6),
                  Icon(Icons.copy_rounded,
                      size: 14, color: AppColors.primary),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
