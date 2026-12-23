// ==============================================================================
// SCREENS 61-64: UNIFIED CLAYMORPHIC ACTIVITY & TRANSACTION CENTER
// File: lib/features/transactions/presentation/transactions_screen.dart
// Synced with Supabase `transactions`, `remittances`, `card_transactions`,
// and `payment_requests`.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/models.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/desktop_app_shell.dart';
import '../../../shared/widgets/merchant_logo_avatar.dart';
import '../../../shared/widgets/app_back_navigation_scope.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';
import 'transaction_detail_screen.dart';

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
    {
      'id': 'CARD_PURCHASE',
      'label': 'Cards',
      'icon': Icons.credit_card_rounded
    },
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
    final flagged = ref
            .read(restrictionTransactionKeysProvider)
            .valueOrNull
            ?.contains(tx.reviewKey) ??
        false;
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => TransactionDetailScreen(tx: tx, flagged: flagged),
      ),
    );
  }

  Widget _buildTransactionTile(TransactionModel tx, {bool grouped = false}) {
    final c = context.safiColors;
    final flagged = ref
            .watch(restrictionTransactionKeysProvider)
            .valueOrNull
            ?.contains(tx.reviewKey) ??
        false;
    final upperStatus = tx.status.toUpperCase();
    final isDeclined = upperStatus == 'DECLINED' || upperStatus == 'FAILED';
    final isSystem = MerchantLogoAvatar.isSystemTransaction(
      title: tx.title,
      category: tx.category,
    );
    final timeStr = AppFormatters.timeOnly(tx.createdAt);
    final catLabel =
        AppLocalizations.localizeStatus(tx.category.replaceAll('_', ' '));
    final subtitleText = timeStr.isNotEmpty ? '$catLabel • $timeStr' : catLabel;

    final rowContent = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: grouped ? 16 : 15,
        vertical: grouped ? 14 : 15,
      ),
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              MerchantLogoAvatar(
                merchantName: tx.title,
                size: 46,
                radius: 15,
                isSystem: isSystem,
              ),
              PositionedDirectional(
                bottom: -2,
                end: -2,
                child: Container(
                  width: 19,
                  height: 19,
                  decoration: BoxDecoration(
                    color: isDeclined
                        ? c.error
                        : tx.isCredit
                            ? c.success
                            : c.secondarySurface,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: c.surface,
                      width: 1.8,
                    ),
                  ),
                  child: Icon(
                    isDeclined
                        ? Icons.close_rounded
                        : tx.isCredit
                            ? Icons.south_west_rounded
                            : Icons.north_east_rounded,
                    size: 10.5,
                    color: isDeclined || tx.isCredit
                        ? Colors.white
                        : c.primaryContrast,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLocalizations.localizeSystemMessage(tx.title),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitleText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: c.textSecondary,
                    fontWeight: FontWeight.w500,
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
                  color: isDeclined
                      ? c.error
                      : tx.isCredit
                          ? c.success
                          : c.textPrimary,
                  decoration: isDeclined ? TextDecoration.lineThrough : null,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 4),
              if (flagged)
                Text(
                  context.tr('Under review'),
                  style: TextStyle(
                    color: c.error,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                )
              else
                SafiStatusBadge.fromStatus(tx.status),
            ],
          ),
          const SizedBox(width: 6),
          Icon(
            AppLocalizations.chevronForward(context),
            size: 16,
            color: c.textMuted,
          ),
        ],
      ),
    );

    if (grouped) {
      return Material(
        color: flagged ? c.errorSoft.withValues(alpha: 0.65) : Colors.transparent,
        child: InkWell(
          onTap: () => _showReceiptModal(tx),
          child: rowContent,
        ),
      );
    }

    return SafiClayContainer(
      radius: 20,
      color: flagged ? c.errorSoft : null,
      borderColor: flagged ? c.error.withValues(alpha: 0.45) : null,
      padding: EdgeInsets.zero,
      onTap: () => _showReceiptModal(tx),
      child: rowContent,
    );
  }

  List<_TxDayGroup> _groupByDay(List<TransactionModel> items) {
    final groups = <String, List<TransactionModel>>{};
    for (final tx in items) {
      final label = AppFormatters.dayBucketLabel(tx.createdAt);
      groups.putIfAbsent(label, () => []).add(tx);
    }
    return groups.entries
        .map((e) => _TxDayGroup(label: e.key, items: e.value))
        .toList();
  }

  void _clearFilters() {
    _searchCtrl.clear();
    setState(() {
      _selectedCategory = 'ALL';
      _selectedStatus = 'ALL';
      _searchQuery = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    ref.watch(localeProvider);
    final txAsync = ref.watch(transactionsProvider);
    final all = txAsync.valueOrNull ?? [];

    final totalInflow = all
        .where(
            (t) => t.isCredit && t.status != 'FAILED' && t.status != 'DECLINED')
        .fold<double>(0.0, (sum, t) => sum + t.amountUsd);
    final totalOutflow = all
        .where((t) =>
            !t.isCredit && t.status != 'FAILED' && t.status != 'DECLINED')
        .fold<double>(0.0, (sum, t) => sum + t.amountUsd);
    final netFlow = totalInflow - totalOutflow;
    final flowVolume = totalInflow + totalOutflow;
    final inflowRatio =
        flowVolume <= 0 ? 0.5 : (totalInflow / flowVolume).clamp(0.06, 0.94);

    final filtered = all.where((t) {
      final catOk = switch (_selectedCategory) {
        'ALL' => true,
        'CARD_PURCHASE' => t.category == 'CARD_PURCHASE' ||
            t.category == 'CARD_DEPOSIT' ||
            t.category == 'REFUND' ||
            t.source == 'card_transactions',
        'DEPOSIT' =>
          t.category == 'DEPOSIT' || t.category == 'CARD_DEPOSIT',
        _ => t.category == _selectedCategory,
      };
      final statusOk =
          _selectedStatus == 'ALL' || t.status.toUpperCase() == _selectedStatus;
      final q = _searchQuery.toLowerCase();
      final searchOk = q.isEmpty ||
          t.title.toLowerCase().contains(q) ||
          t.referenceId.toLowerCase().contains(q) ||
          t.category.toLowerCase().contains(q);
      return catOk && statusOk && searchOk;
    }).toList();

    final hasActiveFilter = _selectedCategory != 'ALL' ||
        _selectedStatus != 'ALL' ||
        _searchQuery.isNotEmpty;
    final dayGroups = _groupByDay(filtered);

    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: c.primary,
          onRefresh: () async {
            ref.invalidate(transactionsProvider);
            await ref.read(transactionsProvider.future);
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  isDesktopAppViewport(context) ? 28 : 20,
                  isDesktopAppViewport(context) ? 22 : 14,
                  isDesktopAppViewport(context) ? 28 : 20,
                  0,
                ),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header
                      Row(
                        children: [
                          if (!isDesktopAppViewport(context))
                            const Padding(
                              padding: EdgeInsetsDirectional.only(end: 4),
                              child: SafiBackButton(),
                            ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppLocalizations.tr('Activity & Ledger'),
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineMedium
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  AppLocalizations.tr(
                                      'Real-time deposits, transfers & virtual card activity'),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          if (hasActiveFilter) ...[
                            IconButton(
                              tooltip: AppLocalizations.tr('Clear Filters'),
                              onPressed: _clearFilters,
                              icon: Icon(
                                Icons.filter_alt_off_rounded,
                                size: 20,
                                color: c.primaryContrast,
                              ),
                            ),
                            const SizedBox(width: 4),
                          ],
                          PopupMenuButton<String>(
                            tooltip: AppLocalizations.tr('Filter by status'),
                            onSelected: (v) =>
                                setState(() => _selectedStatus = v),
                            itemBuilder: (_) => [
                              PopupMenuItem(
                                  value: 'ALL',
                                  child: Text(AppLocalizations.tr('Status: All'))),
                              PopupMenuItem(
                                  value: 'COMPLETED',
                                  child: Text(
                                      AppLocalizations.tr('Status: Completed'))),
                              PopupMenuItem(
                                  value: 'PENDING',
                                  child: Text(
                                      AppLocalizations.tr('Status: Pending'))),
                              PopupMenuItem(
                                  value: 'FAILED',
                                  child: Text(AppLocalizations.tr(
                                      'Status: Failed / Declined'))),
                            ],
                            child: SafiClayContainer(
                              radius: 18,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 13,
                                vertical: 10,
                              ),
                              color: _selectedStatus == 'ALL'
                                  ? c.surface
                                  : c.softAccentSurface,
                              borderColor: _selectedStatus == 'ALL'
                                  ? null
                                  : c.primary.withValues(alpha: 0.4),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.tune_rounded,
                                    size: 17,
                                    color: c.primaryContrast,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    _selectedStatus == 'ALL'
                                        ? AppLocalizations.tr('Filter')
                                        : AppLocalizations.localizeStatus(
                                            _selectedStatus),
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: c.primaryContrast,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Cash Flow Analytics Summary Card
                      SafiClayContainer(
                        radius: 26,
                        color: c.isDark
                            ? const Color(0xFF121A24)
                            : const Color(0xFFFFFFFF),
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: c.secondarySurface,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.insights_rounded,
                                        size: 14,
                                        color: c.primaryContrast,
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        AppLocalizations.tr('Cash Flow'),
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: c.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Spacer(),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: netFlow >= 0
                                        ? c.successSoft
                                        : c.errorSoft,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    '${AppLocalizations.tr('Net Flow')}: ${netFlow >= 0 ? '+' : '-'}${AppFormatters.usd(netFlow.abs())}',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                      color:
                                          netFlow >= 0 ? c.success : c.error,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures()
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: _FlowMetric(
                                    label: AppLocalizations.tr('Total Inflow'),
                                    amount:
                                        '+${AppFormatters.usd(totalInflow)}',
                                    icon: Icons.south_west_rounded,
                                    bg: c.successSoft,
                                    fg: c.success,
                                  ),
                                ),
                                Container(
                                  width: 1,
                                  height: 44,
                                  color: c.border,
                                  margin: const EdgeInsets.symmetric(
                                      horizontal: 12),
                                ),
                                Expanded(
                                  child: _FlowMetric(
                                    label: AppLocalizations.tr('Total Outflow'),
                                    amount:
                                        '-${AppFormatters.usd(totalOutflow)}',
                                    icon: Icons.north_east_rounded,
                                    bg: c.secondarySurface,
                                    fg: c.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: SizedBox(
                                height: 7,
                                child: Row(
                                  children: [
                                    Expanded(
                                      flex: (inflowRatio * 1000).round(),
                                      child: Container(
                                        decoration: BoxDecoration(
                                          gradient: AppColors.primaryGradient,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 2),
                                    Expanded(
                                      flex:
                                          ((1.0 - inflowRatio) * 1000).round(),
                                      child: Container(
                                        color: c.isDark
                                            ? const Color(0xFF283546)
                                            : const Color(0xFFD5E0DC),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Search Bar
                      Container(
                        decoration: BoxDecoration(
                          color: c.surface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: c.border.withValues(alpha: 0.55),
                            width: 0.9,
                          ),
                          boxShadow: c.isDark
                              ? AppShadows.darkClaySurface
                              : AppShadows.claySurface,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        child: TextField(
                          controller: _searchCtrl,
                          onChanged: (v) =>
                              setState(() => _searchQuery = v.trim()),
                          decoration: InputDecoration(
                            hintText: AppLocalizations.tr(
                                'Search merchant, @tag or reference ID'),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            contentPadding:
                                const EdgeInsets.symmetric(vertical: 14),
                            prefixIcon: Icon(
                              Icons.search_rounded,
                              color: c.primary,
                            ),
                            suffixIcon: _searchQuery.isNotEmpty
                                ? IconButton(
                                    icon: Icon(Icons.close_rounded,
                                        size: 18, color: c.textSecondary),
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

                      // Category Filter Strip
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: _categories.map((cat) {
                            final id = cat['id'] as String;
                            final label = cat['label'] as String;
                            final icon = cat['icon'] as IconData;
                            final selected = _selectedCategory == id;
                            return Padding(
                              padding: const EdgeInsetsDirectional.only(end: 8),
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
                                        ? AppColors.primaryGradient
                                        : null,
                                    color: selected ? null : c.surface,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: selected
                                          ? c.primary.withValues(alpha: 0.35)
                                          : c.border.withValues(alpha: 0.5),
                                      width: 0.9,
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
                                            ? c.onPrimary
                                            : c.primaryContrast,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        AppLocalizations.tr(label),
                                        style: TextStyle(
                                          color: selected
                                              ? c.onPrimary
                                              : c.textPrimary,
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
                          Icon(Icons.cloud_off_rounded,
                              size: 38, color: c.textMuted),
                          const SizedBox(height: 10),
                          Text(
                            AppLocalizations.tr('Unable to sync activity feed'),
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: c.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          SafiClayButton(
                            label: AppLocalizations.tr('Retry'),
                            onPressed: () =>
                                ref.invalidate(transactionsProvider),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else if (txAsync.isLoading && all.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: isDesktopAppViewport(context)
                      ? Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1040),
                            child: Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(28, 8, 28, 100),
                              child: SafiClayContainer(
                                radius: 26,
                                padding: const EdgeInsets.all(28),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 52,
                                      height: 52,
                                      decoration: BoxDecoration(
                                          color: c.secondarySurface,
                                          borderRadius:
                                              BorderRadius.circular(16)),
                                      child: Center(
                                          child: SizedBox(
                                              width: 22,
                                              height: 22,
                                              child: CircularProgressIndicator(
                                                  strokeWidth: 2.5,
                                                  color: c.primary))),
                                    ),
                                    const SizedBox(width: 18),
                                    Expanded(
                                        child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                          Text(
                                              context
                                                  .tr('Loading your activity'),
                                              style: TextStyle(
                                                  fontSize: 17,
                                                  fontWeight: FontWeight.w800,
                                                  color: c.textPrimary)),
                                          const SizedBox(height: 5),
                                          Text(
                                              context.tr(
                                                  'Your recent transfers, deposits and card activity will appear here.'),
                                              style: TextStyle(
                                                  color: c.textSecondary,
                                                  height: 1.4))
                                        ])),
                                    Icon(Icons.receipt_long_outlined,
                                        size: 32, color: c.primary),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        )
                      : Center(
                          child: CircularProgressIndicator(color: c.primary)),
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
                                ? AppLocalizations.tr('No Transactions Yet')
                                : AppLocalizations.tr(
                                    'No Matching Transactions'),
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                              color: c.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            all.isEmpty
                                ? AppLocalizations.tr(
                                    'Fund your wallet, send a transfer, or spend with your Virtual Visa Card to see live entries here.')
                                : AppLocalizations.tr(
                                    'Try clearing your search or category filter.'),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: c.textSecondary,
                              height: 1.45,
                            ),
                          ),
                          if (all.isNotEmpty && hasActiveFilter) ...[
                            const SizedBox(height: 16),
                            SafiClayButton(
                              label: AppLocalizations.tr('Clear Filters'),
                              isSecondary: true,
                              onPressed: _clearFilters,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                )
              else if (isDesktopAppViewport(context))
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(28, 0, 28, 36),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: dayGroups.map((group) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsetsDirectional.only(
                                    start: 4, bottom: 10),
                                child: Text(
                                  group.label.toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.7,
                                    color: c.textMuted,
                                  ),
                                ),
                              ),
                              DesktopResponsiveGrid(
                                columns: 2,
                                gap: 14,
                                children: group.items
                                    .map((tx) => _buildTransactionTile(tx))
                                    .toList(),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 124),
                  sliver: SliverList.separated(
                    itemCount: dayGroups.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 16),
                    itemBuilder: (_, idx) {
                      final group = dayGroups[idx];
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsetsDirectional.only(
                                start: 6, bottom: 8),
                            child: Row(
                              children: [
                                Text(
                                  group.label,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: c.textSecondary,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  '${group.items.length}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: c.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SafiClayContainer(
                            radius: 24,
                            padding: EdgeInsets.zero,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(24),
                              child: Column(
                                children: [
                                  for (int j = 0;
                                      j < group.items.length;
                                      j++) ...[
                                    _buildTransactionTile(group.items[j],
                                        grouped: true),
                                    if (j < group.items.length - 1)
                                      Divider(
                                        height: 1,
                                        indent: 72,
                                        color: c.divider,
                                      ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ],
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

class _TxDayGroup {
  final String label;
  final List<TransactionModel> items;

  const _TxDayGroup({required this.label, required this.items});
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
                style: TextStyle(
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
