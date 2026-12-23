// ==============================================================================
// SCREEN 29: WALLET OVERVIEW
// File: lib/features/wallet/presentation/wallet_overview_screen.dart
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/api/supabase_service.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/models.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/desktop_app_shell.dart';
import '../../../shared/widgets/safipay_components.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../shared/widgets/app_back_navigation_scope.dart';

class WalletOverviewScreen extends ConsumerWidget {
  const WalletOverviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wallet = ref.watch(walletSummaryProvider).valueOrNull ?? const WalletSummary();
    final deposits = ref.watch(depositsProvider).valueOrNull ?? [];

    final isDesktop = isDesktopAppViewport(context);

    final leftColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SafiCardContainer(
          radius: AppSpacing.radiusHero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppLocalizations.tr('Total Wallet Value'),
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Text(
                AppFormatters.usd(wallet.totalUsdValue),
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _BalanceMeta(
                      label: AppLocalizations.tr('Available'),
                      value: AppFormatters.usd(wallet.usdAvailable),
                    ),
                  ),
                  Expanded(
                    child: _BalanceMeta(
                      label: AppLocalizations.tr('Pending'),
                      value: AppFormatters.usd(wallet.pendingBalance),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => context.push('/funding'),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(AppLocalizations.tr('Add Funds')),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => context.push('/transfers'),
                      icon: const Icon(Icons.send_rounded, size: 18),
                      label: Text(AppLocalizations.tr('Send')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        Text(
          AppLocalizations.tr('Supported Assets'),
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        _AssetRowCard(
          symbol: 'USD',
          name: 'US Dollar Wallet',
          balance: AppFormatters.usd(wallet.usdAvailable),
          icon: Icons.attach_money_rounded,
        ),
        const SizedBox(height: 10),
        _AssetRowCard(
          symbol: 'USDT',
          name: 'Tether USD',
          balance: '${wallet.usdtAvailable.toStringAsFixed(2)} USDT',
          icon: Icons.currency_exchange_rounded,
        ),
        const SizedBox(height: 10),
        _AssetRowCard(
          symbol: 'USDC',
          name: 'USD Coin',
          balance: '${wallet.usdcAvailable.toStringAsFixed(2)} USDC',
          icon: Icons.monetization_on_outlined,
        ),
      ],
    );

    final rightColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CustodialStablecoinSection(),
        const SizedBox(height: 22),

        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Text(
              AppLocalizations.tr('Recent Funding'),
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            TextButton(
              onPressed: () => context.push('/funding/history'),
              child: Text(
                AppLocalizations.tr('History'),
                style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        if (deposits.isEmpty)
          SafiCardContainer(
            child: Text(
              AppLocalizations.tr('No deposits recorded yet.'),
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
          )
        else
          ...deposits.take(4).map(
                (d) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: SafiCardContainer(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${d['asset_code']} (${d['network']})',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            Text(
                              AppFormatters.shortDate(d['created_at']?.toString()),
                              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '+${AppFormatters.usd((d['net_credited_usd'] as num?) ?? 0)}',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: AppColors.success,
                              ),
                            ),
                            const SizedBox(height: 3),
                            SafiStatusBadge.fromStatus(d['status']?.toString() ?? 'PENDING'),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
      ],
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(leading: const SafiBackButton(), title: Text(AppLocalizations.tr('Wallet Overview'))),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async => refreshAllFinancialData(ref),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.all(isDesktop ? 28 : 20),
            child: isDesktop
                ? DesktopResponsiveColumns(
                    primaryFlex: 6,
                    secondaryFlex: 6,
                    columnGap: 24,
                    primary: leftColumn,
                    secondary: rightColumn,
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      leftColumn,
                      const SizedBox(height: 18),
                      rightColumn,
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _BalanceMeta extends StatelessWidget {
  final String label;
  final String value;

  const _BalanceMeta({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _AssetRowCard extends StatelessWidget {
  final String symbol;
  final String name;
  final String balance;
  final IconData icon;

  const _AssetRowCard({
    required this.symbol,
    required this.name,
    required this.balance,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return SafiCardContainer(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.secondarySurface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: AppColors.primary),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(symbol, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                Text(name, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              ],
            ),
          ),
          Text(
            balance,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _CustodialStablecoinSection extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stableAsync = ref.watch(stablecoinWalletProvider);
    final stable = stableAsync.valueOrNull ??
        StablecoinWalletOverviewModel.pendingFallback();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                AppLocalizations.tr('Custodial Stablecoin Vault'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(width: 8),
            TextButton.icon(
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              ),
              onPressed: () => _openKtapStablecoinBridge(context, ref, stable),
              icon: const Icon(Icons.credit_card_rounded, size: 16),
              label: Text(AppLocalizations.tr('Fund Visa')),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _StablecoinVaultTile(
          asset: stable.usdt,
          accentColor: const Color(0xFF10B981),
          onDeposit: () => context.push('/funding/address?asset=USDT&network=TRON'),
          onWithdraw: () => context.push('/transfers?tab=crypto'),
        ),
        const SizedBox(height: 10),
        _StablecoinVaultTile(
          asset: stable.usdc,
          accentColor: const Color(0xFF2563EB),
          onDeposit: () => context.push('/funding/address?asset=USDC&network=POLYGON'),
          onWithdraw: () => context.push('/transfers?tab=crypto'),
        ),
      ],
    );
  }

  Future<void> _openKtapStablecoinBridge(
    BuildContext context,
    WidgetRef ref,
    StablecoinWalletOverviewModel overview,
  ) async {
    String selectedAsset = 'USDT';
    final amtCtrl = TextEditingController(text: '25.00');
    bool submitting = false;
    String? errMsg;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final info = overview.forAsset(selectedAsset);
          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              MediaQuery.viewInsetsOf(ctx).bottom +
                  MediaQuery.viewPaddingOf(ctx).bottom +
                  24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  AppLocalizations.tr('Convert & Fund Visa Card'),
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(
                  'Transfer available $selectedAsset to your virtual Visa card via backend treasury float.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 14),
                Row(
                  children: ['USDT', 'USDC'].map((sym) {
                    final active = selectedAsset == sym;
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsetsDirectional.only(end: sym == 'USDT' ? 8 : 0),
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            backgroundColor: active
                                ? AppColors.secondarySurface
                                : Colors.transparent,
                            side: BorderSide(
                              color: active ? AppColors.primary : AppColors.border,
                            ),
                          ),
                          onPressed: () => setModalState(() => selectedAsset = sym),
                          child: Text(
                            '$sym (${overview.forAsset(sym).availableBalance})',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: amtCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText:
                        '${AppLocalizations.tr('Amount')} ($selectedAsset • ${AppLocalizations.tr('Available')}: ${info.availableBalance})',
                    prefixText: '\$ ',
                  ),
                ),
                if (errMsg != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    errMsg!,
                    style: TextStyle(fontSize: 12, color: AppColors.error),
                  ),
                ],
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: submitting
                      ? null
                      : () async {
                          setModalState(() {
                            submitting = true;
                            errMsg = null;
                          });
                          try {
                            await SupabaseService().fundKtapCardFromStablecoin(
                              sourceAsset: selectedAsset,
                              sourceAmount: amtCtrl.text.trim(),
                            );
                            refreshAllFinancialData(ref);
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(AppLocalizations.tr('Visa card funded from stablecoin balance.')),
                                  backgroundColor: AppColors.success,
                                ),
                              );
                            }
                          } catch (e) {
                            setModalState(() {
                              submitting = false;
                              errMsg = AppException.readable(e);
                            });
                          }
                        },
                  child: Text(AppLocalizations.tr(
                      submitting ? 'Converting & Loading...' : 'Fund Visa Card Now')),
                ),
              ],
            ),
          );
        },
      ),
    );
    amtCtrl.dispose();
  }
}

class _StablecoinVaultTile extends StatelessWidget {
  final StablecoinAssetModel asset;
  final Color accentColor;
  final VoidCallback onDeposit;
  final VoidCallback onWithdraw;

  const _StablecoinVaultTile({
    required this.asset,
    required this.accentColor,
    required this.onDeposit,
    required this.onWithdraw,
  });

  @override
  Widget build(BuildContext context) {
    return SafiCardContainer(
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Text(
                    asset.symbol,
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 11,
                      color: accentColor,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${asset.symbol} • ${asset.networkDisplayName}',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                    ),
                    Text(
                      'Pending: ${asset.pendingBalance} • Reserved: ${asset.reservedBalance}',
                      style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    asset.availableBalance,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 15,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    asset.hasPermanentAddress ? asset.standard : 'Pending MPC',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: asset.hasPermanentAddress
                          ? AppColors.success
                          : AppColors.warning,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onDeposit,
                  icon: const Icon(Icons.qr_code_rounded, size: 16),
                  label: Text(AppLocalizations.tr('Deposit')),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onWithdraw,
                  icon: const Icon(Icons.north_east_rounded, size: 16),
                  label: Text(AppLocalizations.tr('Withdraw')),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
