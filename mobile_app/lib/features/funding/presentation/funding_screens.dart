// ==============================================================================
// SCREENS 30-36: WALLET FUNDING, NETWORK SELECTION, QR ADDRESS, FEE BREAKDOWN & HISTORY
// File: lib/features/funding/presentation/funding_screens.dart
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../app/constants/app_config.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/models.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';

/// Screen 30: Add Funds Method Selection (Claymorphic + .env & platform_settings synced)
class FundingMethodScreen extends ConsumerWidget {
  const FundingMethodScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings =
        ref.watch(platformSettingsProvider).valueOrNull ??
            const PlatformSettingsModel();
    final hasEnv = dotenv.isInitialized;
    final ktapLive = hasEnv && !AppConfig.isKtapSimulationMode;
    final r2Ready = hasEnv && AppConfig.r2AccountId.isNotEmpty;
    final cryptoFeeStr = settings.cryptoTopupFeePercent.toStringAsFixed(2);
    final vdFeeStr = settings.visaDirectFeePercent.toStringAsFixed(2);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Add Funds'),
        actions: [
          IconButton(
            icon: const Icon(Icons.history_rounded),
            onPressed: () => context.push('/funding/history'),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Claymorphic Hero Intro Card
              SafiClayContainer(
                radius: 28,
                padding: const EdgeInsets.all(20),
                color: AppColors.surface,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF2EA08A), Color(0xFF1F7565)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(15),
                            boxShadow: AppShadows.clayPrimaryButton,
                          ),
                          child: const Icon(
                            Icons.add_card_rounded,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Fund SafiPay USD Wallet',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Instant double-entry settlement • 1:1 USD',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _EnvPill(
                          label: 'Ledger: Live',
                          active: true,
                          icon: Icons.verified_user_outlined,
                        ),
                        _EnvPill(
                          label: ktapLive ? 'Ktap: Production' : 'Ktap: Key Pending',
                          active: ktapLive,
                          icon: Icons.bolt_rounded,
                        ),
                        _EnvPill(
                          label: r2Ready ? 'R2 Vault: Ready' : 'R2: Standby',
                          active: r2Ready,
                          icon: Icons.cloud_done_outlined,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              const Text(
                'Choose Funding Rail',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              const Text(
                'Select an approved funding method. Fees update live from platform settings.',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 14),

              _FundingOptionCard(
                icon: Icons.currency_exchange_rounded,
                title: 'USDT (Tether)',
                subtitle: 'Fund via TRC20, BEP20, or ERC20 • $cryptoFeeStr% fee',
                badge: 'POPULAR',
                onTap: () => context.push('/funding/network?asset=USDT'),
              ),
              const SizedBox(height: 14),
              _FundingOptionCard(
                icon: Icons.monetization_on_outlined,
                title: 'USDC (USD Coin)',
                subtitle: 'Fund via TRC20, BEP20, or ERC20 • $cryptoFeeStr% fee',
                onTap: () => context.push('/funding/network?asset=USDC'),
              ),
              const SizedBox(height: 14),
              _FundingOptionCard(
                icon: Icons.credit_score_rounded,
                title: 'Visa Direct Inbound',
                subtitle: 'Receive push-to-card settlements • $vdFeeStr% fee',
                onTap: () => context.push('/visa-direct/receive'),
              ),
              const SizedBox(height: 14),
              _FundingOptionCard(
                icon: Icons.qr_code_2_rounded,
                title: 'Receive via @SafiTag',
                subtitle: 'Instant zero-fee USD transfer from SafiPay contacts',
                badge: '0% FEE',
                onTap: () => context.push('/receive'),
              ),
              const SizedBox(height: 20),

              SafiClayButton(
                label: 'View Deposit History',
                icon: Icons.receipt_long_rounded,
                isSecondary: true,
                onPressed: () => context.push('/funding/history'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EnvPill extends StatelessWidget {
  final String label;
  final bool active;
  final IconData icon;

  const _EnvPill({
    required this.label,
    required this.active,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: active ? AppColors.successSoft : AppColors.secondarySurface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 13,
            color: active ? AppColors.success : AppColors.primaryDark,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: active ? AppColors.success : AppColors.primaryDark,
            ),
          ),
        ],
      ),
    );
  }
}

class _FundingOptionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? badge;
  final VoidCallback onTap;

  const _FundingOptionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.badge,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SafiClayContainer(
      onTap: onTap,
      radius: 24,
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.secondarySurface,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: AppColors.primary, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      title,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                    ),
                    if (badge != null) ...[
                      const SizedBox(width: 8),
                      SafiStatusBadge(
                        label: badge!,
                        textColor: AppColors.primary,
                        bgColor: AppColors.secondarySurface,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.35),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
        ],
      ),
    );
  }
}

