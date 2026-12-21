// ==============================================================================
// CARD DIRECT CRYPTO DEPOSIT SCREEN (KTAP 6-NETWORK CARD FUNDING)
// File: lib/features/cards/presentation/card_crypto_deposit_screen.dart
// Note: Separate from Personal Crypto Vault (Tatum MPC Wallets).
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/api/supabase_service.dart';
import '../../../core/errors/app_exception.dart';
import '../../../shared/models/models.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/safipay_components.dart';

import '../../../app/localization/app_localizations.dart';
class CardCryptoDepositScreen extends ConsumerStatefulWidget {
  final VirtualCardModel card;

  const CardCryptoDepositScreen({
    super.key,
    required this.card,
  });

  @override
  ConsumerState<CardCryptoDepositScreen> createState() =>
      _CardCryptoDepositScreenState();
}

class _CardCryptoDepositScreenState extends ConsumerState<CardCryptoDepositScreen> {
  bool _loading = true;
  bool _syncingBalance = false;
  String? _error;
  List<Map<String, dynamic>> _addresses = [];
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _loadAddresses();
  }

  Future<void> _loadAddresses({bool syncBalance = false}) async {
    setState(() {
      if (syncBalance) {
        _syncingBalance = true;
      } else {
        _loading = true;
      }
      _error = null;
    });
    try {
      final service = SupabaseService();
      final list = await service.getCardDirectDepositAddresses(widget.card.id);
      if (syncBalance) {
        await service.syncCardWithProvider(widget.card.id, force: true);
        refreshAllFinancialData(ref);
      }
      if (!mounted) return;
      setState(() {
        _addresses = list;
        if (_selectedIndex >= _addresses.length) _selectedIndex = 0;
        _loading = false;
        _syncingBalance = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = AppException.readable(e);
        _loading = false;
        _syncingBalance = false;
      });
    }
  }

  Color _networkColor(String network) {
    switch (network.toUpperCase()) {
      case 'POLYGON':
        return const Color(0xFF7B3FE4);
      case 'BNB':
        return const Color(0xFFF0B90B);
      case 'BASE':
        return const Color(0xFF0052FF);
      case 'SOLANA':
        return const Color(0xFF14F195);
      case 'TRON':
        return const Color(0xFFFF060A);
      case 'STELLAR':
        return const Color(0xFF0F172A);
      default:
        return AppColors.primary;
    }
  }

  IconData _networkIcon(String network) {
    switch (network.toUpperCase()) {
      case 'POLYGON':
        return Icons.hexagon_outlined;
      case 'BNB':
        return Icons.diamond_outlined;
      case 'BASE':
        return Icons.circle_outlined;
      case 'SOLANA':
        return Icons.bolt_rounded;
      case 'TRON':
        return Icons.change_history_rounded;
      case 'STELLAR':
        return Icons.auto_awesome_outlined;
      default:
        return Icons.account_balance_wallet_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected =
        _addresses.isNotEmpty ? _addresses[_selectedIndex] : null;
    final network = selected?['network']?.toString() ?? '';
    final name = selected?['name']?.toString() ?? network;
    final status = selected?['status']?.toString().toLowerCase() ?? 'ready';
    final address = selected?['address']?.toString() ?? '';
    final assets = (selected?['accepted_assets'] as List<dynamic>? ?? [])
        .map((e) => e.toString())
        .toList();
    final minDeposit = selected?['min_deposit_usd'] ?? 1;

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
          '${AppLocalizations.tr('Deposit')} •••• ${widget.card.last4}',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        actions: [
          IconButton(
            tooltip: AppLocalizations.tr('Refresh Networks'),
            icon: Icon(Icons.refresh_rounded, color: AppColors.primary),
            onPressed: (_loading || _syncingBalance)
                ? null
                : () => _loadAddresses(syncBalance: true),
          ),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SafiErrorBanner(message: _error!),
                          const SizedBox(height: 16),
                          SafiClayButton(
                            label: AppLocalizations.tr('Retry'),
                            onPressed: _loadAddresses,
                          ),
                        ],
                      ),
                    ),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 500),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Distinct Card-Only Banner
                            SafiClayContainer(
                              color: AppColors.secondarySurface,
                              borderColor:
                                  AppColors.primary.withValues(alpha: 0.25),
                              radius: 20,
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      color: AppColors.primary
                                          .withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      Icons.credit_card_rounded,
                                      color: AppColors.primary,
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
                                          AppLocalizations.localizeSystemMessage(
                                              'Direct Deposit to Visa •••• ${widget.card.last4}'),
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.primaryDark,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          AppLocalizations.tr('Crypto sent here loads directly onto this Visa card. It is separate from your Personal Crypto Vault (Tatum).'),
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textSecondary,
                                            height: 1.35,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),

                            Text(
                              AppLocalizations.tr('Select Network'),
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 10),

                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: List.generate(_addresses.length, (i) {
                                final item = _addresses[i];
                                final net = item['network']?.toString() ?? '';
                                final label = item['name']?.toString() ?? net;
                                final isSelected = i == _selectedIndex;
                                final accent = _networkColor(net);
                                return GestureDetector(
                                  onTap: () =>
                                      setState(() => _selectedIndex = i),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 160),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 10),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? AppColors.primaryDark
                                          : AppColors.surface,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: isSelected
                                            ? AppColors.primaryDark
                                            : AppColors.border,
                                      ),
                                      boxShadow: isSelected
                                          ? AppShadows.claySurface
                                          : null,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          _networkIcon(net),
                                          size: 16,
                                          color: isSelected
                                              ? Colors.white
                                              : accent,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          label,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w800,
                                            color: isSelected
                                                ? Colors.white
                                                : AppColors.textPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }),
                            ),
                            const SizedBox(height: 18),

                            if (selected != null)
                              SafiClayContainer(
                                radius: 26,
                                padding: const EdgeInsets.all(20),
                                child: Column(
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Row(
                                          children: [
                                            Icon(_networkIcon(network),
                                                color: _networkColor(network),
                                                size: 20),
                                            const SizedBox(width: 8),
                                            Text(
                                              name,
                                              style: TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w900,
                                                color: AppColors.textPrimary,
                                              ),
                                            ),
                                          ],
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 10, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: status == 'ready'
                                                ? AppColors.successSoft
                                                : AppColors.warningSoft,
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          child: Text(
                                            status == 'ready'
                                                ? 'READY'
                                                : status.toUpperCase(),
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w800,
                                              color: status == 'ready'
                                                  ? AppColors.success
                                                  : AppColors.warning,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 14),

                                    // Accepted Assets & Min Deposit
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      alignment: WrapAlignment.center,
                                      children: [
                                        ...assets.map(
                                          (a) => Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 10, vertical: 5),
                                            decoration: BoxDecoration(
                                              color: AppColors.secondarySurface,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: Text(
                                              a,
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w800,
                                                color: AppColors.primaryDark,
                                              ),
                                            ),
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 10, vertical: 5),
                                          decoration: BoxDecoration(
                                            color: AppColors.warningSoft,
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          child: Text(
                                            'Min \$$minDeposit',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w800,
                                              color: AppColors.warning,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 18),

                                    if (address.isNotEmpty) ...[
                                      Container(
                                        padding: const EdgeInsets.all(14),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius:
                                              BorderRadius.circular(20),
                                          border: Border.all(
                                              color: AppColors.border),
                                        ),
                                        child: QrImageView(
                                          data: address,
                                          version: QrVersions.auto,
                                          size: 185,
                                          eyeStyle: const QrEyeStyle(
                                            eyeShape: QrEyeShape.square,
                                            color: Color(0xFF0A2E2A),
                                          ),
                                          dataModuleStyle:
                                              const QrDataModuleStyle(
                                            dataModuleShape:
                                                QrDataModuleShape.square,
                                            color: Color(0xFF0A0F14),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: AppColors.background,
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          border: Border.all(
                                              color: AppColors.border),
                                        ),
                                        child: SelectableText(
                                          address,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.textPrimary,
                                            fontFeatures: [
                                              FontFeature.tabularFigures()
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 14),
                                      SafiClayButton(
                                        label: '${AppLocalizations.tr('Copy')} $name ${AppLocalizations.tr('Address')}',
                                        icon: Icons.copy_rounded,
                                        onPressed: () {
                                          Clipboard.setData(
                                              ClipboardData(text: address));
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                  '$name ${AppLocalizations.tr('card deposit address copied')}'),
                                              backgroundColor:
                                                  AppColors.success,
                                            ),
                                          );
                                        },
                                      ),
                                    ] else
                                      Padding(
                                        padding:
                                            EdgeInsets.symmetric(vertical: 20),
                                        child: Text(
                                          AppLocalizations.tr('This network address is still provisioning. Tap Refresh in a moment.'),
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            const SizedBox(height: 14),
                            SafiClayContainer(
                              color: AppColors.warningSoft,
                              borderColor:
                                  AppColors.warning.withValues(alpha: 0.35),
                              radius: 18,
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.warning_amber_rounded,
                                    color: AppColors.warning,
                                    size: 19,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      AppLocalizations.localizeSystemMessage(
                                          'Important: Send only ${assets.isEmpty ? 'listed assets' : assets.join(' or ')} on $name, and at least \$$minDeposit. Other tokens or networks cannot be credited or recovered.'),
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textPrimary,
                                        height: 1.4,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            SafiClayButton(
                              label: AppLocalizations.tr(
                                  _syncingBalance ? 'Syncing...' : 'Sync Card Balance & Deposits'),
                              icon: Icons.sync_rounded,
                              isSecondary: true,
                              isLoading: _syncingBalance,
                              onPressed: (_loading || _syncingBalance)
                                  ? null
                                  : () async {
                                      await _loadAddresses(syncBalance: true);
                                      if (!context.mounted) return;
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text(AppLocalizations.tr(
                                              'Balance & deposits synced with card network.')),
                                          backgroundColor: AppColors.success,
                                        ),
                                      );
                                    },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
      ),
    );
  }
}
