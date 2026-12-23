// ==============================================================================
// SCREENS 54-60: INTERNAL P2P TRANSFERS (SEARCH, CONFIRM, REVIEW, SECURITY, RECEIPT, HISTORY)
// File: lib/features/transfers/presentation/transfer_screens.dart
// ==============================================================================

import 'dart:math' show Random;
import 'package:safipay_app/core/utils/payment_amount.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/constants/app_config.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/api/supabase_service.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/security/app_security.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/validators/app_validators.dart';
import '../../../shared/models/models.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/country_picker.dart';
import '../../../shared/widgets/desktop_app_shell.dart';
import '../../../shared/widgets/qr_scanner_sheet.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../shared/widgets/app_back_navigation_scope.dart';

/// Screens 54, 55 & 56: Send to SafiPay User + Deep Link `/pay` Checkout + In-Place Visa Card Tab
class SendToSafiUserScreen extends ConsumerStatefulWidget {
  final String? initialTag;
  final String? initialAmount;
  final String? initialNote;
  final String? initialTab;
  final String? requestId;
  final bool openedFromPayLink;

  const SendToSafiUserScreen({
    super.key,
    this.initialTag,
    this.initialAmount,
    this.initialNote,
    this.initialTab,
    this.requestId,
    this.openedFromPayLink = false,
  });

  @override
  ConsumerState<SendToSafiUserScreen> createState() =>
      _SendToSafiUserScreenState();
}

class _SendToSafiUserScreenState extends ConsumerState<SendToSafiUserScreen> {
  // 0 = SafiPay P2P, 1 = Send Crypto, 2 = To Visa Card (Visa Direct)
  int _activeTab = 0;

  // P2P controllers
  final _recipientCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  Map<String, dynamic>? _foundRecipient;
  bool _searching = false;
  int _lookupVersion = 0;
  String? _verifiedQuery;

  void _invalidateRecipient() {
    _lookupVersion++;
    _verifiedQuery = null;
    _foundRecipient = null;
    _searching = false;
    _error = null;
  }
  String? _error;

  // Crypto Send controllers
  final _cryptoFormKey = GlobalKey<FormState>();
  final _cryptoAddrCtrl = TextEditingController();
  final _cryptoAmountCtrl = TextEditingController();
  final _cryptoNoteCtrl = TextEditingController();
  String _cryptoAsset = 'USDT';
  String _cryptoNetwork = 'TRON';
  bool _cryptoSending = false;
  Map<String, dynamic>? _cryptoReceipt;

  // Visa Direct Outbound controllers
  final _visaFormKey = GlobalKey<FormState>();
  final _visaCardCtrl = TextEditingController();
  final _visaNameCtrl = TextEditingController();
  final _visaAmountCtrl = TextEditingController();

  static const _p2pPresets = ['10', '25', '50', '100'];
  static const _cryptoPresets = ['25', '50', '100', '250'];
  static const _visaPresets = ['25', '50', '100', '250'];