/// Screens 31 & 36: Crypto Network Selection & Fee Breakdown
class CryptoNetworkScreen extends ConsumerStatefulWidget {
  final String asset;

  const CryptoNetworkScreen({super.key, required this.asset});

  @override
  ConsumerState<CryptoNetworkScreen> createState() =>
      _CryptoNetworkScreenState();
}

class _CryptoNetworkScreenState extends ConsumerState<CryptoNetworkScreen> {
  final _amountCtrl = TextEditingController(text: '100');

  String get _fixedNetwork =>
      widget.asset.toUpperCase() == 'USDC' ? 'POLYGON' : 'TRON';

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final upperAsset = widget.asset.toUpperCase() == 'USDC' ? 'USDC' : 'USDT';
    final overview = ref.watch(stablecoinWalletProvider).valueOrNull;
    final routeMeta =
        overview?.forAsset(upperAsset) ?? StablecoinAssetModel.defaults(upperAsset);
    final settings =
        ref.watch(platformSettingsProvider).valueOrNull ?? const PlatformSettingsModel();
    final feePct = settings.cryptoTopupFeePercent;
    final gross = double.tryParse(_amountCtrl.text.trim()) ?? 0.0;
    final safipayFee = gross * (feePct / 100);
    final netCredit = (gross - safipayFee).clamp(0.0, double.infinity);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text('Deposit $upperAsset')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Dedicated Custodial Network',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                upperAsset == 'USDT'
                    ? 'SafiPay supports USDT exclusively via TRON (TRC-20) to guarantee fast finality and zero cross-chain confusion.'
                    : 'SafiPay supports Circle Native USDC exclusively on Polygon PoS. Legacy bridged USDC.e is rejected.',
                style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),

              _NetworkTile(
                selected: true,
                name: routeMeta.networkDisplayName,
                minDeposit: '\$${routeMeta.minDeposit} $upperAsset',
                confirmations:
                    '${routeMeta.requiredConfirmations} confirmations • ${routeMeta.standard}',
                onTap: () {},
              ),
              const SizedBox(height: 10),
              SafiClayContainer(
                radius: 20,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Verified Token Contract (${routeMeta.standard})',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 4),
                    SelectableText(
                      routeMeta.contractAddress,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryDark,
                      ),
                    ),
                    if (upperAsset == 'USDC') ...[
                      const SizedBox(height: 6),
                      const Text(
                        'Warning: Send ONLY Circle Native USDC. Bridged USDC.e (0x2791...) is automatically blocked.',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.warning,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 22),

              // Screen 36: Transparent Fee Breakdown Preview
              SafiClayContainer(
                radius: 26,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Funding Fee Breakdown',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _amountCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: 'Planned Deposit Amount ($upperAsset)',
                        prefixText: '\$ ',
                      ),
                    ),
                    const SizedBox(height: 16),
                    _FeeRow('Deposit Amount', AppFormatters.usd(gross)),
                    const SizedBox(height: 8),
                    _FeeRow('SafiPay Fee (${feePct.toStringAsFixed(2)}%)', '-${AppFormatters.usd(safipayFee)}', isNegative: true),
                    const SizedBox(height: 8),
                    _FeeRow('Conversion Rate', '1 $upperAsset = \$1.00 USD'),
                    const Divider(height: 22),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Final Credited Amount',
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                        ),
                        Text(
                          AppFormatters.usd(netCredit),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 17,
                            color: AppColors.primary,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              SafiClayButton(
                label: 'Show Permanent Address',
                icon: Icons.qr_code_2_rounded,
                onPressed: () => context.push(
                  '/funding/address?asset=$upperAsset&network=$_fixedNetwork',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NetworkTile extends StatelessWidget {
  final bool selected;
  final String name;
  final String minDeposit;
  final String confirmations;
  final VoidCallback onTap;

  const _NetworkTile({
    required this.selected,
    required this.name,
    required this.minDeposit,
    required this.confirmations,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SafiClayContainer(
      onTap: onTap,
      radius: 22,
      color: selected ? AppColors.secondarySurface : AppColors.surface,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Icon(
            selected ? Icons.radio_button_checked : Icons.radio_button_off,
            color: selected ? AppColors.primary : AppColors.textMuted,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                const SizedBox(height: 2),
                Text(
                  'Min: $minDeposit • $confirmations',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FeeRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isNegative;

  const _FeeRow(this.label, this.value, {this.isNegative = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: isNegative ? AppColors.error : AppColors.textPrimary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

/// Screens 32, 33 & 34: Deposit Address, QR Code, Instructions & Live Status Timeline
class DepositAddressScreen extends ConsumerWidget {
  final String asset;
  final String network;

  const DepositAddressScreen({
    super.key,
    required this.asset,
    required this.network,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final upperAsset = asset.toUpperCase() == 'USDC' ? 'USDC' : 'USDT';
    final walletAsync = ref.watch(stablecoinWalletProvider);
    final overview = walletAsync.valueOrNull;
    final assetInfo =
        overview?.forAsset(upperAsset) ?? StablecoinAssetModel.defaults(upperAsset);
    final address = assetInfo.depositAddress;
    final isLoading = walletAsync.isLoading && overview == null;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('$upperAsset (${assetInfo.networkKey}) Deposit'),
        actions: [
          IconButton(
            tooltip: 'Refresh Address',
            onPressed: () => ref.invalidate(stablecoinWalletProvider),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async {
            ref.invalidate(stablecoinWalletProvider);
            await ref.read(stablecoinWalletProvider.future);
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SafiClayContainer(
                  radius: 28,
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      SafiStatusBadge(
                        label: '$upperAsset • ${assetInfo.networkDisplayName.toUpperCase()}',
                        textColor: AppColors.primary,
                        bgColor: AppColors.secondarySurface,
                      ),
                      const SizedBox(height: 10),
                      if (overview != null)
                        Text(
                          overview.environment == 'mainnet'
                              ? 'Production Permanent Address • ${assetInfo.standard}'
                              : 'Testnet Verification Mode • ${assetInfo.standard}',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: overview.environment == 'mainnet'
                                ? AppColors.success
                                : AppColors.warning,
                          ),
                        ),
                      const SizedBox(height: 18),
                      if (isLoading) ...[
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 42),
                          child: CircularProgressIndicator(color: AppColors.primary),
                        ),
                        const Text(
                          'Loading your permanent custodial deposit address...',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                        ),
                      ] else if (address == null || address.isEmpty) ...[
                        Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            color: AppColors.warningSoft,
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: const Icon(
                            Icons.hourglass_top_rounded,
                            color: AppColors.warning,
                            size: 34,
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Address Provisioning Pending',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          overview?.provisioningNote?.isNotEmpty == true
                              ? overview!.provisioningNote!
                              : 'Your dedicated MPC deposit address is waiting to be provisioned by SafiPay Treasury Engine. Never send funds until a verified permanent address appears below.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 18),
                        SafiClayButton(
                          label: 'Provision / Retry Address',
                          icon: Icons.sync_rounded,
                          onPressed: () => ref.invalidate(stablecoinWalletProvider),
                        ),
                      ] else ...[
                        SafiFloatingMotion(
                          distance: 4,
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.white,
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(color: AppColors.secondarySurface, width: 2),
                              boxShadow: AppShadows.claySurface,
                            ),
                            child: QrImageView(
                              data: address,
                              size: 184,
                              backgroundColor: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          'Permanent Personal $upperAsset Address',
                          style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: SelectableText(
                            address,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            color: AppColors.secondarySurface,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'Token Contract: ${assetInfo.contractAddress}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        SafiClayButton(
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: address));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Permanent deposit address copied to clipboard'),
                                backgroundColor: AppColors.success,
                              ),
                            );
                          },
                          icon: Icons.copy_rounded,
                          label: 'Copy Deposit Address',
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Warning Banner
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.warningSoft,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.warning.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.warning_amber_rounded, color: AppColors.warning, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          upperAsset == 'USDC'
                              ? 'Send ONLY Circle Native USDC on Polygon PoS (min \$${assetInfo.minDeposit}, ${assetInfo.requiredConfirmations} confirmations). Bridged USDC.e and other networks will not be credited.'
                              : 'Send ONLY USDT on TRON (${assetInfo.standard}, min \$${assetInfo.minDeposit}, ${assetInfo.requiredConfirmations} confirmations). Sending other tokens or networks may result in permanent loss.',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textPrimary,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Screen 33: Deposit Processing Pipeline Status
                SafiCardContainer(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Automatic Deposit Confirmation Pipeline',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                      ),
                      const SizedBox(height: 14),
                      const _PipelineStep('1. Detected & Pending', 'Tatum webhook detects transfer and verifies on-chain.', true),
                      _PipelineStep('2. Finality (${assetInfo.requiredConfirmations} Blocks)', 'Waiting for irreversible blockchain confirmations.', false),
                      const _PipelineStep('3. Double-Entry Credit', 'Available USDT/USDC ledger credited atomically.', false),
                      const _PipelineStep('4. Ready for Withdraw or Card', 'Use balance for external send or instant KTAP Visa top-up.', false),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                OutlinedButton(
                  onPressed: () {
                    ref.invalidate(depositsProvider);
                    ref.invalidate(stablecoinWalletProvider);
                    context.push('/funding/history');
                  },
                  child: const Text('View Deposit History'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PipelineStep extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool active;

  const _PipelineStep(this.title, this.subtitle, this.active);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            active ? Icons.radio_button_checked : Icons.circle_outlined,
            size: 16,
            color: active ? AppColors.primary : AppColors.textMuted,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                Text(subtitle, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Screen 35: Deposit History with Status Filters (Claymorphic)
class DepositHistoryScreen extends ConsumerStatefulWidget {
  const DepositHistoryScreen({super.key});

  @override
  ConsumerState<DepositHistoryScreen> createState() =>
      _DepositHistoryScreenState();
}

class _DepositHistoryScreenState extends ConsumerState<DepositHistoryScreen> {
  String _filter = 'ALL';

  @override
  Widget build(BuildContext context) {
    final depositsAsync = ref.watch(depositsProvider);
    final all = depositsAsync.valueOrNull ?? [];
    final filtered = _filter == 'ALL'
        ? all
        : all
            .where(
              (d) => (d['status']?.toString().toUpperCase() ?? '') == _filter,
            )
            .toList();

    final completedSum = all
        .where((d) => (d['status']?.toString().toUpperCase() ?? '') == 'COMPLETED')
        .fold<double>(
          0.0,
          (sum, d) => sum + ((d['net_credited_usd'] as num?)?.toDouble() ?? 0.0),
        );

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Deposit History')),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async {
            ref.invalidate(depositsProvider);
            await ref.read(depositsProvider.future);
          },
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                child: SafiClayContainer(
                  radius: 26,
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF2EA08A), Color(0xFF173C37)],
                          ),
                          borderRadius: BorderRadius.circular(15),
                          boxShadow: AppShadows.clayPrimaryButton,
                        ),
                        child: const Icon(
                          Icons.south_west_rounded,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Total Credited Deposits',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              AppFormatters.usd(completedSum),
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                color: AppColors.primaryDark,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ),
                      SafiStatusBadge(
                        label: '${all.length} TOTAL',
                        textColor: AppColors.primaryDark,
                        bgColor: AppColors.secondarySurface,
                      ),
                    ],
                  ),
                ),
              ),

              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                child: Row(
                  children: ['ALL', 'PENDING', 'COMPLETED', 'FAILED'].map((f) {
                    final selected = f == _filter;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: GestureDetector(
                        onTap: () => setState(() => _filter = f),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 170),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 15,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            gradient: selected
                                ? const LinearGradient(
                                    colors: [
                                      Color(0xFF2EA08A),
                                      Color(0xFF173C37),
                                    ],
                                  )
                                : null,
                            color: selected ? null : AppColors.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: selected
                                  ? Colors.white.withValues(alpha: 0.35)
                                  : Colors.white.withValues(alpha: 0.92),
                            ),
                            boxShadow: selected
                                ? AppShadows.clayPrimaryButton
                                : AppShadows.claySurface,
                          ),
                          child: Text(
                            f,
                            style: TextStyle(
                              color: selected
                                  ? Colors.white
                                  : AppColors.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),

              Expanded(
                child: depositsAsync.isLoading
                    ? const Center(
                        child:
                            CircularProgressIndicator(color: AppColors.primary),
                      )
                    : filtered.isEmpty
                        ? ListView(
                            children: const [
                              SizedBox(height: 36),
                              SafiEmptyState(
                                illustration:
                                    SafiIllustrationType.emptyTransactions,
                                title: 'No Deposits Found',
                                subtitle:
                                    'On-chain USDT / USDC deposits matching this filter will appear automatically once detected.',
                              ),
                            ],
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 12),
                            itemBuilder: (_, i) {
                              final d = filtered[i];
                              final status =
                                  d['status']?.toString() ?? 'PENDING';
                              final isCompleted =
                                  status.toUpperCase() == 'COMPLETED';
                              return SafiClayContainer(
                                radius: 22,
                                padding: const EdgeInsets.all(16),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: isCompleted
                                            ? AppColors.successSoft
                                            : AppColors.warningSoft,
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: Icon(
                                        Icons.currency_exchange_rounded,
                                        color: isCompleted
                                            ? AppColors.success
                                            : AppColors.warning,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${d['asset_code'] ?? 'USDT'} • ${d['network'] ?? 'TRC20'}',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 14.5,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            AppFormatters.shortDate(
                                              d['created_at']?.toString(),
                                            ),
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          '+${AppFormatters.usd((d['net_credited_usd'] as num?) ?? 0)}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 15,
                                            color: AppColors.success,
                                            fontFeatures: [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        SafiStatusBadge.fromStatus(status),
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
