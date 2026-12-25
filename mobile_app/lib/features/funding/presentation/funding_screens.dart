// ==============================================================================
// SCREENS 30-36: WALLET FUNDING, NETWORK SELECTION, QR ADDRESS, FEE BREAKDOWN & HISTORY
// File: lib/features/funding/presentation/funding_screens.dart
// ==============================================================================

import 'payment_drawer.dart';
import 'package:safipay_app/core/utils/payment_amount.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../app/constants/app_config.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/models.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/brand_logos.dart';
import '../../../shared/widgets/desktop_app_shell.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../shared/widgets/app_back_navigation_scope.dart';

/// Screen 30: Add Funds Method Selection (Claymorphic + .env & platform_settings synced)
class FundingMethodScreen extends ConsumerWidget {
  const FundingMethodScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(platformSettingsProvider).valueOrNull ??
        const PlatformSettingsModel();
    final r2Ready = AppConfig.backendApiBaseUrl.isNotEmpty;
    final cryptoFeeStr = settings.cryptoTopupFeePercent.toStringAsFixed(2);
    final vdFeeStr = settings.visaDirectFeePercent.toStringAsFixed(2);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(leading: const SafiBackButton(), 
        title: Text(AppLocalizations.tr('Add Funds')),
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
                            gradient: AppColors.primaryGradient,
                            borderRadius: BorderRadius.circular(15),
                            boxShadow: AppShadows.clayPrimaryButton,
                          ),
                          child: Icon(
                            Icons.add_card_rounded,
                            color: AppColors.onPrimary,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppLocalizations.tr('Fund SafiPay USD Wallet'),
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                AppLocalizations.tr('Instant double-entry settlement • 1:1 USD'),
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
                          label: AppLocalizations.tr('Ledger: Live'),
                          active: true,
                          icon: Icons.verified_user_outlined,
                        ),
                        _EnvPill(
                          label: AppLocalizations.tr('Card service: Server managed'),
                          active: true,
                          icon: Icons.bolt_rounded,
                        ),
                        _EnvPill(
                          label: AppLocalizations.tr(r2Ready
                              ? 'Secure Upload: Server Managed'
                              : 'Secure Upload: Unavailable'),
                          active: r2Ready,
                          icon: Icons.cloud_done_outlined,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              Text(
                AppLocalizations.tr('Express Wallets & Cards'),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                AppLocalizations.tr('Select an approved funding method. Fees update live from platform settings.'),
                style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),

              DesktopResponsiveGrid(
                columns: 2,
                gap: 12,
                children: [
                  if (defaultTargetPlatform == TargetPlatform.iOS ||
                      defaultTargetPlatform == TargetPlatform.macOS)
                    _FundingOptionCard(
                      icon: Icons.apple,
                      leadingBrand: BrandLogos.applePayBadge(),
                      title: AppLocalizations.tr('Apple Pay'),
                      subtitle: AppLocalizations.tr(
                          'Instant biometric checkout • 6% fee'),
                      onTap: () => openPaymentDrawer(
                        context,
                        crypto: true,
                        initialRail: PaymentRail.applePay,
                      ),
                    )
                  else
                    _FundingOptionCard(
                      icon: Icons.account_balance_wallet_outlined,
                      leadingBrand: BrandLogos.googlePayBadge(),
                      title: AppLocalizations.tr('Google Pay'),
                      subtitle: AppLocalizations.tr(
                          'Instant biometric checkout • 6% fee'),
                      onTap: () => openPaymentDrawer(
                        context,
                        crypto: true,
                        initialRail: PaymentRail.googlePay,
                      ),
                    ),
                  _FundingOptionCard(
                    icon: Icons.account_balance_wallet_rounded,
                    leadingBrand: BrandLogos.paypalBadge(),
                    title: AppLocalizations.tr('PayPal'),
                    subtitle: AppLocalizations.tr(
                        'Fast PayPal wallet checkout • 6% fee'),
                    onTap: () => openPaymentDrawer(
                      context,
                      crypto: true,
                      initialRail: PaymentRail.paypal,
                    ),
                  ),
                  _FundingOptionCard(
                    icon: Icons.credit_card_rounded,
                    leadingBrand: BrandLogos.bankCardDualBadge(),
                    title: AppLocalizations.tr('Credit / Debit Card'),
                    subtitle: AppLocalizations.tr(
                        'Scan, NFC tap or enter card details • 6% fee'),
                    onTap: () => openPaymentDrawer(
                      context,
                      crypto: true,
                      initialRail: PaymentRail.card,
                    ),
                  ),
                  _FundingOptionCard(
                    icon: Icons.token_rounded,
                    leadingBrand: BrandLogos.usdcBadge(),
                    title: AppLocalizations.tr('Buy USDC'),
                    subtitle: AppLocalizations.tr(
                        'Pay by card • Receive on Polygon'),
                    onTap: () => openPaymentDrawer(context, crypto: true),
                  ),
                ],
              ),
              const SizedBox(height: 22),

              Text(
                AppLocalizations.tr('Crypto & Direct Rails'),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),

              DesktopResponsiveGrid(
                columns: 2,
                gap: 12,
                children: [
                  _FundingOptionCard(
                    icon: Icons.currency_exchange_rounded,
                    leadingBrand: BrandLogos.usdtBadge(),
                    title: AppLocalizations.tr('USDT (Tether)'),
                    subtitle: AppLocalizations.localizeSystemMessage(
                        'Fund via TRC20, BEP20, or ERC20 • $cryptoFeeStr% fee'),
                    badge: AppLocalizations.tr('POPULAR'),
                    onTap: () => context.push('/funding/network?asset=USDT'),
                  ),
                  _FundingOptionCard(
                    icon: Icons.monetization_on_outlined,
                    leadingBrand: BrandLogos.usdcBadge(),
                    title: AppLocalizations.tr('USDC (USD Coin)'),
                    subtitle: AppLocalizations.localizeSystemMessage(
                        'Fund via TRC20, BEP20, or ERC20 • $cryptoFeeStr% fee'),
                    onTap: () => context.push('/funding/network?asset=USDC'),
                  ),
                  _FundingOptionCard(
                    icon: Icons.credit_score_rounded,
                    leadingBrand: BrandLogos.visaDirectBadge(),
                    title: AppLocalizations.tr('Visa Direct Inbound'),
                    subtitle: AppLocalizations.localizeSystemMessage(
                        'Receive push-to-card settlements • $vdFeeStr% fee'),
                    onTap: () => context.push('/visa-direct/receive'),
                  ),
                  _FundingOptionCard(
                    icon: Icons.qr_code_2_rounded,
                    leadingBrand: const SafiPayBrandMark(
                      size: 48,
                      showContainer: true,
                    ),
                    title: AppLocalizations.tr('Receive via @SafiTag'),
                    subtitle: AppLocalizations.tr(
                        'Instant zero-fee USD transfer from SafiPay contacts'),
                    badge: AppLocalizations.tr('0% FEE'),
                    onTap: () => context.push('/receive'),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              SafiClayButton(
                label: AppLocalizations.tr('View Deposit History'),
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
          Flexible(child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: active ? AppColors.success : AppColors.primaryDark,
            ),
          )),
        ],
      ),
    );
  }
}

