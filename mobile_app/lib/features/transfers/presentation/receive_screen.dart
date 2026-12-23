// ==============================================================================
// SAFIPAY RECEIVE & REQUEST MONEY SCREEN (CLAYMORPHIC PRO QR + DEEP LINK)
// File: lib/features/transfers/presentation/receive_screen.dart
// Encodes https://safipay.net/pay?tag=... with user's avatar centered in QR
// so any phone camera opens SafiPay directly on the payment screen.
// ==============================================================================

import 'package:safipay_app/core/utils/payment_amount.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/routing/deep_link_parser.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/models.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/desktop_app_shell.dart';
import '../../../shared/widgets/safipay_components.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../shared/widgets/app_back_navigation_scope.dart';

class ReceiveMoneyScreen extends ConsumerStatefulWidget {
  final String? initialTag;
  final String? initialAmount;
  final String? initialNote;

  const ReceiveMoneyScreen({
    super.key,
    this.initialTag,
    this.initialAmount,
    this.initialNote,
  });

  @override
  ConsumerState<ReceiveMoneyScreen> createState() => _ReceiveMoneyScreenState();
}

class _ReceiveMoneyScreenState extends ConsumerState<ReceiveMoneyScreen> {
  final _payerController = TextEditingController();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  final _qrAmountController = TextEditingController();
  final _qrNoteController = TextEditingController();
  bool _showCustomQrOptions = false;

  bool _submittingRequest = false;
  bool _verifyingPayer = false;
  Map<String, dynamic>? _verifiedPayer;
  String? _processingRequestId;

  static const _quickAmounts = ['10', '25', '50', '100'];