  @override
  void initState() {
    super.initState();
    final tabArg = widget.initialTab?.toLowerCase();
    if (tabArg == 'crypto') {
      _activeTab = 1;
    } else if (tabArg == 'visa') {
      _activeTab = 2;
    }
    final initial = widget.initialTag?.trim() ?? '';
    final initialAmount = widget.initialAmount?.trim() ?? '';
    final initialNote = widget.initialNote?.trim() ?? '';
    if (initialAmount.isNotEmpty) {
      _amountCtrl.text = initialAmount;
    }
    if (initialNote.isNotEmpty) {
      _noteCtrl.text = initialNote;
    }
    if (initial.isNotEmpty) {
      _recipientCtrl.text = initial.replaceFirst(RegExp(r'^@+'), '');
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _lookup();
      });
    }
  }

  Future<void> _lookup() async {
    final query = _recipientCtrl.text.trim();
    final version = ++_lookupVersion;
    bool current() => mounted && version == _lookupVersion &&
        _recipientCtrl.text.trim() == query;
    if (query.isEmpty) {
      setState(() => _error = 'Enter recipient @tag, email, or phone number.');
      return;
    }

    setState(() {
      _searching = true;
      _error = null;
      _foundRecipient = null;
    });

    try {
      final res = await ref.read(supabaseServiceProvider).lookupRecipient(query);
      if (!current()) return;
      if (res == null) {
        setState(() => _error = 'No SafiPay user found for "$query".');
      } else {
        setState(() {
          _foundRecipient = res;
          _verifiedQuery = query;
        });
      }
    } catch (e) {
      if (current()) setState(() => _error = AppException.readable(e));
    } finally {
      if (current()) setState(() => _searching = false);
    }
  }

  void _proceedToP2pReview() {
    if (_foundRecipient == null || _verifiedQuery != _recipientCtrl.text.trim()) {
      setState(() => _error = 'Please verify the recipient first.');
      return;
    }
    final amtErr = AppValidators.positiveAmount(_amountCtrl.text, min: 1.0);
    if (amtErr != null) {
      setState(() => _error = amtErr);
      return;
    }

    final amount = parsePaymentAmount(_amountCtrl.text)!;
    ref.read(transferDraftProvider.notifier).state = TransferDraft(
      recipientIdentifier: _recipientCtrl.text.trim(),
      recipientId: _foundRecipient!['id']?.toString(),
      recipientName:
          _foundRecipient!['full_name']?.toString() ?? 'SafiPay User',
      recipientTag: _foundRecipient!['safipay_tag']?.toString() ?? 'safi',
      amountUsd: amount,
      note: _noteCtrl.text.trim(),
    );
    context.push('/transfers/review');
  }

  void _proceedToVisaDirectReview() {
    setState(() => _error = null);
    if (!(_visaFormKey.currentState?.validate() ?? false)) return;
    final amount = parsePaymentAmount(_visaAmountCtrl.text) ?? 0.0;
    ref.read(transferDraftProvider.notifier).state = TransferDraft(
      destinationCardNumber: _visaCardCtrl.text.replaceAll(RegExp(r'\s+'), ''),
      recipientName: _visaNameCtrl.text.trim(),
      amountUsd: amount,
    );
    context.push('/visa-direct/review');
  }

  @override
  void dispose() {
    _recipientCtrl.dispose();
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    _cryptoAddrCtrl.dispose();
    _cryptoAmountCtrl.dispose();
    _cryptoNoteCtrl.dispose();
    _visaCardCtrl.dispose();
    _visaNameCtrl.dispose();
    _visaAmountCtrl.dispose();
    super.dispose();
  }

  Future<void> _openQrScanner() async {
    final result = await SafiQrScannerSheet.show(context);
    if (result == null || !mounted) return;

    if (result.kind == ScannedQrKind.safipayPay) {
      setState(() {
        _activeTab = 0;
        _error = null;
        _invalidateRecipient();
        _recipientCtrl.text = result.tag ?? '';
        _amountCtrl.text = result.amount ?? '';
        _noteCtrl.text = result.note ?? '';
      });
      if (_recipientCtrl.text.trim().isNotEmpty) {
        await _lookup();
      }
      return;
    }

    if (result.kind == ScannedQrKind.cryptoAddress) {
      setState(() {
        _activeTab = 1;
        _error = null;
        _cryptoReceipt = null;
        if (result.cryptoAddress != null) {
          _cryptoAddrCtrl.text = result.cryptoAddress!;
        }
        if (result.cryptoAsset != null) {
          _cryptoAsset = result.cryptoAsset!;
        }
        _cryptoNetwork = _cryptoAsset == 'USDC' ? 'POLYGON' : 'TRON';
        _cryptoAmountCtrl.text = result.amount ?? '';
        _cryptoNoteCtrl.clear();
      });
    }
  }

  bool _isValidCryptoAddress(String addr, String network) {
    final v = addr.trim();
    if (network == 'TRON' || network == 'TRC20') {
      return RegExp(r'^T[1-9A-HJ-NP-Za-km-z]{33}$').hasMatch(v);
    }
    return RegExp(r'^0x[a-fA-F0-9]{40}$').hasMatch(v);
  }

  Future<bool> _confirmCryptoPinOrBio() async {
    final bioEnabled = await AppSecurity.isBiometricsEnabled();
    if (bioEnabled) {
      final ok = await AppSecurity.authenticateWithBiometrics(
        reason: 'Authorize on-chain $_cryptoAsset ($_cryptoNetwork) withdrawal',
      );
      if (ok) return true;
    }
    if (!mounted) return false;
    final pinCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(AppLocalizations.tr('Authorize Crypto Send')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppLocalizations.localizeSystemMessage(
                  'Enter your 6-digit SafiPay PIN to send $_cryptoAsset on $_cryptoNetwork.'),
              style:
                  TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: pinCtrl,
              obscureText: true,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: InputDecoration(
                labelText: AppLocalizations.tr('6-Digit Security PIN'),
                counterText: '',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppLocalizations.tr('Cancel')),
          ),
          ElevatedButton(
            onPressed: () async {
              final valid = await AppSecurity.verifyPin(pinCtrl.text.trim());
              if (ctx.mounted) Navigator.pop(ctx, valid);
            },
            child: Text(AppLocalizations.tr('Confirm & Send')),
          ),
        ],
      ),
    );
    pinCtrl.dispose();
    return ok == true;
  }

  Future<void> _submitCryptoWithdrawal() async {
    if (_cryptoSending) return;
    setState(() => _error = null);
    if (!(_cryptoFormKey.currentState?.validate() ?? false)) return;

    final amount = parsePaymentAmount(_cryptoAmountCtrl.text, decimals: 6) ?? 0.0;
    const minAmt = 10.0;
    if (amount < minAmt) {
      setState(
        () => _error =
            'Minimum $_cryptoAsset withdrawal on $_cryptoNetwork is \$${minAmt.toStringAsFixed(2)}.',
      );
      return;
    }

    final asset = _cryptoAsset;
    final network = _cryptoNetwork;
    final destination = _cryptoAddrCtrl.text.trim();
    final note = _cryptoNoteCtrl.text.trim();
    setState(() => _cryptoSending = true);
    try {
      final authorized = await _confirmCryptoPinOrBio();
      if (!mounted) return;
      if (!authorized) {
        setState(() {
          _cryptoSending = false;
          _error = 'PIN or biometric authorization is required.';
        });
        return;
      }
      if (asset != _cryptoAsset || network != _cryptoNetwork ||
          destination != _cryptoAddrCtrl.text.trim() ||
          amount != parsePaymentAmount(_cryptoAmountCtrl.text, decimals: 6) ||
          note != _cryptoNoteCtrl.text.trim()) {
        setState(() {
          _cryptoSending = false;
          _error = 'Withdrawal details changed. Review and confirm again.';
        });
        return;
      }
      Map<String, dynamic> res;
      if (AppConfig.backendApiBaseUrl.startsWith('https://')) {
        final submitted = await SupabaseService().submitStablecoinWithdrawal(
          asset: asset,
          destinationAddress: destination,
          amount: amount.toStringAsFixed(6),
        );
        final wd = (submitted['withdrawal'] as Map?)?.cast<String, dynamic>() ??
            submitted;
        res = {
          'reference_code': wd['idempotency_key'] ??
              wd['id'] ??
              'WD-${DateTime.now().millisecondsSinceEpoch}',
          'net_crypto_sent': wd['net_amount'] ?? amount.toStringAsFixed(6),
          'asset_code': asset,
          'network': network,
          'destination_address': destination,
        };
      } else {
        res = await SupabaseService().sendCryptoWithdrawal(
          assetCode: asset,
          network: network,
          destinationAddress: destination,
          grossAmountUsd: amount,
          note: note,
        );
      }
      if (!mounted) return;
      refreshAllFinancialData(ref);
      setState(() {
        _cryptoSending = false;
        _cryptoReceipt = res;
        _cryptoAddrCtrl.clear();
        _cryptoNoteCtrl.clear();
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _cryptoSending = false;
          _error = AppException.readable(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final recipientsAsync = ref.watch(recipientsProvider);
    final withdrawalsAsync = ref.watch(cryptoWithdrawalsProvider);
    final settings = ref.watch(platformSettingsProvider).valueOrNull ??
        const PlatformSettingsModel();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: isDesktopAppViewport(context)
          ? null
          : AppBar(leading: const SafiBackButton(), 
              title: Text(
                  widget.openedFromPayLink ? 'Quick Pay Link' : 'Send Money'),
              actions: [
                IconButton(
                  tooltip: AppLocalizations.tr('Scan QR Code'),
                  icon: const Icon(Icons.qr_code_scanner_rounded),
                  onPressed: _openQrScanner,
                ),
                IconButton(
                  tooltip: AppLocalizations.tr('Transfer History'),
                  icon: const Icon(Icons.history_rounded),
                  onPressed: () => context.push('/transfers/recipient'),
                ),
              ],
            ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            isDesktopAppViewport(context) ? 28 : 20,
            isDesktopAppViewport(context) ? 22 : 12,
            isDesktopAppViewport(context) ? 28 : 20,
            32,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth:
                    isDesktopAppViewport(context) ? 1320 : double.infinity,
              ),
              child: isDesktopAppViewport(context)
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          spacing: 10,
                          runSpacing: 12,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.swap_horiz_rounded,
                                    color: AppColors.primary, size: 25),
                                const SizedBox(width: 10),
                                Text(
                                  widget.openedFromPayLink
                                      ? 'Quick Pay'
                                      : 'Send money',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                              ],
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton.icon(
                              onPressed: _openQrScanner,
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 40),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 14),
                              ),
                              icon: const Icon(Icons.qr_code_scanner_rounded,
                                  size: 18),
                              label: Text(AppLocalizations.tr('Scan QR')),
                            ),
                            OutlinedButton.icon(
                              onPressed: () =>
                                  context.push('/transfers/recipient'),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 40),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 14),
                              ),
                              icon: const Icon(Icons.history_rounded, size: 18),
                              label: Text(AppLocalizations.tr('Recipients')),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        DesktopResponsiveColumns(
                          primaryFlex: 7,
                          secondaryFlex: 4,
                          columnGap: 24,
                          primary: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildTransferModeSwitcher(),
                              const SizedBox(height: 18),
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 240),
                                switchInCurve: Curves.easeOutCubic,
                                child: _activeTab == 0
                                    ? _buildP2pTab(recipientsAsync)
                                    : (_activeTab == 1
                                        ? _buildCryptoTab(
                                            settings, withdrawalsAsync)
                                        : _buildVisaCardTab(settings)),
                              ),
                            ],
                          ),
                          secondary: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SafiClayContainer(
                                radius: 24,
                                padding: const EdgeInsets.all(22),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(AppLocalizations.tr('A simpler way to pay'),
                                        style: TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.textPrimary)),
                                    const SizedBox(height: 8),
                                    Text(
                                        'Choose a recipient, confirm the amount, then review the transfer before it is sent.',
                                        style: TextStyle(
                                            color: AppColors.textSecondary,
                                            height: 1.5)),
                                    const SizedBox(height: 20),
                                    _TransferGuidanceRow(
                                        icon: Icons.person_search_rounded,
                                        title: AppLocalizations.tr('Choose a recipient'),
                                        subtitle:
                                            AppLocalizations.tr('Use a SafiTag, email, phone, or QR code.')),
                                    const SizedBox(height: 14),
                                    _TransferGuidanceRow(
                                        icon: Icons.receipt_long_rounded,
                                        title: AppLocalizations.tr('Review before sending'),
                                        subtitle:
                                            AppLocalizations.tr('Check the destination, amount, and any fees.')),
                                    const SizedBox(height: 14),
                                    _TransferGuidanceRow(
                                        icon: Icons.shield_outlined,
                                        title: AppLocalizations.tr('Protected confirmation'),
                                        subtitle:
                                            AppLocalizations.tr('Transfers require your account security step.')),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              SafiClayContainer(
                                radius: 22,
                                padding: const EdgeInsets.all(18),
                                color: AppColors.secondarySurface,
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(Icons.info_outline_rounded,
                                        color: AppColors.primaryDark),
                                    SizedBox(width: 12),
                                    Expanded(
                                        child: Text(
                                            AppLocalizations.tr('Always verify the recipient details before confirming a payment.'),
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.primaryDark,
                                                height: 1.4))),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildTransferModeSwitcher(),
                        const SizedBox(height: 18),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 240),
                          switchInCurve: Curves.easeOutCubic,
                          child: _activeTab == 0
                              ? _buildP2pTab(recipientsAsync)
                              : (_activeTab == 1
                                  ? _buildCryptoTab(settings, withdrawalsAsync)
                                  : _buildVisaCardTab(settings)),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTransferModeSwitcher() => SafiClayContainer(
        radius: 22,
        padding: const EdgeInsets.all(6),
        child: Row(
          children: [
            Expanded(
              child: _SendModeTabButton(
                label: AppLocalizations.tr('SafiPay'),
                icon: Icons.bolt_rounded,
                selected: _activeTab == 0,
                onTap: () => setState(() {
                  _activeTab = 0;
                  _error = null;
                }),
              ),
            ),
            const SizedBox(width: 5),
            Expanded(
              child: _SendModeTabButton(
                label: AppLocalizations.tr('Crypto'),
                icon: Icons.currency_bitcoin_rounded,
                selected: _activeTab == 1,
                onTap: () => setState(() {
                  _activeTab = 1;
                  _error = null;
                }),
              ),
            ),
            const SizedBox(width: 5),
            Expanded(
              child: _SendModeTabButton(
                label: AppLocalizations.tr('To Visa Card'),
                icon: Icons.credit_card_rounded,
                selected: _activeTab == 2,
                onTap: () => setState(() {
                  _activeTab = 2;
                  _error = null;
                }),
              ),
            ),
          ],
        ),
      );

  Widget _buildP2pTab(AsyncValue<List<RecipientModel>> recipientsAsync) {
    return Column(
      key: const ValueKey('send_p2p_tab'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          AppLocalizations.tr('Instant SafiPay Transfer'),
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          AppLocalizations.tr('Zero-fee USD transfers to any SafiPay account worldwide.'),
          style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
        if (widget.openedFromPayLink ||
            (widget.initialTag?.trim().isNotEmpty == true)) ...[
          const SizedBox(height: 14),
          SafiClayContainer(
            radius: 22,
            color: AppColors.secondarySurface,
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        gradient: AppColors.primaryGradient,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        Icons.link_rounded,
                        color: AppColors.onPrimary,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppLocalizations.tr('Pay Link Active'),
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                              color: AppColors.primaryDark,
                            ),
                          ),
                          Text(
                            _foundRecipient != null
                                ? '${AppLocalizations.tr('Verified recipient')}: ${_foundRecipient!['full_name']} (@${_foundRecipient!['safipay_tag']})'
                                : '${AppLocalizations.tr('Recipient')}: @${_recipientCtrl.text.trim()}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_amountCtrl.text.trim().isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Text(
                          '\$${_amountCtrl.text.trim()}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w900,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ),
                  ],
                ),
                if (_foundRecipient != null &&
                    (parsePaymentAmount(_amountCtrl.text) ?? 0) >= 1.0) ...[
                  const SizedBox(height: 12),
                  SafiClayButton(
                    label:
                        '${AppLocalizations.tr('Review & Pay')} \$${parsePaymentAmount(_amountCtrl.text)!.toStringAsFixed(2)}',
                    icon: Icons.bolt_rounded,
                    onPressed: _proceedToP2pReview,
                  ),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),

        // Family & Friends Quick-Pick Strip
        recipientsAsync.when(
          loading: () => const SizedBox.shrink(),
          error: (_, __) => const SizedBox.shrink(),
          data: (contacts) {
            if (contacts.isEmpty) return const SizedBox.shrink();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Text(
                      AppLocalizations.tr('Family & Friends'),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    TextButton(
                      onPressed: () => context.go('/contacts'),
                      child: Text(AppLocalizations.tr('Manage')),
                    ),
                  ],
                ),
                SizedBox(
                  height: 46,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: contacts.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (ctx, i) {
                      final c = contacts[i];
                      final idVal = (c.safiTag?.isNotEmpty == true
                              ? c.safiTag!
                              : (c.email ?? c.phone ?? ''))
                          .replaceFirst(RegExp(r'^@'), '');
                      final isSelected =
                          _recipientCtrl.text.trim().toLowerCase() ==
                              idVal.toLowerCase();
                      return GestureDetector(
                        onTap: () {
                          if (idVal.isEmpty) return;
                          _recipientCtrl.text = idVal;
                          _lookup();
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            gradient: isSelected
                                ? AppColors.primaryGradient
                                : null,
                            color: isSelected ? null : AppColors.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isSelected
                                  ? AppColors.primary.withValues(alpha: 0.45)
                                  : AppColors.border,
                            ),
                            boxShadow: isSelected
                                ? AppShadows.clayPrimaryButton
                                : AppShadows.claySurface,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircularCountryFlag(isoCode: c.country, size: 18),
                              const SizedBox(width: 7),
                              Text(
                                '${c.name.split(' ').first}${c.safiTag != null ? ' • @${c.safiTag}' : ''}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: isSelected
                                      ? AppColors.onPrimary
                                      : AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 16),
              ],
            );
          },
        ),

        if (_error != null) ...[
          SafiErrorBanner(message: _error!),
          const SizedBox(height: 14),
        ],

        SafiClayContainer(
          radius: 28,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                AppLocalizations.tr('RECIPIENT'),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textMuted,
                  letterSpacing: 0.7,
                ),
              ),
              const SizedBox(height: 8),
              _SendClayFieldShell(
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: AppColors.secondarySurface,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Center(
                        child: Text(
                          '@',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _recipientCtrl,
                        onChanged: (_) => setState(_invalidateRecipient),
                        decoration: InputDecoration(
                          hintText: AppLocalizations.tr('SafiTag, Email or Phone'),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          filled: false,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _searching ? null : _lookup,
                      child: _searching
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.primary,
                              ),
                            )
                          : Text(
                              AppLocalizations.tr('Find'),
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                              ),
                            ),
                    ),
                    IconButton(
                      tooltip: AppLocalizations.tr('Scan SafiPay QR'),
                      onPressed: _openQrScanner,
                      icon: Icon(
                        Icons.qr_code_scanner_rounded,
                        color: AppColors.primaryDark,
                        size: 21,
                      ),
                    ),
                  ],
                ),
              ),
              if (_foundRecipient != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.successSoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.verified_rounded,
                          color: AppColors.success, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _foundRecipient!['full_name']?.toString() ??
                                  'Verified User',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                              ),
                            ),
                            Text(
                              '@${_foundRecipient!['safipay_tag']}',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 18),
              Text(
                AppLocalizations.tr('AMOUNT (USD)'),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textMuted,
                  letterSpacing: 0.7,
                ),
              ),
              const SizedBox(height: 8),
              _SendClayFieldShell(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    Text(
                      '\$',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _amountCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => setState(() {}),
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          color: AppColors.primaryDark,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                        decoration: InputDecoration(
                          hintText: '0.00',
                          hintStyle: TextStyle(
                            color: AppColors.textMuted,
                            fontWeight: FontWeight.w700,
                          ),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          filled: false,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: _p2pPresets.map((amt) {
                  final active = _amountCtrl.text.trim() == amt;
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: amt == _p2pPresets.last ? 0 : 8,
                      ),
                      child: GestureDetector(
                        onTap: () => setState(() => _amountCtrl.text = amt),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          decoration: BoxDecoration(
                            color: active
                                ? AppColors.primaryDark
                                : AppColors.secondarySurface,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Center(
                            child: Text(
                              '\$$amt',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: active
                                    ? Colors.white
                                    : AppColors.primaryDark,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 18),
              Text(
                AppLocalizations.tr('REFERENCE NOTE (OPTIONAL)'),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textMuted,
                  letterSpacing: 0.7,
                ),
              ),
              const SizedBox(height: 8),
              _SendClayFieldShell(
                child: Row(
                  children: [
                    Icon(
                      Icons.note_alt_outlined,
                      size: 20,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _noteCtrl,
                        decoration: InputDecoration(
                          hintText: AppLocalizations.tr('Family support, dinner split, etc.'),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          filled: false,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.secondarySurface.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Text(
                      AppLocalizations.tr('Internal Transfer Fee'),
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'Free (\$0.00)',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.success,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        SafiClayButton(
          label: AppLocalizations.tr('Review P2P Transfer'),
          icon: Icons.send_rounded,
          onPressed: _proceedToP2pReview,
        ),
      ],
    );
  }

  Widget _buildVisaCardTab(PlatformSettingsModel settings) {
    final digits = _visaCardCtrl.text.replaceAll(RegExp(r'\s+'), '');
    final last4 =
        digits.length >= 4 ? digits.substring(digits.length - 4) : '••••';
    final amount = parsePaymentAmount(_visaAmountCtrl.text) ?? 0.0;
    final fee = amount * (settings.visaDirectFeePercent / 100);
    final totalDebit = amount + fee;

    return Form(
      key: _visaFormKey,
      child: Column(
        key: const ValueKey('send_visa_tab'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            AppLocalizations.tr('Send to External Visa Card'),
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            AppLocalizations.tr('Push USD directly to an eligible 16-digit Visa debit or prepaid card.'),
            style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),

          // Live Destination Card Visual Preview
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: AppColors.visaCardGradient,
              borderRadius: BorderRadius.circular(24),
              boxShadow: AppShadows.clayPrimaryButton,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        AppLocalizations.tr('VISA DIRECT PUSH'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                    const Text(
                      'VISA',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  '••••  ••••  ••••  $last4',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.8,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  _visaNameCtrl.text.trim().isEmpty
                      ? 'RECIPIENT CARDHOLDER'
                      : _visaNameCtrl.text.trim().toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.9,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          SafiClayContainer(
            radius: 28,
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  AppLocalizations.tr('DESTINATION VISA NUMBER'),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textMuted,
                    letterSpacing: 0.7,
                  ),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _visaCardCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  maxLength: 16,
                  onChanged: (_) => setState(() {}),
                  validator: AppValidators.cardNumber16,
                  decoration: const InputDecoration(
                    hintText: '4000 1234 5678 9010',
                    counterText: '',
                    prefixIcon: Icon(Icons.credit_card_rounded, size: 20),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  AppLocalizations.tr('CARDHOLDER FULL NAME'),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textMuted,
                    letterSpacing: 0.7,
                  ),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _visaNameCtrl,
                  textCapitalization: TextCapitalization.words,
                  onChanged: (_) => setState(() {}),
                  validator: (v) =>
                      AppValidators.requiredField(v, label: AppLocalizations.tr('Recipient name')),
                  decoration: InputDecoration(
                    hintText: AppLocalizations.tr('Full name as printed on Visa card'),
                    prefixIcon: Icon(Icons.person_outline_rounded, size: 20),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  AppLocalizations.tr('TRANSFER AMOUNT (USD)'),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textMuted,
                    letterSpacing: 0.7,
                  ),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _visaAmountCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => setState(() {}),
                  validator: (v) => AppValidators.positiveAmount(v, min: 5.0),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                  decoration: const InputDecoration(
                    hintText: '25.00',
                    prefixText: '\$ ',
                    prefixIcon: Icon(Icons.attach_money_rounded, size: 20),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: _visaPresets.map((amt) {
                    final active = _visaAmountCtrl.text.trim() == amt;
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: amt == _visaPresets.last ? 0 : 8,
                        ),
                        child: GestureDetector(
                          onTap: () =>
                              setState(() => _visaAmountCtrl.text = amt),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            decoration: BoxDecoration(
                              color: active
                                  ? AppColors.primaryDark
                                  : AppColors.secondarySurface,
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: Center(
                              child: Text(
                                '\$$amt',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: active
                                      ? Colors.white
                                      : AppColors.primaryDark,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.secondarySurface.withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      _SendSummaryLine(
                        'Card Payout Amount',
                        AppFormatters.usd(amount),
                      ),
                      const SizedBox(height: 6),
                      _SendSummaryLine(
                        'Visa Direct Fee (${settings.visaDirectFeePercent.toStringAsFixed(2)}%)',
                        AppFormatters.usd(fee),
                      ),
                      const Divider(height: 16),
                      _SendSummaryLine(
                        'Total Wallet Debit',
                        AppFormatters.usd(totalDebit),
                        highlight: true,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          SafiClayButton(
            label: AppLocalizations.tr('Review Visa Direct Transfer'),
            icon: Icons.credit_score_rounded,
            onPressed: _proceedToVisaDirectReview,
          ),
        ],
      ),
    );
  }

  Widget _buildCryptoTab(
    PlatformSettingsModel settings,
    AsyncValue<List<CryptoWithdrawalModel>> withdrawalsAsync,
  ) {
    final amount = parsePaymentAmount(_cryptoAmountCtrl.text, decimals: 6) ?? 0.0;
    final netFee = _cryptoAsset == 'USDT' ? 1.50 : 0.80;
    const minAmt = 10.0;
    final safipayFee = 0.0;
    final netCrypto = (amount - netFee).clamp(0.0, double.infinity);
    final addrText = _cryptoAddrCtrl.text.trim();
    final addrValid =
        addrText.isNotEmpty && _isValidCryptoAddress(addrText, _cryptoNetwork);

    return Form(
      key: _cryptoFormKey,
      child: Column(
        key: const ValueKey('send_crypto_tab'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            AppLocalizations.tr('Send Crypto On-Chain'),
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            AppLocalizations.tr('Withdraw USDT (TRON TRC-20) or Native USDC (Polygon PoS) directly to external wallets.'),
            style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          if (_cryptoReceipt != null) ...[
            SafiClayContainer(
              radius: 26,
              color: AppColors.successSoft,
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.verified_rounded,
                        color: AppColors.success,
                        size: 24,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${AppLocalizations.tr('Withdrawal Submitted')} (${_cryptoReceipt!['reference_code']})',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => setState(() => _cryptoReceipt = null),
                        icon: const Icon(Icons.close_rounded, size: 18),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${AppLocalizations.tr('Net Sending')}: ${_cryptoReceipt!['net_crypto_sent']} ${_cryptoReceipt!['asset_code']} • ${_cryptoReceipt!['network']}\n'
                    '${AppLocalizations.tr('Destination')}: ${_cryptoReceipt!['destination_address']}',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (_error != null) ...[
            SafiErrorBanner(message: _error!),
            const SizedBox(height: 14),
          ],
          SafiClayContainer(
            radius: 28,
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  AppLocalizations.tr('STABLECOIN ASSET'),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textMuted,
                    letterSpacing: 0.7,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: ['USDT', 'USDC'].map((asset) {
                    final selected = _cryptoAsset == asset;
                    return Expanded(
                      child: Padding(
                        padding:
                            EdgeInsetsDirectional.only(end: asset == 'USDT' ? 8 : 0),
                        child: GestureDetector(
                          onTap: () => setState(() {
                            _cryptoAsset = asset;
                            _cryptoNetwork =
                                asset == 'USDC' ? 'POLYGON' : 'TRON';
                          }),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              gradient: selected
                                  ? AppColors.primaryGradient
                                  : null,
                              color: selected ? null : AppColors.secondarySurface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: selected
                                    ? AppColors.primaryDark
                                    : AppColors.border,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                asset == 'USDT'
                                    ? 'USDT • Tether'
                                    : 'USDC • USD Coin',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                  color: selected
                                      ? AppColors.onPrimary
                                      : AppColors.primaryDark,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 18),
                Text(
                  AppLocalizations.tr('BLOCKCHAIN NETWORK'),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textMuted,
                    letterSpacing: 0.7,
                  ),
                ),
                const SizedBox(height: 8),
                Column(
                  children: [
                    _CryptoNetworkOptionTile(
                      code: _cryptoAsset == 'USDT' ? 'TRON' : 'POLYGON',
                      label: _cryptoAsset == 'USDT'
                          ? 'TRON Mainnet (TRC-20)'
                          : 'Polygon PoS (Native USDC)',
                      meta: _cryptoAsset == 'USDT'
                          ? 'Fee 1.50 USDT • Min 10.00 USDT • Fixed official route'
                          : 'Fee 0.80 USDC • Min 10.00 USDC • Native USDC only (no USDC.e)',
                      selected: true,
                      onTap: () {},
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Text(
                      AppLocalizations.tr('DESTINATION WALLET ADDRESS'),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textMuted,
                        letterSpacing: 0.7,
                      ),
                    ),
                    GestureDetector(
                      onTap: _openQrScanner,
                      child: Row(
                        children: [
                          Icon(
                            Icons.qr_code_scanner_rounded,
                            size: 14,
                            color: AppColors.primary,
                          ),
                          SizedBox(width: 4),
                          Text(
                            AppLocalizations.tr('Scan Address QR'),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _SendClayFieldShell(
                  child: Row(
                    children: [
                      Icon(
                        Icons.account_balance_wallet_outlined,
                        color: AppColors.primaryDark,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: _cryptoAddrCtrl,
                          onChanged: (_) => setState(() {}),
                          validator: (v) {
                            final text = (v ?? '').trim();
                            if (text.isEmpty) {
                              return AppLocalizations.tr('Wallet address is required.');
                            }
                            if (!_isValidCryptoAddress(text, _cryptoNetwork)) {
                              return AppLocalizations.tr(_cryptoNetwork == 'TRON'
                                  ? 'Invalid TRON address (starts with T, 34 chars).'
                                  : 'Invalid Polygon address (starts with 0x, 42 chars).');
                            }
                            return null;
                          },
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                          decoration: InputDecoration(
                            hintText: _cryptoNetwork == 'TRC20'
                                ? 'T... (TRON TRC20 Address)'
                                : '0x... (BEP20 / ERC20 Address)',
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          final clip =
                              await Clipboard.getData(Clipboard.kTextPlain);
                          final val = clip?.text?.trim() ?? '';
                          if (val.isNotEmpty) {
                            setState(() => _cryptoAddrCtrl.text = val);
                          }
                        },
                        child: Text(AppLocalizations.tr('Paste')),
                      ),
                    ],
                  ),
                ),
                if (addrText.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(
                        addrValid
                            ? Icons.check_circle_rounded
                            : Icons.error_outline_rounded,
                        size: 15,
                        color:
                            addrValid ? AppColors.success : AppColors.warning,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          addrValid
                              ? 'Valid $_cryptoNetwork wallet format'
                              : (_cryptoNetwork == 'TRC20'
                                  ? 'Expected 34-char TRON address starting with T'
                                  : 'Expected 42-char EVM address starting with 0x'),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: addrValid
                                ? AppColors.success
                                : AppColors.warning,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 18),
                Text(
                  AppLocalizations.tr('AMOUNT TO DEBIT (USD)'),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textMuted,
                    letterSpacing: 0.7,
                  ),
                ),
                const SizedBox(height: 8),
                _SendClayFieldShell(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    children: [
                      Text(
                        '\$',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: _cryptoAmountCtrl,
                          onChanged: (_) => setState(() {}),
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          validator: (v) =>
                              AppValidators.positiveAmount(v, min: minAmt, decimals: 6),
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                            color: AppColors.primaryDark,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                          decoration: const InputDecoration(
                            hintText: '0.00',
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: _cryptoPresets.map((amt) {
                    final active = _cryptoAmountCtrl.text.trim() == amt;
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: amt == _cryptoPresets.last ? 0 : 8,
                        ),
                        child: GestureDetector(
                          onTap: () =>
                              setState(() => _cryptoAmountCtrl.text = amt),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            decoration: BoxDecoration(
                              color: active
                                  ? AppColors.primaryDark
                                  : AppColors.secondarySurface,
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: Center(
                              child: Text(
                                '\$$amt',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: active
                                      ? Colors.white
                                      : AppColors.primaryDark,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.secondarySurface.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    children: [
                      _SendSummaryLine(
                        'Wallet Debit',
                        AppFormatters.usd(amount),
                      ),
                      const SizedBox(height: 6),
                      _SendSummaryLine(
                        '$_cryptoNetwork Network Gas Fee',
                        AppFormatters.usd(netFee),
                      ),
                      const SizedBox(height: 6),
                      _SendSummaryLine(
                        'SafiPay Processing (${settings.cryptoWithdrawalFeePercent.toStringAsFixed(2)}%)',
                        AppFormatters.usd(safipayFee),
                      ),
                      const Divider(height: 16),
                      _SendSummaryLine(
                        'Estimated $_cryptoAsset Received',
                        '${netCrypto.toStringAsFixed(2)} $_cryptoAsset',
                        highlight: true,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          SafiClayButton(
            label: _cryptoSending
                ? 'Submitting Withdrawal...'
                : 'Authorize & Send $_cryptoAsset',
            icon: Icons.send_rounded,
            isLoading: _cryptoSending,
            onPressed: _cryptoSending ? null : _submitCryptoWithdrawal,
          ),
          withdrawalsAsync.when(
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
            data: (items) {
              if (items.isEmpty) return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 24),
                  Text(
                    AppLocalizations.tr('Recent Crypto Withdrawals'),
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  ...items.take(5).map(
                        (w) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: SafiClayContainer(
                            radius: 22,
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: AppColors.secondarySurface,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    Icons.north_east_rounded,
                                    color: AppColors.primaryDark,
                                    size: 19,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${w.netCryptoSent.toStringAsFixed(2)} ${w.assetCode} (${w.network})',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      Text(
                                        '${w.referenceCode} • ${AppFormatters.shortDate(w.createdAt)}',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                SafiStatusBadge.fromStatus(w.status),
                              ],
                            ),
                          ),
                        ),
                      ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _CryptoNetworkOptionTile extends StatelessWidget {
  final String code;
  final String label;
  final String meta;
  final bool selected;
  final VoidCallback onTap;

  const _CryptoNetworkOptionTile({
    required this.code,
    required this.label,
    required this.meta,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color:
              selected ? AppColors.secondarySurface : AppColors.secondarySurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: selected ? AppColors.primary : AppColors.surface,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Text(
                code,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: selected ? AppColors.onPrimary : AppColors.primaryDark,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                    ),
                  ),
                  Text(
                    meta,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: selected ? AppColors.primary : AppColors.textMuted,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

class _TransferGuidanceRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _TransferGuidanceRow({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.secondarySurface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 19, color: AppColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 3),
                Text(subtitle,
                    style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                        height: 1.4)),
              ],
            ),
          ),
        ],
      );
}

class _SendModeTabButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _SendModeTabButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          gradient: selected
              ? AppColors.primaryGradient
              : null,
          color: selected ? null : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          boxShadow: selected ? AppShadows.clayPrimaryButton : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? AppColors.onPrimary : AppColors.primaryDark,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                AppLocalizations.tr(label),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? AppColors.onPrimary : AppColors.primaryDark,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SendClayFieldShell extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const _SendClayFieldShell({
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.secondarySurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border, width: 1.3),
      ),
      child: child,
    );
  }
}

class _SendSummaryLine extends StatelessWidget {
  final String label;
  final String value;
  final bool highlight;

  const _SendSummaryLine(this.label, this.value, {this.highlight = false});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: highlight ? 13 : 12,
            fontWeight: highlight ? FontWeight.w800 : FontWeight.w600,
            color: highlight ? AppColors.textPrimary : AppColors.textSecondary,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: highlight ? 14 : 12.5,
            fontWeight: FontWeight.w800,
            color: highlight ? AppColors.primaryDark : AppColors.textPrimary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

String createTransferKey() {
  final random = Random.secure();
  final bytes = List.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 15) | 64;
  bytes[8] = (bytes[8] & 63) | 128;
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

/// Screens 57, 58 & 59: Transfer Review, Security Confirmation & Success Receipt
class TransferReviewScreen extends ConsumerStatefulWidget {
  const TransferReviewScreen({super.key});

  @override
  ConsumerState<TransferReviewScreen> createState() =>
      _TransferReviewScreenState();
}

class _TransferReviewScreenState extends ConsumerState<TransferReviewScreen> {
  bool _sending = false;
  final _transferKey = createTransferKey();
  TransferDraft? _completedDraft;
  Map<String, dynamic>? _receipt;
  String? _error;

  Future<bool> _confirmSecurity() async {
    final bioEnabled = await AppSecurity.isBiometricsEnabled();
    if (bioEnabled) {
      final ok = await AppSecurity.authenticateWithBiometrics(
        reason: 'Authorize SafiPay internal transfer',
      );
      if (ok) return true;
    }
    if (!mounted) return false;
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppLocalizations.tr('Enter Security PIN')),
        content: TextField(
          controller: ctrl,
          obscureText: true,
          keyboardType: TextInputType.number,
          maxLength: 6,
          decoration:
              InputDecoration(labelText: AppLocalizations.tr('6-Digit PIN'), counterText: ''),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(AppLocalizations.tr('Cancel'))),
          ElevatedButton(
            onPressed: () async {
              final valid = await AppSecurity.verifyPin(ctrl.text.trim());
              if (ctx.mounted) Navigator.pop(ctx, valid);
            },
            child: Text(AppLocalizations.tr('Confirm')),
          ),
        ],
      ),
    );
    ctrl.dispose();
    return ok == true;
  }

  Future<void> _send() async {
    if (_sending || _receipt != null) return;
    final draft = ref.read(transferDraftProvider);
    if (draft.recipientIdentifier.trim().isEmpty ||
        !draft.amountUsd.isFinite || draft.amountUsd <= 0) {
      setState(() => _error = 'Review the recipient and amount first.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final authorized = await _confirmSecurity();
      if (!mounted) return;
      if (!authorized || !identical(draft, ref.read(transferDraftProvider))) {
        setState(() => _error = authorized
            ? 'Transfer details changed. Review and confirm again.'
            : 'PIN or biometric confirmation is required.');
        return;
      }
      final service = ref.read(supabaseServiceProvider);
      final res = await service.sendP2PTransfer(
        idempotencyKey: _transferKey,
        recipientId: draft.recipientId,
        requestId: draft.paymentRequestId,
        recipientIdentifier: draft.recipientIdentifier,
        amountUsd: draft.amountUsd,
        note: draft.note.isNotEmpty ? draft.note : null,
      );
      if (!mounted) return;
      setState(() {
        _completedDraft = draft;
        _receipt = res;
      });
      if (draft.paymentRequestId != null) ref.invalidate(paymentRequestsProvider);
      refreshAllFinancialData(ref);
    } catch (e) {
      if (mounted) setState(() => _error = AppException.readable(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = _completedDraft ?? ref.watch<TransferDraft>(transferDraftProvider);

    if (_receipt != null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: DedicatedLightSceneBackground(
          tintColor: AppColors.successSoft,
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(
                    child: SafiIllustration(
                      type: SafiIllustrationType.transferSuccess,
                      size: 154,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    AppLocalizations.tr('Transfer Successful!'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Sent ${AppFormatters.usd(draft.amountUsd)} to ${draft.recipientName} (@${draft.recipientTag})',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 14, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 24),
                  SafiCardContainer(
                    child: Column(
                      children: [
                        _Line('Recipient',
                            '${draft.recipientName} (@${draft.recipientTag})'),
                        const Divider(height: 20),
                        _Line('Amount', AppFormatters.usd(draft.amountUsd)),
                        const Divider(height: 20),
                        const _Line('Fee', '\$0.00'),
                        const Divider(height: 20),
                        _Line(
                            'Date',
                            AppFormatters.shortDate(
                                DateTime.now().toIso8601String())),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                  ElevatedButton(
                    onPressed: () => context.go('/home'),
                    child: Text(AppLocalizations.tr('Return to Home')),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(leading: const SafiBackButton(), title: Text(AppLocalizations.tr('Review Transfer'))),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) ...[
                SafiErrorBanner(message: _error!),
                const SizedBox(height: 16),
              ],
              SafiCardContainer(
                child: Column(
                  children: [
                    _Line('Recipient', draft.recipientName),
                    const Divider(height: 20),
                    _Line('SafiPay Tag', '@${draft.recipientTag}'),
                    const Divider(height: 20),
                    _Line(
                        'Transfer Amount', AppFormatters.usd(draft.amountUsd)),
                    const Divider(height: 20),
                    const _Line('Transfer Fee', '\$0.00 (Free)'),
                    if (draft.note.isNotEmpty) ...[
                      const Divider(height: 20),
                      _Line('Note', draft.note),
                    ],
                    const Divider(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(AppLocalizations.tr('Total Payable'),
                            style: TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 15)),
                        Text(
                          AppFormatters.usd(draft.amountUsd),
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 19,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _sending ? null : _send,
                child: Text(AppLocalizations.tr(
                    _sending ? 'Authorizing...' : 'Authorize & Send')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  final String label;
  final String value;

  const _Line(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(AppLocalizations.tr(label),
            style:
                TextStyle(fontSize: 13, color: AppColors.textSecondary)),
        Flexible(
          child: Text(
            AppLocalizations.localizeSystemMessage(value),
            textAlign: TextAlign.end,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

/// Screen 60: Transfer History
class TransferHistoryScreen extends ConsumerWidget {
  const TransferHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final txAsync = ref.watch(transactionsProvider);
    final transfers = (txAsync.valueOrNull ?? [])
        .where((t) => t.category == 'TRANSFER')
        .toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(leading: const SafiBackButton(), title: Text(AppLocalizations.tr('Transfer History'))),
      body: SafeArea(
        child: txAsync.isLoading
            ? Center(
                child: CircularProgressIndicator(color: AppColors.primary))
            : transfers.isEmpty
                ? SafiEmptyState(
                    illustration: SafiIllustrationType.emptyTransactions,
                    title: AppLocalizations.tr('No Internal Transfers Yet'),
                    subtitle:
                        AppLocalizations.tr('All incoming and outgoing SafiPay P2P transfers will appear here.'),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(20),
                    itemCount: transfers.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final tx = transfers[i];
                      return SafiCardContainer(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(tx.title,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700)),
                                  Text(
                                    AppFormatters.shortDate(tx.createdAt),
                                    style: TextStyle(
                                        fontSize: 11,
                                        color: AppColors.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '${tx.isCredit ? '+' : '-'}${AppFormatters.usd(tx.amountUsd)}',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: tx.isCredit
                                    ? AppColors.success
                                    : AppColors.textPrimary,
                              ),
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
