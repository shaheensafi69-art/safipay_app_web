// ==============================================================================
// SCREENS 61-64: UNIFIED CLAYMORPHIC ACTIVITY & TRANSACTION CENTER
// File: lib/features/transactions/presentation/transactions_screen.dart
// Synced with Supabase `transactions`, `remittances`, `card_transactions`,
// and `payment_requests`.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/models.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';

class TransactionsScreen extends ConsumerStatefulWidget {
  final TransactionModel? initialSelected;

  const TransactionsScreen({super.key, this.initialSelected});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  final _searchCtrl = TextEditingController();
  String _selectedCategory = 'ALL';
  String _selectedStatus = 'ALL';
  String _searchQuery = '';

  static const _categories = <Map<String, dynamic>>[
    {'id': 'ALL', 'label': 'All', 'icon': Icons.apps_rounded},
    {'id': 'CARD_PURCHASE', 'label': 'Cards', 'icon': Icons.credit_card_rounded},
    {'id': 'DEPOSIT', 'label': 'Deposits', 'icon': Icons.south_west_rounded},
    {'id': 'TRANSFER', 'label': 'Transfers', 'icon': Icons.swap_horiz_rounded},
    {'id': 'VISA_DIRECT', 'label': 'Visa Direct', 'icon': Icons.bolt_rounded},
    {'id': 'FEE', 'label': 'Fees', 'icon': Icons.percent_rounded},
  ];