  @override
  void initState() {
    super.initState();
    final initial = widget.initialTag?.trim() ?? '';
    final initialAmount = widget.initialAmount?.trim() ?? '';
    final initialNote = widget.initialNote?.trim() ?? '';
    if (initialAmount.isNotEmpty) {
      _amountController.text = initialAmount;
    }
    if (initialNote.isNotEmpty) {
      _noteController.text = initialNote;
    }
    if (initial.isNotEmpty) {
      _payerController.text = initial.replaceFirst(RegExp(r'^@'), '');
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _verifyPayer();
      });
    }
  }

  @override
  void dispose() {
    _payerController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    _qrAmountController.dispose();
    _qrNoteController.dispose();
    super.dispose();
  }

  int _payerVersion = 0;

  Future<void> _verifyPayer() async {
    final version = ++_payerVersion;
    final query = _payerController.text.trim();
    if (query.isEmpty) return;
    setState(() {
      _verifyingPayer = true;
      _verifiedPayer = null;
    });
    try {
      final res =
          await ref.read(supabaseServiceProvider).lookupRecipient(query);
      if (mounted && version == _payerVersion) {
        setState(() => _verifiedPayer = res);
        if (res == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text(AppLocalizations.localizeSystemMessage(
                    'No SafiPay user found for "$query".'))),
          );
        }
      }
    } catch (_) {
      // Ignore lookup transient error
    } finally {
      if (mounted && version == _payerVersion) {
        setState(() => _verifyingPayer = false);
      }
    }
  }

  Future<void> _sendPaymentRequest() async {
    if (_submittingRequest) return;
    final payer = _payerController.text.trim();
    final amount = parsePaymentAmount(_amountController.text) ?? 0.0;
    if (payer.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.tr('Please enter a @SafiTag, email, or phone number.')),
        ),
      );
      return;
    }
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.tr('Please enter a valid USD amount.'))),
      );
      return;
    }

    setState(() => _submittingRequest = true);
    try {
      await ref.read(supabaseServiceProvider).createPaymentRequest(
            payerIdentifier: payer,
            amountUsd: amount,
            note: _noteController.text,
          );
      if (!mounted) return;
      _amountController.clear();
      _noteController.clear();
      setState(() => _verifiedPayer = null);
      ref.invalidate(paymentRequestsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.success,
          content: Text(
            AppLocalizations.localizeSystemMessage(
                'Payment request for ${AppFormatters.usd(amount)} sent to $payer.'),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
                Text(AppLocalizations.localizeSystemMessage(e.toString()))),
      );
    } finally {
      if (mounted) setState(() => _submittingRequest = false);
    }
  }

  Future<void> _handleIncomingRequestAction(
    PaymentRequestModel req,
    String action,
  ) async {
    if (_processingRequestId != null) return;
    setState(() => _processingRequestId = req.id);
    try {
      final svc = ref.read(supabaseServiceProvider);
      if (action == 'PAY') {
        final requester = await svc.paymentRequester(req);
        if (!mounted) return;
        ref.read(transferDraftProvider.notifier).state = TransferDraft(
          recipientIdentifier: requester.tag,
          recipientTag: requester.tag,
          recipientName: requester.name,
          recipientId: req.requesterId,
          paymentRequestId: req.id,
          amountUsd: req.amount,
          note: req.note ?? 'Payment Request Settlement',
        );
        await context.push('/transfers/review');
        if (mounted) ref.invalidate(paymentRequestsProvider);
        return;
      }
      await svc.updatePaymentRequestStatus(req.id, action);
      if (!mounted) return;
      ref.invalidate(paymentRequestsProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.success,
          content: Text(
            AppLocalizations.localizeSystemMessage(
                'Payment request marked as ${action.toLowerCase()}.'),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                AppLocalizations.localizeSystemMessage('Action failed: $e'))),
      );
    } finally {
      if (mounted) setState(() => _processingRequestId = null);
    }
  }

  String _initialsFor(UserProfile? profile) {
    final name = profile?.fullName.trim() ?? '';
    if (name.isEmpty) return 'SP';
    final parts = name.split(RegExp(r'\s+'));
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(userProfileProvider);
    final recipientsAsync = ref.watch(recipientsProvider);
    final requestsAsync = ref.watch(paymentRequestsProvider);
    final currentUserId = ref.read(supabaseServiceProvider).currentUser?.id;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: isDesktopAppViewport(context)
          ? null
          : AppBar(leading: const SafiBackButton(), title: Text(AppLocalizations.tr('Receive & Request Money'))),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () async {
          ref.invalidate(userProfileProvider);
          ref.invalidate(paymentRequestsProvider);
          ref.invalidate(recipientsProvider);
        },
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            isDesktopAppViewport(context) ? 28 : 20,
            isDesktopAppViewport(context) ? 22 : 12,
            isDesktopAppViewport(context) ? 28 : 20,
            36,
          ),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth:
                      isDesktopAppViewport(context) ? 1280 : double.infinity,
                ),
                child: DesktopResponsiveColumns(
                  primaryFlex: 7,
                  secondaryFlex: 4,
                  columnGap: 24,
                  primary: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 760),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // 1. Personal Camera-Ready QR Code with Centered Profile Avatar
                          profileAsync.when(
                            loading: () => SafiClayContainer(
                              child: SizedBox(
                                height: 280,
                                child: Center(
                                  child: CircularProgressIndicator(
                                      color: AppColors.primary),
                                ),
                              ),
                            ),
                            error: (e, _) => SafiClayContainer(
                              child: Text(AppLocalizations.localizeSystemMessage(
                                  'Unable to load your @SafiTag: $e')),
                            ),
                            data: (profile) {
                              final tag =
                                  profile?.safipayTag.trim().isNotEmpty == true
                                      ? profile!.safipayTag.trim()
                                      : 'safipay_user';
                              final qrAmt = parsePaymentAmount(_qrAmountController.text);
                              final invalidPreset = _qrAmountController.text.trim().isNotEmpty &&
                                  (qrAmt == null || qrAmt > 1000000);
                              final universalPayLink =
                                  SafiDeepLink.buildUniversalPayUrl(
                                tag: tag,
                                amountUsd:
                                    (qrAmt != null && qrAmt > 0) ? qrAmt : null,
                                note: _qrNoteController.text.trim(),
                              );
                              final initials = _initialsFor(profile);
                              final imageUrl = profile?.imageUrl;

                              return SafiClayContainer(
                                radius: 30,
                                padding: const EdgeInsets.all(22),
                                child: Column(
                                  children: [
                                    Wrap(alignment: WrapAlignment.spaceBetween, runSpacing: 6,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.secondarySurface,
                                            borderRadius:
                                                BorderRadius.circular(14),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons.qr_code_scanner_rounded,
                                                size: 15,
                                                color: AppColors.primaryDark,
                                              ),
                                              SizedBox(width: 6),
                                              Text(
                                                AppLocalizations.tr('PERSONAL PAY QR'),
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w800,
                                                  color: AppColors.primaryDark,
                                                  letterSpacing: 0.4,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.successSoft,
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          child: Text(
                                            AppLocalizations.tr('0% FEE'),
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w800,
                                              color: AppColors.success,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 18),

                                    // Floating QR with High Error Correction + Centered Small User Avatar
                                    SafiFloatingMotion(
                                      distance: 5,
                                      child: Container(
                                        padding: const EdgeInsets.all(18),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius:
                                              BorderRadius.circular(28),
                                          border: Border.all(
                                            color: AppColors.secondarySurface,
                                            width: 2.2,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: AppColors.primaryDark
                                                  .withValues(alpha: 0.08),
                                              blurRadius: 24,
                                              offset: const Offset(0, 10),
                                            ),
                                          ],
                                        ),
                                        child: invalidPreset
                                            ? SizedBox.square(dimension: 196, child: Center(child: Text(AppLocalizations.tr('Enter a valid amount to show your QR code.'), textAlign: TextAlign.center)))
                                            : Stack(
                                          alignment: Alignment.center,
                                          children: [
                                            QrImageView(
                                              data: universalPayLink,
                                              version: QrVersions.auto,
                                              errorCorrectionLevel:
                                                  QrErrorCorrectLevel.H,
                                              size: 196,
                                              eyeStyle: QrEyeStyle(
                                                eyeShape: QrEyeShape.circle,
                                                color: AppColors.primaryDark,
                                              ),
                                              dataModuleStyle:
                                                  QrDataModuleStyle(
                                                dataModuleShape:
                                                    QrDataModuleShape.circle,
                                                color: AppColors.primaryDark,
                                              ),
                                            ),
                                            // Small centered circular user profile avatar
                                            Container(
                                              width: 46,
                                              height: 46,
                                              padding: const EdgeInsets.all(3),
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                                shape: BoxShape.circle,
                                                boxShadow: [
                                                  BoxShadow(
                                                    color: AppColors.primaryDark
                                                        .withValues(
                                                            alpha: 0.16),
                                                    blurRadius: 10,
                                                    offset: const Offset(0, 3),
                                                  ),
                                                ],
                                              ),
                                              child: Container(
                                                decoration: BoxDecoration(
                                                  gradient: AppColors.primaryGradient,
                                                  shape: BoxShape.circle,
                                                ),
                                                child: ClipOval(
                                                  child: (imageUrl != null &&
                                                          imageUrl
                                                              .trim()
                                                              .isNotEmpty)
                                                      ? Image.network(
                                                          imageUrl,
                                                          fit: BoxFit.cover,
                                                          errorBuilder:
                                                              (_, __, ___) =>
                                                                  Center(
                                                            child: Text(
                                                              initials,
                                                              style:
                                                                  const TextStyle(
                                                                color: Colors
                                                                    .white,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w800,
                                                                fontSize: 13,
                                                              ),
                                                            ),
                                                          ),
                                                        )
                                                      : Center(
                                                          child: Text(
                                                            initials,
                                                            style:
                                                                const TextStyle(
                                                              color:
                                                                  Colors.white,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w800,
                                                              fontSize: 13,
                                                            ),
                                                          ),
                                                        ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 16),

                                    Text(
                                      '@$tag',
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.primaryDark,
                                          ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      profile?.fullName ?? 'SafiPay Member',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                    const SizedBox(height: 14),

                                    // Optional Amount & Memo Deep Link QR Expander
                                    Align(
                                      alignment: Alignment.center,
                                      child: TextButton.icon(
                                        onPressed: () => setState(
                                          () => _showCustomQrOptions =
                                              !_showCustomQrOptions,
                                        ),
                                        icon: Icon(
                                          _showCustomQrOptions
                                              ? Icons.expand_less_rounded
                                              : Icons.tune_rounded,
                                          size: 18,
                                        ),
                                        label: Text(
                                          _showCustomQrOptions
                                              ? 'Hide QR Amount Options'
                                              : 'Add Preset Amount to Pay Link',
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (_showCustomQrOptions) ...[
                                      Container(
                                        margin:
                                            const EdgeInsets.only(bottom: 14),
                                        padding: const EdgeInsets.all(14),
                                        decoration: BoxDecoration(
                                          color: AppColors.background,
                                          borderRadius:
                                              BorderRadius.circular(18),
                                          border: Border.all(
                                              color: AppColors.border),
                                        ),
                                        child: Column(
                                          children: [
                                            TextField(
                                              controller: _qrAmountController,
                                              onChanged: (_) => setState(() {}),
                                              keyboardType: const TextInputType
                                                  .numberWithOptions(
                                                decimal: true,
                                              ),
                                              decoration: InputDecoration(
                                                errorMaxLines: 2,
                                                errorText: invalidPreset ? 'Use 0.01 to 1000000 with up to 2 decimal places.' : null,
                                                prefixIcon: const Icon(
                                                    Icons.attach_money_rounded),
                                                hintText:
                                                    AppLocalizations.tr('Preset USD amount (optional)'),
                                              ),
                                            ),
                                            const SizedBox(height: 10),
                                            TextField(
                                              controller: _qrNoteController,
                                              onChanged: (_) => setState(() {}),
                                              decoration: InputDecoration(
                                                prefixIcon: Icon(
                                                    Icons.edit_note_rounded),
                                                hintText:
                                                    AppLocalizations.tr('Reference note (optional)'),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],

                                    Row(
                                      children: [
                                        Expanded(
                                          child: _QrActionPill(
                                            icon: Icons.alternate_email_rounded,
                                            label: AppLocalizations.tr('Copy @Tag'),
                                            onTap: () {
                                              Clipboard.setData(
                                                  ClipboardData(text: '@$tag'));
                                              ScaffoldMessenger.of(context)
                                                  .showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                      '@$tag copied to clipboard.'),
                                                ),
                                              );
                                            },
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: _QrActionPill(
                                            icon: Icons.link_rounded,
                                            label: AppLocalizations.tr('Copy Pay Link'),
                                            isPrimary: true,
                                            onTap: invalidPreset ? null : () {
                                              Clipboard.setData(
                                                ClipboardData(
                                                    text: universalPayLink),
                                              );
                                              ScaffoldMessenger.of(context)
                                                  .showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    AppLocalizations.tr('Camera-ready payment link copied.'),
                                                  ),
                                                ),
                                              );
                                            },
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.secondarySurface
                                            .withValues(alpha: 0.72),
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: Text(
                                        AppLocalizations.tr('Scanning this QR with any phone camera launches SafiPay straight to the payment screen with your @SafiTag pre-selected.'),
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: AppColors.textSecondary,
                                          height: 1.4,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 18),

                          // 2. Receive Inbound Channels
                          Row(
                            children: [
                              Expanded(
                                child: SafiClayContainer(
                                  radius: 22,
                                  padding: const EdgeInsets.all(16),
                                  onTap: () =>
                                      context.push('/visa-direct/receive'),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        width: 40,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          color: AppColors.infoSoft,
                                          borderRadius:
                                              BorderRadius.circular(13),
                                        ),
                                        child: Icon(
                                          Icons.credit_score_rounded,
                                          color: AppColors.info,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        AppLocalizations.tr('Visa Direct In'),
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        AppLocalizations.tr('Receive to your card'),
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: SafiClayContainer(
                                  radius: 22,
                                  padding: const EdgeInsets.all(16),
                                  onTap: () => context.push('/funding'),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        width: 40,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          color: AppColors.successSoft,
                                          borderRadius:
                                              BorderRadius.circular(13),
                                        ),
                                        child: Icon(
                                          Icons.account_balance_wallet_outlined,
                                          color: AppColors.success,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        AppLocalizations.tr('USDT / USDC'),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        AppLocalizations.tr('On-chain wallet deposit'),
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 22),

                          // 3. Sleek Claymorphic Request Money Form
                          Text(
                            AppLocalizations.tr('Request Money'),
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            AppLocalizations.tr('Pick a saved contact or type any @SafiTag to send a formal request.'),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 12),

                          recipientsAsync.when(
                            loading: () => const SizedBox.shrink(),
                            error: (_, __) => const SizedBox.shrink(),
                            data: (contacts) {
                              final tagContacts = contacts
                                  .where((c) =>
                                      (c.safiTag ?? '').isNotEmpty ||
                                      (c.email ?? '').isNotEmpty)
                                  .toList();
                              if (tagContacts.isEmpty) {
                                return const SizedBox.shrink();
                              }
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(
                                    height: 44,
                                    child: ListView.separated(
                                      scrollDirection: Axis.horizontal,
                                      itemCount: tagContacts.length,
                                      separatorBuilder: (_, __) =>
                                          const SizedBox(width: 8),
                                      itemBuilder: (ctx, i) {
                                        final c = tagContacts[i];
                                        final idVal =
                                            (c.safiTag ?? c.email ?? '')
                                                .replaceFirst(RegExp(r'^@'), '');
                                        final selected = _payerController.text
                                                .trim()
                                                .toLowerCase() ==
                                            idVal.toLowerCase();
                                        return GestureDetector(
                                          onTap: () {
                                            setState(() =>
                                                _payerController.text = idVal);
                                            _verifyPayer();
                                          },
                                          child: AnimatedContainer(
                                            duration: const Duration(
                                                milliseconds: 160),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 14,
                                              vertical: 8,
                                            ),
                                            decoration: BoxDecoration(
                                              gradient: selected
                                                  ? AppColors.primaryGradient
                                                  : null,
                                              color: selected
                                                  ? null
                                                  : AppColors.surface,
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                              border: Border.all(
                                                color: selected
                                                    ? AppColors.primary
                                                        .withValues(alpha: 0.45)
                                                    : AppColors.border,
                                              ),
                                              boxShadow: selected
                                                  ? AppShadows.clayPrimaryButton
                                                  : AppShadows.claySurface,
                                            ),
                                            child: Center(
                                              child: Text(
                                                '${c.name.split(' ').first} • @$idVal',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                  color: selected
                                                      ? AppColors.onPrimary
                                                      : AppColors.textPrimary,
                                                ),
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                ],
                              );
                            },
                          ),

                          SafiClayContainer(
                            radius: 28,
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppLocalizations.tr('REQUEST FROM'),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textMuted,
                                    letterSpacing: 0.7,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                _ClayInputShell(
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 34,
                                        height: 34,
                                        decoration: BoxDecoration(
                                          color: AppColors.secondarySurface,
                                          borderRadius:
                                              BorderRadius.circular(11),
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
                                          controller: _payerController,
                                          onChanged: (_) => setState(() {
                                            _payerVersion++;
                                            _verifiedPayer = null;
                                            _verifyingPayer = false;
                                          }),
                                          decoration: InputDecoration(
                                            hintText:
                                                AppLocalizations.tr('safi_tag or email address'),
                                            border: InputBorder.none,
                                            enabledBorder: InputBorder.none,
                                            focusedBorder: InputBorder.none,
                                            filled: false,
                                            contentPadding: EdgeInsets.zero,
                                          ),
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: _verifyingPayer
                                            ? null
                                            : _verifyPayer,
                                        child: _verifyingPayer
                                            ? SizedBox(
                                                width: 16,
                                                height: 16,
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color: AppColors.primary,
                                                ),
                                              )
                                            : Text(
                                                AppLocalizations.tr('Verify'),
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  color: AppColors.primary,
                                                ),
                                              ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (_verifiedPayer != null) ...[
                                  const SizedBox(height: 10),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 9,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.successSoft,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.verified_rounded,
                                          size: 18,
                                          color: AppColors.success,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            '${_verifiedPayer!['full_name']} (@${_verifiedPayer!['safipay_tag']})',
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.primaryDark,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 18),
                                Text(
                                  AppLocalizations.tr('AMOUNT TO REQUEST (USD)'),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textMuted,
                                    letterSpacing: 0.7,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                _ClayInputShell(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 8,
                                  ),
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
                                          controller: _amountController,
                                          keyboardType: const TextInputType
                                              .numberWithOptions(
                                            decimal: true,
                                          ),
                                          style: TextStyle(
                                            fontSize: 28,
                                            fontWeight: FontWeight.w900,
                                            color: AppColors.primaryDark,
                                            fontFeatures: [
                                              FontFeature.tabularFigures()
                                            ],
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
                                  children: _quickAmounts.map((amt) {
                                    return Expanded(
                                      child: Padding(
                                        padding: EdgeInsets.only(
                                          right:
                                              amt == _quickAmounts.last ? 0 : 8,
                                        ),
                                        child: GestureDetector(
                                          onTap: () => setState(() =>
                                              _amountController.text = amt),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                                vertical: 9),
                                            decoration: BoxDecoration(
                                              color: _amountController.text
                                                          .trim() ==
                                                      amt
                                                  ? AppColors.primaryDark
                                                  : AppColors.secondarySurface,
                                              borderRadius:
                                                  BorderRadius.circular(13),
                                            ),
                                            child: Center(
                                              child: Text(
                                                '\$$amt',
                                                style: TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: _amountController.text
                                                              .trim() ==
                                                          amt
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
                                Text(
                                  AppLocalizations.tr('NOTE (OPTIONAL)'),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textMuted,
                                    letterSpacing: 0.7,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                _ClayInputShell(
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.edit_note_rounded,
                                        color: AppColors.primary,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: TextField(
                                          controller: _noteController,
                                          decoration: InputDecoration(
                                            hintText:
                                                AppLocalizations.tr('Dinner split, invoice, family support'),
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
                                const SizedBox(height: 18),
                                SafiClayButton(
                                  label: AppLocalizations.tr('Send Payment Request'),
                                  icon: Icons.request_quote_rounded,
                                  isLoading: _submittingRequest,
                                  onPressed: _sendPaymentRequest,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),

                          // 4. Payment Requests Activity
                          Text(
                            AppLocalizations.tr('Payment Requests'),
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 12),
                          requestsAsync.when(
                            loading: () => Center(
                              child: Padding(
                                padding: EdgeInsets.all(20),
                                child: CircularProgressIndicator(
                                    color: AppColors.primary),
                              ),
                            ),
                            error: (e, _) => SafiClayContainer(
                              child: Text(AppLocalizations.localizeSystemMessage(
                                  'Could not load payment requests: $e')),
                            ),
                            data: (requests) {
                              if (requests.isEmpty) {
                                return SafiClayContainer(
                                  padding: const EdgeInsets.all(22),
                                  child: Column(
                                    children: [
                                      Icon(
                                        Icons.mark_email_read_outlined,
                                        size: 36,
                                        color: AppColors.textMuted,
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        AppLocalizations.tr('No payment requests yet'),
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium
                                            ?.copyWith(
                                                fontWeight: FontWeight.w700),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        AppLocalizations.tr('Requests you send or receive appear here in real time.'),
                                        textAlign: TextAlign.center,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      ),
                                    ],
                                  ),
                                );
                              }

                              return Column(
                                children: requests.map((req) {
                                  final isIncoming =
                                      req.payerId == currentUserId;
                                  final isPending = req.status == 'PENDING';
                                  final busy = _processingRequestId == req.id;

                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: SafiClayContainer(
                                      radius: 22,
                                      padding: const EdgeInsets.all(16),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Container(
                                                width: 40,
                                                height: 40,
                                                decoration: BoxDecoration(
                                                  color: isIncoming
                                                      ? AppColors.warningSoft
                                                      : AppColors
                                                          .secondarySurface,
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                ),
                                                child: Icon(
                                                  isIncoming
                                                      ? Icons
                                                          .notifications_active_outlined
                                                      : Icons
                                                          .call_received_rounded,
                                                  color: isIncoming
                                                      ? AppColors.warning
                                                      : AppColors.primaryDark,
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      isIncoming
                                                          ? 'Incoming Request'
                                                          : 'Requested from @${req.payerSafiTag}',
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        fontSize: 14,
                                                      ),
                                                    ),
                                                    Text(
                                                      req.note?.isNotEmpty ==
                                                              true
                                                          ? req.note!
                                                          : AppFormatters
                                                              .shortDate(req
                                                                  .createdAt),
                                                      style: Theme.of(context)
                                                          .textTheme
                                                          .bodySmall,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.end,
                                                children: [
                                                  Text(
                                                    AppFormatters.usd(
                                                        req.amount),
                                                    style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      fontSize: 15,
                                                      color:
                                                          AppColors.primaryDark,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 4),
                                                  _RequestStatusPill(
                                                      status: req.status),
                                                ],
                                              ),
                                            ],
                                          ),
                                          if (isPending && isIncoming) ...[
                                            const SizedBox(height: 14),
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: SafiClayButton(
                                                    label: AppLocalizations.tr('Pay Now'),
                                                    isLoading: busy,
                                                    onPressed: busy
                                                        ? null
                                                        : () =>
                                                            _handleIncomingRequestAction(
                                                              req,
                                                              'PAY',
                                                            ),
                                                  ),
                                                ),
                                                const SizedBox(width: 10),
                                                SizedBox(
                                                  width: 110,
                                                  child: SafiClayButton(
                                                    label: AppLocalizations.tr('Decline'),
                                                    isSecondary: true,
                                                    onPressed: busy
                                                        ? null
                                                        : () =>
                                                            _handleIncomingRequestAction(
                                                              req,
                                                              'DECLINED',
                                                            ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ] else if (isPending &&
                                              !isIncoming) ...[
                                            const SizedBox(height: 10),
                                            Align(
                                              alignment: Alignment.centerRight,
                                              child: TextButton(
                                                onPressed: busy
                                                    ? null
                                                    : () =>
                                                        _handleIncomingRequestAction(
                                                          req,
                                                          'CANCELLED',
                                                        ),
                                                style: TextButton.styleFrom(
                                                  foregroundColor:
                                                      AppColors.error,
                                                ),
                                                child: Text(
                                                    AppLocalizations.tr('Cancel Request')),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  );
                                }).toList(),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  secondary: isDesktopAppViewport(context)
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SafiClayContainer(
                              radius: 24,
                              padding: const EdgeInsets.all(22),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(AppLocalizations.tr('Receive with confidence'),
                                      style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w800)),
                                  SizedBox(height: 8),
                                  Text(
                                      AppLocalizations.tr('Share your personal payment QR or create a request when you need to collect a specific amount.'),
                                      style: TextStyle(
                                          color: AppColors.textSecondary,
                                          height: 1.5)),
                                  SizedBox(height: 22),
                                  _ReceiveGuidanceRow(
                                      icon: Icons.qr_code_2_rounded,
                                      title: AppLocalizations.tr('Share your QR'),
                                      subtitle:
                                          AppLocalizations.tr('Let someone scan to open your SafiPay payment link.')),
                                  SizedBox(height: 16),
                                  _ReceiveGuidanceRow(
                                      icon: Icons.request_quote_outlined,
                                      title: AppLocalizations.tr('Request a payment'),
                                      subtitle:
                                          'Send a request to a SafiPay recipient and track its status.'),
                                  SizedBox(height: 16),
                                  _ReceiveGuidanceRow(
                                      icon: Icons.notifications_active_outlined,
                                      title: AppLocalizations.tr('Track updates'),
                                      subtitle:
                                          'Payment requests and incoming activity are listed on this page.'),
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
                                    Icon(Icons.lock_outline_rounded,
                                        color: AppColors.primaryDark),
                                    SizedBox(width: 12),
                                    Expanded(
                                        child: Text(
                                            AppLocalizations.tr('Only share payment details with people you trust.'),
                                            style: TextStyle(
                                                color: AppColors.primaryDark,
                                                fontWeight: FontWeight.w600,
                                                height: 1.4)))
                                  ]),
                            ),
                          ],
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReceiveGuidanceRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _ReceiveGuidanceRow({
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

class _ClayInputShell extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const _ClayInputShell({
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
        border: Border.all(
          color: AppColors.border,
          width: 1.3,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryDark.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _QrActionPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isPrimary;
  final VoidCallback? onTap;

  const _QrActionPill({
    required this.icon,
    required this.label,
    this.isPrimary = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onTap,
      style: TextButton.styleFrom(
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        foregroundColor: isPrimary ? AppColors.onPrimary : AppColors.primaryDark,
        backgroundColor: isPrimary ? AppColors.primary : AppColors.secondarySurface,
        disabledBackgroundColor: AppColors.border,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      icon: Icon(icon, size: 16),
      label: Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _RequestStatusPill extends StatelessWidget {
  final String status;

  const _RequestStatusPill({required this.status});

  @override
  Widget build(BuildContext context) {
    final upper = status.toUpperCase();
    Color bg;
    Color fg;
    switch (upper) {
      case 'PAID':
        bg = AppColors.successSoft;
        fg = AppColors.success;
        break;
      case 'DECLINED':
      case 'CANCELLED':
        bg = AppColors.errorSoft;
        fg = AppColors.error;
        break;
      default:
        bg = AppColors.warningSoft;
        fg = AppColors.warning;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        upper,
        style: TextStyle(
          color: fg,
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
