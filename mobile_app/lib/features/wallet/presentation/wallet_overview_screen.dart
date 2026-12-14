// ==============================================================================
// SCREEN 29: WALLET OVERVIEW
// File: lib/features/wallet/presentation/wallet_overview_screen.dart
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/models.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/safipay_components.dart';

class WalletOverviewScreen extends ConsumerWidget {
  const WalletOverviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wallet = ref.watch(walletSummaryProvider).valueOrNull ?? const WalletSummary();
    final deposits = ref.watch(depositsProvider).valueOrNull ?? [];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Wallet Overview')),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async => refreshAllFinancialData(ref),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SafiCardContainer(
                  radius: AppSpacing.radiusHero,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Total Wallet Value',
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
                              label: 'Available',
                              value: AppFormatters.usd(wallet.usdAvailable),
                            ),
                          ),
                          Expanded(
                            child: _BalanceMeta(
                              label: 'Pending',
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
                              label: const Text('Add Funds'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => context.push('/transfers'),
                              icon: const Icon(Icons.send_rounded, size: 18),
                              label: const Text('Send'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                const Text(
                  'Supported Assets',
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
                const SizedBox(height: 24),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Recent Funding',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                    TextButton(
                      onPressed: () => context.push('/funding/history'),
                      child: const Text(
                        'History',
                        style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                if (deposits.isEmpty)
                  const SafiCardContainer(
                    child: Text(
                      'No deposits recorded yet.',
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
                                      style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                    ),
                                  ],
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      '+${AppFormatters.usd((d['net_credited_usd'] as num?) ?? 0)}',
                                      style: const TextStyle(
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
        Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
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
                Text(name, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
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
