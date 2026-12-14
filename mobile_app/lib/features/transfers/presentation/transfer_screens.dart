// ==============================================================================
// SCREENS 54-60: INTERNAL P2P TRANSFERS (SEARCH, CONFIRM, REVIEW, SECURITY, RECEIPT, HISTORY)
// File: lib/features/transfers/presentation/transfer_screens.dart
// ==============================================================================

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
  String? _error;

  // Crypto Send controllers
  final _cryptoFormKey = GlobalKey<FormState>();
  final _cryptoAddrCtrl = TextEditingController();
  final _cryptoAmountCtrl = TextEditingController(text: '50');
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
      final res = await SupabaseService().lookupRecipient(query);
      if (res == null) {
        setState(() => _error = 'No SafiPay user found for "$query".');
      } else {
        setState(() => _foundRecipient = res);
      }
    } catch (e) {
      setState(() => _error = AppException.readable(e));
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  void _proceedToP2pReview() {
    if (_foundRecipient == null) {
      setState(() => _error = 'Please verify the recipient first.');
      return;
    }
    final amtErr = AppValidators.positiveAmount(_amountCtrl.text, min: 1.0);
    if (amtErr != null) {
      setState(() => _error = amtErr);
      return;
    }

    final amount = double.parse(_amountCtrl.text.trim());
    ref.read(transferDraftProvider.notifier).state = TransferDraft(
      recipientIdentifier: _recipientCtrl.text.trim(),
      recipientName: _foundRecipient!['full_name']?.toString() ?? 'SafiPay User',
      recipientTag: _foundRecipient!['safipay_tag']?.toString() ?? 'safi',
      amountUsd: amount,
      note: _noteCtrl.text.trim(),
    );
    context.push('/transfers/review');
  }

  void _proceedToVisaDirectReview() {
    setState(() => _error = null);
    if (!(_visaFormKey.currentState?.validate() ?? false)) return;
    final amount = double.tryParse(_visaAmountCtrl.text.trim()) ?? 0.0;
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
        if (result.tag != null && result.tag!.isNotEmpty) {
          _recipientCtrl.text = result.tag!;
        }
        if (result.amount != null && result.amount!.isNotEmpty) {
          _amountCtrl.text = result.amount!;
        }
        if (result.note != null && result.note!.isNotEmpty) {
          _noteCtrl.text = result.note!;
        }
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
        if (result.amount != null && result.amount!.isNotEmpty) {
          _cryptoAmountCtrl.text = result.amount!;
        }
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
        title: const Text('Authorize Crypto Send'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Enter your 6-digit SafiPay PIN to send $_cryptoAsset on $_cryptoNetwork.',
              style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: pinCtrl,
              obscureText: true,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(
                labelText: '6-Digit Security PIN',
                counterText: '',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final valid = await AppSecurity.verifyPin(pinCtrl.text.trim());
              if (ctx.mounted) Navigator.pop(ctx, valid);
            },
            child: const Text('Confirm & Send'),
          ),
        ],
      ),
    );
    pinCtrl.dispose();
    return ok == true;
  }

  Future<void> _submitCryptoWithdrawal() async {
    setState(() => _error = null);
    if (!(_cryptoFormKey.currentState?.validate() ?? false)) return;

    final amount = double.tryParse(_cryptoAmountCtrl.text.trim()) ?? 0.0;
    const minAmt = 10.0;
    if (amount < minAmt) {
      setState(
        () => _error =
            'Minimum $_cryptoAsset withdrawal on $_cryptoNetwork is \$${minAmt.toStringAsFixed(2)}.',
      );
      return;
    }

    final authorized = await _confirmCryptoPinOrBio();
    if (!authorized) {
      setState(() => _error = 'PIN or biometric authorization is required.');
      return;
    }

    setState(() => _cryptoSending = true);
    try {
      Map<String, dynamic> res;
      if (AppConfig.backendApiBaseUrl.startsWith('https://')) {
        final submitted = await SupabaseService().submitStablecoinWithdrawal(
          asset: _cryptoAsset,
          destinationAddress: _cryptoAddrCtrl.text.trim(),
          amount: amount.toStringAsFixed(6),
        );
        final wd = (submitted['withdrawal'] as Map?)?.cast<String, dynamic>() ?? submitted;
        res = {
          'reference_code': wd['idempotency_key'] ?? wd['id'] ?? 'WD-${DateTime.now().millisecondsSinceEpoch}',
          'net_crypto_sent': wd['net_amount'] ?? amount.toStringAsFixed(2),
          'asset_code': _cryptoAsset,
          'network': _cryptoNetwork,
          'destination_address': _cryptoAddrCtrl.text.trim(),
        };
      } else {
        res = await SupabaseService().sendCryptoWithdrawal(
          assetCode: _cryptoAsset,
          network: _cryptoNetwork,
          destinationAddress: _cryptoAddrCtrl.text.trim(),
          grossAmountUsd: amount,
          note: _cryptoNoteCtrl.text.trim(),
        );
      }
      refreshAllFinancialData(ref);
      if (!mounted) return;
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
      appBar: AppBar(
        title: Text(widget.openedFromPayLink ? 'Quick Pay Link' : 'Send Money'),
        actions: [
          IconButton(
            tooltip: 'Scan QR Code',
            icon: const Icon(Icons.qr_code_scanner_rounded),
            onPressed: _openQrScanner,
          ),
          IconButton(
            tooltip: 'Transfer History',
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
                maxWidth: isDesktopAppViewport(context) ? 760 : double.infinity,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 3-Mode Claymorphic Switcher (SafiPay P2P | Crypto | To Visa Card)
                  SafiClayContainer(
                    radius: 22,
                    padding: const EdgeInsets.all(6),
                    child: Row(
                      children: [
                        Expanded(
                          child: _SendModeTabButton(
                            label: 'SafiPay',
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
                            label: 'Crypto',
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
                            label: 'To Visa Card',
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
                  ),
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

  Widget _buildP2pTab(AsyncValue<List<RecipientModel>> recipientsAsync) {
    return Column(
      key: const ValueKey('send_p2p_tab'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Instant SafiPay Transfer',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        const Text(
          'Zero-fee USD transfers to any SafiPay account worldwide.',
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
                        gradient: const LinearGradient(
                          colors: [Color(0xFF2EA08A), Color(0xFF173C37)],
                        ),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(
                        Icons.link_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Pay Link Active',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                              color: AppColors.primaryDark,
                            ),
                          ),
                          Text(
                            _foundRecipient != null
                                ? 'Verified recipient: ${_foundRecipient!['full_name']} (@${_foundRecipient!['safipay_tag']})'
                                : 'Recipient: @${_recipientCtrl.text.trim()}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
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
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Text(
                          '\$${_amountCtrl.text.trim()}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w900,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ),
                  ],
                ),
                if (_foundRecipient != null &&
                    (double.tryParse(_amountCtrl.text.trim()) ?? 0) >= 1.0) ...[
                  const SizedBox(height: 12),
                  SafiClayButton(
                    label:
                        'Review & Pay \$${double.parse(_amountCtrl.text.trim()).toStringAsFixed(2)}',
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
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Family & Friends',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    TextButton(
                      onPressed: () => context.go('/contacts'),
                      child: const Text('Manage'),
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
                          .replaceFirst('@', '');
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
                                ? const LinearGradient(
                                    colors: [
                                      Color(0xFF2EA08A),
                                      Color(0xFF173C37),
                                    ],
                                  )
                                : null,
                            color: isSelected ? null : AppColors.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isSelected
                                  ? Colors.white.withValues(alpha: 0.35)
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
                                      ? Colors.white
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
              const Text(
                'RECIPIENT',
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
                      child: const Center(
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
                        decoration: const InputDecoration(
                          hintText: 'SafiTag, Email or Phone',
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
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.primary,
                              ),
                            )
                          : const Text(
                              'Find',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                              ),
                            ),
                    ),
                    IconButton(
                      tooltip: 'Scan SafiPay QR',
                      onPressed: _openQrScanner,
                      icon: const Icon(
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
                      const Icon(Icons.verified_rounded,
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
                              style: const TextStyle(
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

              const Text(
                'AMOUNT (USD)',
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
                    const Text(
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
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          color: AppColors.primaryDark,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                        decoration: const InputDecoration(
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

              const Text(
                'REFERENCE NOTE (OPTIONAL)',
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
                    const Icon(
                      Icons.note_alt_outlined,
                      size: 20,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _noteCtrl,
                        decoration: const InputDecoration(
                          hintText: 'Family support, dinner split, etc.',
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
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Internal Transfer Fee',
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
          label: 'Review P2P Transfer',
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
    final amount = double.tryParse(_visaAmountCtrl.text.trim()) ?? 0.0;
    final fee = amount * (settings.visaDirectFeePercent / 100);
    final totalDebit = amount + fee;

    return Form(
      key: _visaFormKey,
      child: Column(
        key: const ValueKey('send_visa_tab'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Send to External Visa Card',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          const Text(
            'Push USD directly to an eligible 16-digit Visa debit or prepaid card.',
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
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                      child: const Text(
                        'VISA DIRECT PUSH',
                        style: TextStyle(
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
                const Text(
                  'DESTINATION VISA NUMBER',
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

                const Text(
                  'CARDHOLDER FULL NAME',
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
                      AppValidators.requiredField(v, label: 'Recipient name'),
                  decoration: const InputDecoration(
                    hintText: 'Full name as printed on Visa card',
                    prefixIcon: Icon(Icons.person_outline_rounded, size: 20),
                  ),
                ),
                const SizedBox(height: 16),

                const Text(
                  'TRANSFER AMOUNT (USD)',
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
            label: 'Review Visa Direct Transfer',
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
    final amount = double.tryParse(_cryptoAmountCtrl.text.trim()) ?? 0.0;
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
          const Text(
            'Send Crypto On-Chain',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          const Text(
            'Withdraw USDT (TRON TRC-20) or Native USDC (Polygon PoS) directly to external wallets.',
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
                      const Icon(
                        Icons.verified_rounded,
                        color: AppColors.success,
                        size: 24,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Withdrawal Submitted (${_cryptoReceipt!['reference_code']})',
                          style: const TextStyle(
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
                    'Net Sending: ${_cryptoReceipt!['net_crypto_sent']} ${_cryptoReceipt!['asset_code']} via ${_cryptoReceipt!['network']}\n'
                    'Destination: ${_cryptoReceipt!['destination_address']}',
                    style: const TextStyle(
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
                const Text(
                  'STABLECOIN ASSET',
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
                        padding: EdgeInsets.only(right: asset == 'USDT' ? 8 : 0),
                        child: GestureDetector(
                          onTap: () => setState(() {
                            _cryptoAsset = asset;
                            _cryptoNetwork = asset == 'USDC' ? 'POLYGON' : 'TRON';
                          }),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              gradient: selected
                                  ? const LinearGradient(
                                      colors: [
                                        Color(0xFF2EA08A),
                                        Color(0xFF173C37),
                                      ],
                                    )
                                  : null,
                              color: selected ? null : const Color(0xFFF3F7F5),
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

                const Text(
                  'BLOCKCHAIN NETWORK',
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

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'DESTINATION WALLET ADDRESS',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textMuted,
                        letterSpacing: 0.7,
                      ),
                    ),
                    GestureDetector(
                      onTap: _openQrScanner,
                      child: const Row(
                        children: [
                          Icon(
                            Icons.qr_code_scanner_rounded,
                            size: 14,
                            color: AppColors.primary,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'Scan Address QR',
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
                      const Icon(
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
                              return 'Wallet address is required.';
                            }
                            if (!_isValidCryptoAddress(text, _cryptoNetwork)) {
                              return _cryptoNetwork == 'TRON'
                                  ? 'Invalid TRON address (starts with T, 34 chars).'
                                  : 'Invalid Polygon address (starts with 0x, 42 chars).';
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
                        child: const Text('Paste'),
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
                        color: addrValid ? AppColors.success : AppColors.warning,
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

                const Text(
                  'AMOUNT TO DEBIT (USD)',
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
                      const Text(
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
                              AppValidators.positiveAmount(v, min: minAmt),
                          style: const TextStyle(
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
                  const Text(
                    'Recent Crypto Withdrawals',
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
                                  child: const Icon(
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
                                        style: const TextStyle(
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
          color: selected ? AppColors.secondarySurface : const Color(0xFFF3F7F5),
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
                color: selected ? AppColors.primaryDark : Colors.white,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Text(
                code,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: selected ? Colors.white : AppColors.primaryDark,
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
                    style: const TextStyle(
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
              ? const LinearGradient(
                  colors: [Color(0xFF2EA08A), Color(0xFF173C37)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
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
              color: selected ? Colors.white : AppColors.primaryDark,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? Colors.white : AppColors.primaryDark,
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
        color: const Color(0xFFF3F7F5),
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
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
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

/// Screens 57, 58 & 59: Transfer Review, Security Confirmation & Success Receipt
class TransferReviewScreen extends ConsumerStatefulWidget {
  const TransferReviewScreen({super.key});

  @override
  ConsumerState<TransferReviewScreen> createState() =>
      _TransferReviewScreenState();
}

class _TransferReviewScreenState extends ConsumerState<TransferReviewScreen> {
  bool _sending = false;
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
        title: const Text('Enter Security PIN'),
        content: TextField(
          controller: ctrl,
          obscureText: true,
          keyboardType: TextInputType.number,
          maxLength: 6,
          decoration: const InputDecoration(labelText: '6-Digit PIN', counterText: ''),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final valid = await AppSecurity.verifyPin(ctrl.text.trim());
              if (ctx.mounted) Navigator.pop(ctx, valid);
            },
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    return ok == true;
  }

  Future<void> _send() async {
    final authorized = await _confirmSecurity();
    if (!authorized) {
      setState(() => _error = 'PIN or biometric confirmation is required.');
      return;
    }

    final draft = ref.read(transferDraftProvider);
    setState(() {
      _sending = true;
      _error = null;
    });

    try {
      final res = await SupabaseService().sendP2PTransfer(
        recipientIdentifier: draft.recipientIdentifier,
        amountUsd: draft.amountUsd,
        note: draft.note.isNotEmpty ? draft.note : null,
      );
      refreshAllFinancialData(ref);
      setState(() {
        _sending = false;
        _receipt = res;
      });
    } catch (e) {
      setState(() {
        _sending = false;
        _error = AppException.readable(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(transferDraftProvider);

    if (_receipt != null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: DedicatedLightSceneBackground(
          tintColor: AppColors.successSoft,
          child: SafeArea(
            child: Padding(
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
                  const Text(
                    'Transfer Successful!',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Sent ${AppFormatters.usd(draft.amountUsd)} to ${draft.recipientName} (@${draft.recipientTag})',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 14, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 24),
                  SafiCardContainer(
                    child: Column(
                      children: [
                        _Line('Recipient', '${draft.recipientName} (@${draft.recipientTag})'),
                        const Divider(height: 20),
                        _Line('Amount', AppFormatters.usd(draft.amountUsd)),
                        const Divider(height: 20),
                        const _Line('Fee', '\$0.00'),
                        const Divider(height: 20),
                        _Line('Date', AppFormatters.shortDate(DateTime.now().toIso8601String())),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                  ElevatedButton(
                    onPressed: () => context.go('/home'),
                    child: const Text('Return to Home'),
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
      appBar: AppBar(title: const Text('Review Transfer')),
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
                    _Line('Transfer Amount', AppFormatters.usd(draft.amountUsd)),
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
                        const Text('Total Payable', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                        Text(
                          AppFormatters.usd(draft.amountUsd),
                          style: const TextStyle(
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
                child: Text(_sending ? 'Authorizing...' : 'Authorize & Send'),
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
        Text(label, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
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
      appBar: AppBar(title: const Text('Transfer History')),
      body: SafeArea(
        child: txAsync.isLoading
            ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
            : transfers.isEmpty
                ? const SafiEmptyState(
                    illustration: SafiIllustrationType.emptyTransactions,
                    title: 'No Internal Transfers Yet',
                    subtitle: 'All incoming and outgoing SafiPay P2P transfers will appear here.',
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
                                  Text(tx.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                                  Text(
                                    AppFormatters.shortDate(tx.createdAt),
                                    style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '${tx.isCredit ? '+' : '-'}${AppFormatters.usd(tx.amountUsd)}',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: tx.isCredit ? AppColors.success : AppColors.textPrimary,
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