  @override
  void initState() {
    super.initState();
    if (widget.initialSelected != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showReceiptModal(widget.initialSelected!);
      });
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _showReceiptModal(TransactionModel tx) {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          28 + MediaQuery.of(ctx).padding.bottom,
        ),
        decoration: const BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Center(child: SafiStatusBadge.fromStatus(tx.status)),
              const SizedBox(height: 14),
              Text(
                '${tx.isCredit ? '+' : '-'}${AppFormatters.usd(tx.amountUsd)}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  color: tx.isCredit ? AppColors.success : AppColors.primaryDark,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                tx.title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 20),
              SafiClayContainer(
                radius: 22,
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    _ReceiptRow('Category', tx.category.replaceAll('_', ' ')),
                    const Divider(height: 20),
                    _ReceiptRow('Date', AppFormatters.shortDate(tx.createdAt)),
                    const Divider(height: 20),
                    _ReceiptRow('Fee', AppFormatters.usd(tx.feeUsd)),
                    const Divider(height: 20),
                    _ReceiptRow('Reference ID', tx.referenceId),
                    if (tx.declineReason != null &&
                        tx.declineReason!.trim().isNotEmpty) ...[
                      const Divider(height: 20),
                      _ReceiptRow('Notes', tx.declineReason!.trim()),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),
              SafiClayButton(
                label: 'Copy Official Receipt',
                icon: Icons.copy_all_rounded,
                onPressed: () {
                  final receiptText =
                      'SAFIPAY OFFICIAL RECEIPT\nTitle: ${tx.title}\nAmount: ${tx.isCredit ? '+' : '-'}${AppFormatters.usd(tx.amountUsd)}\nFee: ${AppFormatters.usd(tx.feeUsd)}\nStatus: ${tx.status}\nDate: ${AppFormatters.shortDate(tx.createdAt)}\nRef: ${tx.referenceId}';
                  Clipboard.setData(ClipboardData(text: receiptText));
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Transaction receipt copied to clipboard'),
                      backgroundColor: AppColors.success,
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _iconFor(TransactionModel tx) {
    switch (tx.category) {
      case 'DEPOSIT':
        return Icons.south_west_rounded;
      case 'CARD_PURCHASE':
        return Icons.credit_card_rounded;
      case 'VISA_DIRECT':
        return Icons.bolt_rounded;
      case 'FEE':
        return Icons.percent_rounded;
      case 'REFUND':
        return Icons.replay_rounded;
      default:
        return tx.isCredit
            ? Icons.south_west_rounded
            : Icons.north_east_rounded;
    }
  }

  Color _accentFor(TransactionModel tx) {
    if (tx.status == 'FAILED' || tx.status == 'DECLINED') {
      return AppColors.error;
    }
    if (tx.isCredit) return AppColors.success;
    switch (tx.category) {
      case 'VISA_DIRECT':
        return AppColors.info;
      case 'FEE':
        return AppColors.warning;
      default:
        return AppColors.primaryDark;
    }
  }

  @override
  Widget build(BuildContext context) {
    final txAsync = ref.watch(transactionsProvider);
    final all = txAsync.valueOrNull ?? [];

    final totalInflow = all
        .where((t) => t.isCredit && t.status != 'FAILED' && t.status != 'DECLINED')
        .fold<double>(0.0, (sum, t) => sum + t.amountUsd);
    final totalOutflow = all
        .where((t) => !t.isCredit && t.status != 'FAILED' && t.status != 'DECLINED')
        .fold<double>(0.0, (sum, t) => sum + t.amountUsd);

    final filtered = all.where((t) {
      final catOk =
          _selectedCategory == 'ALL' || t.category == _selectedCategory;
      final statusOk = _selectedStatus == 'ALL' ||
          t.status.toUpperCase() == _selectedStatus;
      final q = _searchQuery.toLowerCase();
      final searchOk = q.isEmpty ||
          t.title.toLowerCase().contains(q) ||
          t.referenceId.toLowerCase().contains(q) ||
          t.category.toLowerCase().contains(q);
      return catOk && statusOk && searchOk;
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async {
            ref.invalidate(transactionsProvider);
            await ref.read(transactionsProvider.future);
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Activity & Ledger',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineMedium
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'Real-time deposits, transfers & virtual card activity',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          PopupMenuButton<String>(
                            tooltip: 'Filter by status',
                            onSelected: (v) =>
                                setState(() => _selectedStatus = v),
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                  value: 'ALL', child: Text('Status: All')),
                              PopupMenuItem(
                                  value: 'COMPLETED',
                                  child: Text('Status: Completed')),
                              PopupMenuItem(
                                  value: 'PENDING',
                                  child: Text('Status: Pending')),
                              PopupMenuItem(
                                  value: 'FAILED',
                                  child: Text('Status: Failed / Declined')),
                            ],
                            child: SafiClayContainer(
                              radius: 18,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              color: _selectedStatus == 'ALL'
                                  ? AppColors.surface
                                  : AppColors.secondarySurface,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.tune_rounded,
                                    size: 18,
                                    color: AppColors.primaryDark,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    _selectedStatus == 'ALL'
                                        ? 'Filter'
                                        : _selectedStatus,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primaryDark,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Cash Flow Summary Claymorphic Card
                      SafiClayContainer(
                        radius: 26,
                        padding: const EdgeInsets.all(18),
                        child: Row(
                          children: [
                            Expanded(
                              child: _FlowMetric(
                                label: 'Total Inflow',
                                amount: '+${AppFormatters.usd(totalInflow)}',
                                icon: Icons.south_west_rounded,
                                bg: AppColors.successSoft,
                                fg: AppColors.success,
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 44,
                              color: AppColors.border,
                              margin:
                                  const EdgeInsets.symmetric(horizontal: 12),
                            ),
                            Expanded(
                              child: _FlowMetric(
                                label: 'Total Outflow',
                                amount: '-${AppFormatters.usd(totalOutflow)}',
                                icon: Icons.north_east_rounded,
                                bg: AppColors.secondarySurface,
                                fg: AppColors.primaryDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Search Bar
                      SafiClayContainer(
                        radius: 20,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        child: TextField(
                          controller: _searchCtrl,
                          onChanged: (v) =>
                              setState(() => _searchQuery = v.trim()),
                          decoration: InputDecoration(
                            hintText: 'Search merchant, @tag or reference ID',
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            contentPadding:
                                const EdgeInsets.symmetric(vertical: 12),
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              color: AppColors.primary,
                            ),
                            suffixIcon: _searchQuery.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.close_rounded,
                                        size: 18),
                                    onPressed: () {
                                      _searchCtrl.clear();
                                      setState(() => _searchQuery = '');
                                    },
                                  )
                                : null,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Claymorphic Category Filter Strip
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: _categories.map((cat) {
                            final id = cat['id'] as String;
                            final label = cat['label'] as String;
                            final icon = cat['icon'] as IconData;
                            final selected = _selectedCategory == id;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: GestureDetector(
                                onTap: () =>
                                    setState(() => _selectedCategory = id),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    gradient: selected
                                        ? const LinearGradient(
                                            colors: [
                                              Color(0xFF2EA08A),
                                              Color(0xFF1F7565),
                                            ],
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                          )
                                        : null,
                                    color: selected ? null : AppColors.surface,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: selected
                                          ? Colors.white.withValues(alpha: 0.35)
                                          : Colors.white
                                              .withValues(alpha: 0.92),
                                      width: 1.4,
                                    ),
                                    boxShadow: selected
                                        ? AppShadows.clayPrimaryButton
                                        : AppShadows.claySurface,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        icon,
                                        size: 15,
                                        color: selected
                                            ? Colors.white
                                            : AppColors.primaryDark,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        label,
                                        style: TextStyle(
                                          color: selected
                                              ? Colors.white
                                              : AppColors.textPrimary,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),

              if (txAsync.hasError && all.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
                    child: SafiClayContainer(
                      child: Column(
                        children: [
                          const Icon(Icons.cloud_off_rounded,
                              size: 38, color: AppColors.textMuted),
                          const SizedBox(height: 10),
                          const Text(
                            'Unable to sync activity feed',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 12),
                          SafiClayButton(
                            label: 'Retry',
                            onPressed: () =>
                                ref.invalidate(transactionsProvider),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else if (txAsync.isLoading && all.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  ),
                )
              else if (filtered.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 124),
                    child: SafiClayContainer(
                      radius: 26,
                      padding: const EdgeInsets.symmetric(
                        vertical: 28,
                        horizontal: 20,
                      ),
                      child: Column(
                        children: [
                          const SafiIllustration(
                            type: SafiIllustrationType.emptyTransactions,
                            size: 104,
                          ),
                          const SizedBox(height: 14),
                          Text(
                            all.isEmpty
                                ? 'No Transactions Yet'
                                : 'No Matching Transactions',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            all.isEmpty
                                ? 'Fund your wallet, send a transfer, or spend with your Virtual Visa Card to see live entries here.'
                                : 'Try clearing your search or category filter.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textSecondary,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 124),
                  sliver: SliverList.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (_, i) {
                      final tx = filtered[i];
                      final accent = _accentFor(tx);
                      return SafiClayContainer(
                        radius: 22,
                        padding: const EdgeInsets.all(15),
                        onTap: () => _showReceiptModal(tx),
                        child: Row(
                          children: [
                            Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(15),
                              ),
                              child: Icon(
                                _iconFor(tx),
                                color: accent,
                                size: 21,
                              ),
                            ),
                            const SizedBox(width: 13),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    tx.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14.5,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${tx.category.replaceAll('_', ' ')} • ${AppFormatters.shortDate(tx.createdAt)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '${tx.isCredit ? '+' : '-'}${AppFormatters.usd(tx.amountUsd)}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14.5,
                                    color: tx.isCredit
                                        ? AppColors.success
                                        : AppColors.textPrimary,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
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
            ],
          ),
        ),
      ),
    );
  }
}

class _FlowMetric extends StatelessWidget {
  final String label;
  final String amount;
  final IconData icon;
  final Color bg;
  final Color fg;

  const _FlowMetric({
    required this.label,
    required this.amount,
    required this.icon,
    required this.bg,
    required this.fg,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 18, color: fg),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                amount,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: fg,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ReceiptRow extends StatelessWidget {
  final String label;
  final String value;

  const _ReceiptRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12.5,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