class _FundingOptionCard extends StatelessWidget {
  final IconData icon;
  final Widget? leadingBrand;
  final String title;
  final String subtitle;
  final String? badge;
  final VoidCallback onTap;

  const _FundingOptionCard({
    required this.icon,
    this.leadingBrand,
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
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          leadingBrand ??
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
                Wrap(crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 15),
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
                  style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                      height: 1.35),
                ),
              ],
            ),
          ),
          Icon(AppLocalizations.chevronForward(context), color: AppColors.textMuted),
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
    final routeMeta = overview?.forAsset(upperAsset) ??
        StablecoinAssetModel.defaults(upperAsset);
    final settings = ref.watch(platformSettingsProvider).valueOrNull ??
        const PlatformSettingsModel();
    final feePct = settings.cryptoTopupFeePercent;
    final gross = parsePaymentAmount(_amountCtrl.text, decimals: 6) ?? 0.0;
    final safipayFee = gross * (feePct / 100);
    final netCredit = (gross - safipayFee).clamp(0.0, double.infinity);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(leading: const SafiBackButton(), title: Text('${AppLocalizations.tr('Deposit')} $upperAsset')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                AppLocalizations.tr('Dedicated Custodial Network'),
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                AppLocalizations.tr(upperAsset == 'USDT'
                    ? 'SafiPay supports USDT exclusively via TRON (TRC-20) to guarantee fast finality and zero cross-chain confusion.'
                    : 'SafiPay supports Circle Native USDC exclusively on Polygon PoS. Legacy bridged USDC.e is rejected.'),
                style: TextStyle(
                    fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),

              _NetworkTile(
                selected: true,
                name: AppLocalizations.tr(routeMeta.networkDisplayName),
                minDeposit: '\$${routeMeta.minDeposit} $upperAsset',
                confirmations:
                    '${routeMeta.requiredConfirmations} ${AppLocalizations.tr('confirmations')} • ${routeMeta.standard}',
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
                      '${AppLocalizations.tr('Verified Token Contract')} (${routeMeta.standard})',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 4),
                    SelectableText(
                      routeMeta.contractAddress,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryDark,
                      ),
                    ),
                    if (upperAsset == 'USDC') ...[
                      const SizedBox(height: 6),
                      Text(
                        AppLocalizations.tr('Warning: Send ONLY Circle Native USDC. Bridged USDC.e (0x2791...) is automatically blocked.'),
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
                    Text(
                      AppLocalizations.tr('Funding Fee Breakdown'),
                      style:
                          TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _amountCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: '${AppLocalizations.tr('Planned Deposit Amount')} ($upperAsset)',
                        prefixText: '\$ ',
                      ),
                    ),
                    const SizedBox(height: 16),
                    _FeeRow('Deposit Amount', AppFormatters.usd(gross)),
                    const SizedBox(height: 8),
                    _FeeRow('${AppLocalizations.tr('SafiPay Fee')} (${feePct.toStringAsFixed(2)}%)',
                        '-${AppFormatters.usd(safipayFee)}',
                        isNegative: true),
                    const SizedBox(height: 8),
                    _FeeRow('Conversion Rate', '1 $upperAsset = \$1.00 USD'),
                    const Divider(height: 22),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        Text(
                          AppLocalizations.tr('Final Credited Amount'),
                          style: TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 14),
                        ),
                        Text(
                          AppFormatters.usd(netCredit),
                          style: TextStyle(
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
                label: AppLocalizations.tr('Show Permanent Address'),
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
                Text(name,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 15)),
                const SizedBox(height: 2),
                Text(
                  '${AppLocalizations.tr('Min')}: $minDeposit • $confirmations',
                  style: TextStyle(
                      fontSize: 12, color: AppColors.textSecondary),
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
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.spaceBetween,
      children: [
        Text(AppLocalizations.tr(label),
            style:
                TextStyle(fontSize: 13, color: AppColors.textSecondary)),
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
    final assetInfo = overview?.forAsset(upperAsset) ??
        StablecoinAssetModel.defaults(upperAsset);
    final address = assetInfo.depositAddress;
    final isLoading = walletAsync.isLoading && overview == null;

    final addressCard = SafiClayContainer(
      radius: 28,
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          SafiStatusBadge(
            label:
                '$upperAsset • ${assetInfo.networkDisplayName.toUpperCase()}',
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
            Padding(
              padding: EdgeInsets.symmetric(vertical: 42),
              child: CircularProgressIndicator(color: AppColors.primary),
            ),
            Text(
              AppLocalizations.tr('Loading your permanent custodial deposit address...'),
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
              child: Icon(
                Icons.hourglass_top_rounded,
                color: AppColors.warning,
                size: 34,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              AppLocalizations.tr('Address Provisioning Pending'),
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
              style: TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 18),
            SafiClayButton(
              label: AppLocalizations.tr('Provision / Retry Address'),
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
                  border:
                      Border.all(color: AppColors.secondarySurface, width: 2),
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
              style: TextStyle(fontSize: 12, color: AppColors.textMuted),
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
                style: TextStyle(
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
                '${AppLocalizations.tr('Token Contract')}: ${assetInfo.contractAddress}',
                textAlign: TextAlign.center,
                style: TextStyle(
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
                  SnackBar(
                    content:
                        Text(AppLocalizations.tr('Permanent deposit address copied to clipboard')),
                    backgroundColor: AppColors.success,
                  ),
                );
              },
              icon: Icons.copy_rounded,
              label: AppLocalizations.tr('Copy Deposit Address'),
            ),
          ],
        ],
      ),
    );

    final pipelineColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
              Icon(Icons.warning_amber_rounded,
                  color: AppColors.warning, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  AppLocalizations.localizeSystemMessage(upperAsset == 'USDC'
                      ? 'Send ONLY Circle Native USDC on Polygon PoS (min \$${assetInfo.minDeposit}, ${assetInfo.requiredConfirmations} confirmations). Bridged USDC.e and other networks will not be credited.'
                      : 'Send ONLY USDT on TRON (${assetInfo.standard}, min \$${assetInfo.minDeposit}, ${assetInfo.requiredConfirmations} confirmations). Sending other tokens or networks may result in permanent loss.'),
                  style: TextStyle(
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
        SafiCardContainer(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppLocalizations.tr('Automatic Deposit Confirmation Pipeline'),
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
              ),
              const SizedBox(height: 14),
              const _PipelineStep(
                  '1. Detected & Pending',
                  'On-chain network detects transfer and verifies settlement.',
                  true),
              _PipelineStep(
                  '2. Finality (${assetInfo.requiredConfirmations} Blocks)',
                  'Waiting for irreversible blockchain confirmations.',
                  false),
              const _PipelineStep('3. Double-Entry Credit',
                  'Available USDT/USDC ledger credited atomically.', false),
              const _PipelineStep(
                  '4. Ready for Withdraw or Card',
                  'Use balance for external send or instant SafiPay Visa top-up.',
                  false),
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
          child: Text(AppLocalizations.tr('View Deposit History')),
        ),
      ],
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(leading: const SafiBackButton(), 
        title: Text('${AppLocalizations.tr('Deposit')} $upperAsset (${assetInfo.networkKey})'),
        actions: [
          IconButton(
            tooltip: AppLocalizations.tr('Refresh Address'),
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
            padding: EdgeInsets.all(isDesktopAppViewport(context) ? 28 : 20),
            child: DesktopResponsiveColumns(
              primaryFlex: 6,
              secondaryFlex: 6,
              columnGap: 24,
              mobileGap: 16,
              primary: addressCard,
              secondary: pipelineColumn,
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
                Text(AppLocalizations.localizeSystemMessage(title),
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 13)),
                Text(AppLocalizations.localizeSystemMessage(subtitle),
                    style: TextStyle(
                        fontSize: 11, color: AppColors.textSecondary)),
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
        .where(
            (d) => (d['status']?.toString().toUpperCase() ?? '') == 'COMPLETED')
        .fold<double>(
          0.0,
          (sum, d) =>
              sum + ((d['net_credited_usd'] as num?)?.toDouble() ?? 0.0),
        );

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(leading: const SafiBackButton(), title: Text(AppLocalizations.tr('Deposit History'))),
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
                          gradient: AppColors.primaryGradient,
                          borderRadius: BorderRadius.circular(15),
                          boxShadow: AppShadows.clayPrimaryButton,
                        ),
                        child: Icon(
                          Icons.south_west_rounded,
                          color: AppColors.onPrimary,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppLocalizations.tr('Total Credited Deposits'),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              AppFormatters.usd(completedSum),
                              style: TextStyle(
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
                        label: '${all.length} ${AppLocalizations.tr('TOTAL')}',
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
                      padding: const EdgeInsetsDirectional.only(end: 8),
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
                                ? AppColors.primaryGradient
                                : null,
                            color: selected ? null : AppColors.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: selected
                                  ? AppColors.primary.withValues(alpha: 0.45)
                                  : AppColors.border,
                            ),
                            boxShadow: selected
                                ? AppShadows.clayPrimaryButton
                                : AppShadows.claySurface,
                          ),
                          child: Text(
                            AppLocalizations.localizeStatus(f),
                            style: TextStyle(
                              color: selected
                                  ? AppColors.onPrimary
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
                    ? Center(
                        child:
                            CircularProgressIndicator(color: AppColors.primary),
                      )
                    : filtered.isEmpty
                        ? ListView(
                            children: [
                              SizedBox(height: 36),
                              SafiEmptyState(
                                illustration:
                                    SafiIllustrationType.emptyTransactions,
                                title: AppLocalizations.tr('No Deposits Found'),
                                subtitle:
                                    AppLocalizations.tr('Card funding and crypto deposits matching this filter will appear here.'),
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
                                            style: TextStyle(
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
                                          '${status.toUpperCase() == 'COMPLETED' ? '+' : ''}${AppFormatters.usd((d['net_credited_usd'] as num?) ?? 0)}',
                                          style: TextStyle(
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
