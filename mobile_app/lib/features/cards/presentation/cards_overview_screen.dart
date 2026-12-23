// ==============================================================================
// SCREENS 37, 43, 44, 45 & 48: CLAYMORPHIC CARDS CONSOLE, LOAD/UNLOAD & CONTROLS
// File: lib/features/cards/presentation/cards_overview_screen.dart
// ==============================================================================

import 'package:safipay_app/core/utils/payment_amount.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/api/supabase_service.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/security/app_security.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/models.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/desktop_app_shell.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';
import 'card_crypto_deposit_screen.dart';
import 'three_ds_challenge_screen.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../shared/widgets/app_back_navigation_scope.dart';

class CardsOverviewScreen extends ConsumerStatefulWidget {
  const CardsOverviewScreen({super.key});

  @override
  ConsumerState<CardsOverviewScreen> createState() =>
      _CardsOverviewScreenState();
}

class _CardsOverviewScreenState extends ConsumerState<CardsOverviewScreen> {
  int _selectedCardIndex = 0;
  bool _revealed = false;
  String? _pan;
  String? _cvv;
  String? _expiry;
  int _secondsLeft = 30;
  Timer? _maskTimer;
  bool _busy = false;

  Future<bool> _reauthenticate(String reason) async {
    final bioEnabled = await AppSecurity.isBiometricsEnabled();
    if (bioEnabled) {
      final ok = await AppSecurity.authenticateWithBiometrics(reason: reason);
      if (ok) return true;
    }

    if (!mounted) return false;
    final pinCtrl = TextEditingController();
    String? pinError;

    final verified = await showModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          return Container(
            padding: EdgeInsets.fromLTRB(
              22,
              14,
              22,
              26 + bottomInset + MediaQuery.of(ctx).padding.bottom,
            ),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
            ),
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
                const SizedBox(height: 16),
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
                        Icons.shield_outlined,
                        color: AppColors.onPrimary,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppLocalizations.tr('Security Verification'),
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            reason,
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
                const SizedBox(height: 18),
                if (pinError != null) ...[
                  SafiErrorBanner(message: pinError!),
                  const SizedBox(height: 12),
                ],
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.border),
                    boxShadow: AppShadows.claySurface,
                  ),
                  child: TextField(
                    controller: pinCtrl,
                    obscureText: true,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 8,
                    ),
                    decoration: const InputDecoration(
                      hintText: '••••••',
                      counterText: '',
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: SafiClayButton(
                        label: AppLocalizations.tr('Cancel'),
                        isSecondary: true,
                        onPressed: () => Navigator.pop(ctx, false),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SafiClayButton(
                        label: AppLocalizations.tr('Verify PIN'),
                        icon: Icons.verified_user_outlined,
                        onPressed: () async {
                          final valid =
                              await AppSecurity.verifyPin(pinCtrl.text.trim());
                          if (!valid) {
                            setSheetState(
                              () => pinError = 'Incorrect 6-digit PIN.',
                            );
                            return;
                          }
                          if (ctx.mounted) Navigator.pop(ctx, true);
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
    pinCtrl.dispose();
    return verified == true;
  }

  Future<void> _toggleReveal(VirtualCardModel card) async {
    if (_revealed) {
      _maskNow();
      return;
    }

    final ok =
        await _reauthenticate('Verify identity to reveal card PAN and CVV');
    if (!ok) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.tr('PIN or biometric authentication is required.')),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => _busy = true);
    try {
      final data =
          await SupabaseService().revealCardDetailsDirectPanToken(card.id);
      final rawExpYear = data['expiryYear']?.toString() ?? card.expiryYear;
      final expShort = rawExpYear.length >= 2
          ? rawExpYear.substring(rawExpYear.length - 2)
          : rawExpYear;
      final expMonth =
          (data['expiryMonth']?.toString() ?? card.expiryMonth).padLeft(2, '0');
      final ttl = (data['expires_in'] as num?)?.toInt() ?? 60;
      setState(() {
        _revealed = true;
        _pan = data['pan']?.toString();
        _cvv = data['cvv']?.toString();
        _expiry = '$expMonth/$expShort';
        _secondsLeft = ttl;
      });
      _maskTimer?.cancel();
      _maskTimer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (_secondsLeft > 1) {
          setState(() => _secondsLeft--);
        } else {
          _maskNow();
        }
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppException.readable(e)),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _maskNow() {
    _maskTimer?.cancel();
    setState(() {
      _revealed = false;
      _pan = null;
      _cvv = null;
      _expiry = null;
      _secondsLeft = 30;
    });
  }

  Future<void> _toggleFreeze(VirtualCardModel card) async {
    setState(() => _busy = true);
    try {
      await SupabaseService().invokeCardAction(
          card.isFrozen ? 'unfreeze' : 'freeze', {'cardId': card.id});
      refreshAllFinancialData(ref);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            card.isFrozen
                ? 'Card unfrozen and ready for transactions'
                : 'Card frozen successfully',
          ),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppException.readable(e)),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showLoadUnloadSheet(
    VirtualCardModel card, {
    required bool isLoad,
  }) async {
    final walletUsd =
        ref.read(walletSummaryProvider).valueOrNull?.usdAvailable ?? 0.0;
    final cardUsd = card.cardBalanceUsd;

    final resultMsg = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _LoadUnloadClaySheet(
        card: card,
        initialIsLoad: isLoad,
        walletBalanceUsd: walletUsd,
        cardBalanceUsd: cardUsd,
        onExecute: (activeIsLoad, amountUsd, idempotencyKey) async {
          await SupabaseService().invokeCardAction(
            activeIsLoad ? 'load' : 'unload',
            {
              'cardId': card.id,
              'amountUsd': amountUsd,
              'idempotencyKey': idempotencyKey,
            },
          );
          refreshAllFinancialData(ref);
          return activeIsLoad
              ? 'Loaded ${AppFormatters.usd(amountUsd)} to Visa •••• ${card.last4}'
              : 'Unloaded ${AppFormatters.usd(amountUsd)} back to your USD wallet';
        },
      ),
    );

    if (resultMsg != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(resultMsg),
          backgroundColor: AppColors.success,
        ),
      );
    }
  }

  Future<void> _confirmCloseCard(VirtualCardModel card) async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.fromLTRB(
          22,
          14,
          22,
          26 + MediaQuery.of(ctx).padding.bottom,
        ),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        ),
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
            Center(
              child: Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: AppColors.errorSoft,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: AppShadows.claySurface,
                ),
                child: Icon(
                  Icons.warning_amber_rounded,
                  color: AppColors.error,
                  size: 30,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              AppLocalizations.localizeSystemMessage(
                  'Close Visa •••• ${card.last4} Permanently?'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              AppLocalizations.tr(
                  'Permanent closure deactivates this virtual Visa card immediately and stops future \$2/mo cardholder fees. Unload any remaining card balance back to your wallet first.'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: SafiClayButton(
                    label: AppLocalizations.tr('Keep Card'),
                    isSecondary: true,
                    onPressed: () => Navigator.pop(ctx, false),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SafiClayButton(
                    label: AppLocalizations.tr('Close Card'),
                    isDanger: true,
                    icon: Icons.delete_forever_rounded,
                    onPressed: () => Navigator.pop(ctx, true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    if (confirmed != true) return;

    setState(() => _busy = true);
    try {
      await SupabaseService().invokeCardAction('close', {'cardId': card.id});
      refreshAllFinancialData(ref);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.tr('Card permanently closed.')),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppException.readable(e)),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _maskTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cardsAsync = ref.watch(virtualCardsProvider);
    final profile = ref.watch(userProfileProvider).valueOrNull;
    final wallet = ref.watch(walletSummaryProvider).valueOrNull;
    final pendingChallenges =
        (ref.watch(pendingThreeDsChallengesProvider).valueOrNull ?? [])
            .where((c) => c.isPendingAction)
            .toList();
    final cards = cardsAsync.valueOrNull ?? [];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(leading: const SafiBackButton(), 
        title: Text(AppLocalizations.tr('My Cards')),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 12),
            child: GestureDetector(
              onTap: () => context.push('/cards/order'),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: AppColors.secondarySurface,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: AppShadows.claySurface,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.add_card_rounded,
                      color: AppColors.primaryDark,
                      size: 16,
                    ),
                    SizedBox(width: 5),
                    Text(
                      AppLocalizations.tr('New Card'),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: cardsAsync.isLoading
            ? Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              )
            : cards.isEmpty
                ? Padding(
                    padding: const EdgeInsets.only(bottom: 115),
                    child: SafiEmptyState(
                      illustration: SafiIllustrationType.onboardingCard,
                      title: AppLocalizations.tr('No Virtual Visa Cards Yet'),
                      subtitle:
                          AppLocalizations.tr('Issue your international SafiPay Virtual Visa Card for online checkout, subscriptions, and global commerce.'),
                      actionLabel: AppLocalizations.tr('Get Your Virtual Card'),
                      onAction: () => context.push('/cards/order'),
                    ),
                  )
                : RefreshIndicator(
                    color: AppColors.primary,
                    onRefresh: () async {
                      await SupabaseService().syncAllActiveCards(force: true);
                      refreshAllFinancialData(ref);
                    },
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(
                        isDesktopAppViewport(context) ? 28 : 20,
                        isDesktopAppViewport(context) ? 22 : 14,
                        isDesktopAppViewport(context) ? 28 : 20,
                        isDesktopAppViewport(context) ? 36 : 140,
                      ),
                      child: Builder(
                        builder: (context) {
                          if (_selectedCardIndex >= cards.length) {
                            _selectedCardIndex = 0;
                          }
                          final card = cards[_selectedCardIndex];
                          final isDesktop = isDesktopAppViewport(context);

                          final cardShowcaseSection = Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // SafiPay Obsidian & Platinum Virtual Visa Card
                              SafiFloatingMotion(
                                distance: 4.5,
                                child: SafiVisaCardWidget(
                                  card: card,
                                  cardholderName:
                                      profile?.fullName ?? 'SAFIPAY MEMBER',
                                  showFullDetails: _revealed,
                                  revealedPan: _pan,
                                  revealedCvv: _cvv,
                                  revealedExpiry: _expiry,
                                ),
                              ),
                              const SizedBox(height: 16),

                              // Claymorphic Card Balance & Wallet Float Strip
                              SafiClayContainer(
                                radius: 24,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 15,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 42,
                                      height: 42,
                                      decoration: BoxDecoration(
                                        gradient: AppColors.primaryGradient,
                                        borderRadius: BorderRadius.circular(14),
                                        boxShadow: AppShadows.clayPrimaryButton,
                                      ),
                                      child: Icon(
                                        Icons.account_balance_wallet_rounded,
                                        color: AppColors.onPrimary,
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
                                            AppLocalizations.tr('CARD FLOAT BALANCE'),
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w800,
                                              color: AppColors.textMuted,
                                              letterSpacing: 0.7,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            AppFormatters.usd(
                                              card.cardBalanceUsd,
                                            ),
                                            style: TextStyle(
                                              fontSize: 20,
                                              fontWeight: FontWeight.w900,
                                              color: AppColors.primaryDark,
                                              fontFeatures: [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        SafiStatusBadge.fromStatus(card.status),
                                        const SizedBox(height: 4),
                                        Text(
                                          AppLocalizations.localizeSystemMessage(
                                              'Wallet: ${AppFormatters.usd(wallet?.usdAvailable ?? 0)}'),
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),

                              // Claymorphic Quick Actions Dock (Load | Unload | Reveal | Freeze)
                              Row(
                                children: [
                                  Expanded(
                                    child: _CardActionPill(
                                      icon: Icons.add_card_rounded,
                                      label: AppLocalizations.tr('Load'),
                                      isPrimaryAccent: true,
                                      onTap: card.isClosed || _busy
                                          ? null
                                          : () => _showLoadUnloadSheet(
                                                card,
                                                isLoad: true,
                                              ),
                                    ),
                                  ),
                                  const SizedBox(width: 9),
                                  Expanded(
                                    child: _CardActionPill(
                                      icon: Icons.south_west_rounded,
                                      label: AppLocalizations.tr('Unload'),
                                      onTap: card.isClosed || _busy
                                          ? null
                                          : () => _showLoadUnloadSheet(
                                                card,
                                                isLoad: false,
                                              ),
                                    ),
                                  ),
                                  const SizedBox(width: 9),
                                  Expanded(
                                    child: _CardActionPill(
                                      icon: _revealed
                                          ? Icons.visibility_off_rounded
                                          : Icons.visibility_rounded,
                                      label: _revealed
                                          ? 'Mask (${_secondsLeft}s)'
                                          : 'Reveal',
                                      isActive: _revealed,
                                      onTap: card.isClosed || _busy
                                          ? null
                                          : () => _toggleReveal(card),
                                    ),
                                  ),
                                  const SizedBox(width: 9),
                                  Expanded(
                                    child: _CardActionPill(
                                      icon: card.isFrozen
                                          ? Icons.lock_open_rounded
                                          : Icons.ac_unit_rounded,
                                      label:
                                          card.isFrozen ? 'Unfreeze' : 'Freeze',
                                      isDanger: card.isFrozen,
                                      onTap: card.isClosed || _busy
                                          ? null
                                          : () => _toggleFreeze(card),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              SafiClayContainer(
                                onTap: card.isClosed
                                    ? null
                                    : () async {
                                        await Navigator.of(
                                          context,
                                          rootNavigator: true,
                                        ).push(
                                          MaterialPageRoute<void>(
                                            builder: (_) =>
                                                CardCryptoDepositScreen(
                                              card: card,
                                            ),
                                          ),
                                        );
                                        if (!mounted) return;
                                        await SupabaseService()
                                            .syncCardWithProvider(card.id,
                                                force: true);
                                        if (mounted) {
                                          refreshAllFinancialData(ref);
                                        }
                                      },
                                color: AppColors.secondarySurface,
                                borderColor: AppColors.primary
                                    .withValues(alpha: 0.25),
                                radius: 18,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 12),
                                child: Row(
                                  children: [
                                    Icon(Icons.qr_code_2_rounded,
                                        color: AppColors.primary, size: 22),
                                    SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            AppLocalizations.tr('Direct Crypto Deposit to Card'),
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w800,
                                              color: AppColors.primaryDark,
                                            ),
                                          ),
                                          Text(
                                            AppLocalizations.tr('Polygon, BNB, Base, Solana, Tron & Stellar'),
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Icon(AppLocalizations.chevronForward(context),
                                        color: AppColors.primary),
                                  ],
                                ),
                              ),

                              if (_revealed && _pan != null) ...[
                                const SizedBox(height: 16),
                                SafiClayContainer(
                                  radius: 24,
                                  color: AppColors.secondarySurface,
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            AppLocalizations.tr('SENSITIVE DETAILS REVEALED'),
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w800,
                                              color: AppColors.primaryDark,
                                              letterSpacing: 0.6,
                                            ),
                                          ),
                                          SafiStatusBadge(
                                            label: AppLocalizations.localizeSystemMessage(
                                                'Auto-mask ${_secondsLeft}s'),
                                            textColor: AppColors.primaryDark,
                                            bgColor: AppColors.surface,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: SafiClayButton(
                                              label: AppLocalizations.tr('Copy Card Number'),
                                              icon: Icons.copy_rounded,
                                              onPressed: () {
                                                Clipboard.setData(
                                                  ClipboardData(text: _pan!),
                                                );
                                                ScaffoldMessenger.of(context)
                                                    .showSnackBar(
                                                  SnackBar(
                                                    content: Text(
                                                      AppLocalizations.tr('Card number copied to clipboard'),
                                                    ),
                                                    backgroundColor:
                                                        AppColors.success,
                                                  ),
                                                );
                                              },
                                            ),
                                          ),
                                          if (_cvv != null) ...[
                                            const SizedBox(width: 10),
                                            SizedBox(
                                              width: 112,
                                              child: SafiClayButton(
                                                label: 'CVV',
                                                icon:
                                                    Icons.lock_outline_rounded,
                                                isSecondary: true,
                                                onPressed: () {
                                                  Clipboard.setData(
                                                    ClipboardData(text: _cvv!),
                                                  );
                                                  ScaffoldMessenger.of(context)
                                                      .showSnackBar(
                                                    SnackBar(
                                                      content: Text(
                                                        AppLocalizations.tr('CVV copied to clipboard'),
                                                      ),
                                                      backgroundColor:
                                                          AppColors.success,
                                                    ),
                                                  );
                                                },
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          );

                          final cardManagementSection = Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // 60-Day / $200 Activity Monitor Clay Card
                              SafiClayContainer(
                                radius: 24,
                                padding: const EdgeInsets.all(18),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            AppLocalizations.tr('60-Day Qualifying Activity'),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 14.5,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: card.cumulative60dVolume >=
                                                    200
                                                ? AppColors.successSoft
                                                : AppColors.secondarySurface,
                                            borderRadius:
                                                BorderRadius.circular(11),
                                          ),
                                          child: Text(
                                            '${AppFormatters.usd(card.cumulative60dVolume)} / \$200.00',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 12,
                                              color: card.cumulative60dVolume >=
                                                      200
                                                  ? AppColors.success
                                                  : AppColors.primaryDark,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: LinearProgressIndicator(
                                        value: card.activityProgress,
                                        minHeight: 10,
                                        backgroundColor:
                                            AppColors.secondarySurface,
                                        color: card.cumulative60dVolume >= 200
                                            ? AppColors.success
                                            : AppColors.primary,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      AppLocalizations.tr(
                                          'Maintain at least \$200 in qualifying activity every 60 consecutive days to keep this card active.'),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                        height: 1.4,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 22),

                              // Professional Claymorphic Bottom Control Center
                              Padding(
                                padding: EdgeInsetsDirectional.only(start: 4, bottom: 10),
                                child: Text(
                                  AppLocalizations.tr('CARD CONTROLS & SECURITY'),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textMuted,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ),
                              _ClayCardControlTile(
                                icon: Icons.visibility_rounded,
                                title: AppLocalizations.tr('Show virtual card number'),
                                subtitle:
                                    AppLocalizations.tr('Biometric or PIN verification • 30s auto-mask'),
                                trailing: _ClayTogglePill(
                                  value: _revealed,
                                  activeColor: AppColors.primary,
                                ),
                                onTap: card.isClosed || _busy
                                    ? null
                                    : () => _toggleReveal(card),
                              ),
                              const SizedBox(height: 12),
                              _ClayCardControlTile(
                                icon: Icons.lock_outline_rounded,
                                title: AppLocalizations.tr('Freeze virtual card'),
                                subtitle: card.isFrozen
                                    ? 'Currently frozen — tap to resume payments'
                                    : 'Instantly pause new online & merchant charges',
                                iconBg: card.isFrozen
                                    ? AppColors.errorSoft
                                    : AppColors.secondarySurface,
                                iconColor: card.isFrozen
                                    ? AppColors.error
                                    : AppColors.primaryDark,
                                trailing: _ClayTogglePill(
                                  value: card.isFrozen,
                                  activeColor: AppColors.error,
                                ),
                                onTap: card.isClosed || _busy
                                    ? null
                                    : () => _toggleFreeze(card),
                              ),
                              const SizedBox(height: 12),
                              _ClayCardControlTile(
                                icon: Icons.receipt_long_rounded,
                                title: AppLocalizations.tr('Card Transaction History'),
                                subtitle:
                                    AppLocalizations.tr('Authorizations, settlements & declined checks'),
                                onTap: () =>
                                    context.push('/cards/transactions'),
                              ),
                              const SizedBox(height: 12),
                              _ClayCardControlTile(
                                icon: Icons.download_rounded,
                                title: AppLocalizations.tr('Receive via Visa Direct'),
                                subtitle:
                                    AppLocalizations.tr('Accept push-to-card deposits using your 16-digit card'),
                                onTap: () =>
                                    context.push('/visa-direct/receive'),
                              ),
                              if (!card.isClosed) ...[
                                const SizedBox(height: 14),
                                _ClayCardControlTile(
                                  icon: Icons.delete_outline_rounded,
                                  title: AppLocalizations.tr('Close Card Permanently'),
                                  subtitle:
                                      AppLocalizations.tr('Deactivate card forever & stop monthly fees'),
                                  isDanger: true,
                                  onTap: _busy
                                      ? null
                                      : () => _confirmCloseCard(card),
                                ),
                              ],
                            ],
                          );

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (cards.length > 1) ...[
                                SizedBox(
                                  height: 44,
                                  child: ListView.separated(
                                    scrollDirection: Axis.horizontal,
                                    itemCount: cards.length,
                                    separatorBuilder: (_, __) =>
                                        const SizedBox(width: 10),
                                    itemBuilder: (_, i) {
                                      final active = i == _selectedCardIndex;
                                      return GestureDetector(
                                        onTap: () {
                                          _maskNow();
                                          setState(
                                              () => _selectedCardIndex = i);
                                        },
                                        child: AnimatedContainer(
                                          duration:
                                              const Duration(milliseconds: 180),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 10,
                                          ),
                                          decoration: BoxDecoration(
                                            gradient: active
                                                ? AppColors.primaryGradient
                                                : null,
                                            color: active
                                                ? null
                                                : AppColors.surface,
                                            borderRadius:
                                                BorderRadius.circular(16),
                                            boxShadow: active
                                                ? AppShadows.clayPrimaryButton
                                                : AppShadows.claySurface,
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons.credit_card_rounded,
                                                size: 15,
                                                color: active
                                                    ? AppColors.onPrimary
                                                    : AppColors.primaryDark,
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                '•••• ${cards[i].last4}',
                                                style: TextStyle(
                                                  color: active
                                                      ? AppColors.onPrimary
                                                      : AppColors.textPrimary,
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 12.5,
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

                              // Priority 3-D Secure Verification Banner
                              if (pendingChallenges.isNotEmpty) ...[
                                SafiClayContainer(
                                  onTap: () => Navigator.of(
                                    context,
                                    rootNavigator: true,
                                  ).push(
                                    MaterialPageRoute<void>(
                                      fullscreenDialog: true,
                                      builder: (_) => ThreeDsChallengeScreen(
                                        challenge: pendingChallenges.first,
                                        cardLast4: card.last4,
                                      ),
                                    ),
                                  ),
                                  color: AppColors.warningSoft,
                                  borderColor:
                                      AppColors.warning.withValues(alpha: 0.45),
                                  radius: 22,
                                  padding: const EdgeInsets.all(14),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 42,
                                        height: 42,
                                        decoration: BoxDecoration(
                                          color: AppColors.warning
                                              .withValues(alpha: 0.16),
                                          borderRadius:
                                              BorderRadius.circular(14),
                                        ),
                                        child: Icon(
                                          Icons.shield_rounded,
                                          color: AppColors.warning,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              AppLocalizations.tr('3-D Secure Approval Needed'),
                                              style: TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 13.5,
                                                color: AppColors.textPrimary,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${pendingChallenges.first.merchant} • ${pendingChallenges.first.amount.toStringAsFixed(2)} ${pendingChallenges.first.currency}',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: AppColors.textSecondary,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Icon(
                                        Icons.chevron_right_rounded,
                                        color: AppColors.warning,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 14),
                              ],

                              // Blocked / Expired Warning Banner
                              if (card.isBlocked || card.isExpired) ...[
                                SafiClayContainer(
                                  color: AppColors.errorSoft,
                                  radius: 22,
                                  padding: const EdgeInsets.all(14),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.gpp_maybe_rounded,
                                        color: AppColors.error,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          card.isBlocked
                                              ? 'This card was blocked by the card processor (velocity or security rule). Contact SafiPay Support to review.'
                                              : 'This virtual card has expired and can no longer be used for purchases.',
                                          style: TextStyle(
                                            color: AppColors.error,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 14),
                              ],

                              // Frozen Warning Banner (Screen 45)
                              if (card.isFrozen) ...[
                                SafiClayContainer(
                                  color: AppColors.errorSoft,
                                  radius: 22,
                                  padding: const EdgeInsets.all(14),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.ac_unit_rounded,
                                        color: AppColors.error,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          AppLocalizations.tr('This card is temporarily frozen. All transactions are paused.'),
                                          style: TextStyle(
                                            color: AppColors.error,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: _busy
                                            ? null
                                            : () => _toggleFreeze(card),
                                        child: Text(
                                          AppLocalizations.tr('Unfreeze'),
                                          style: TextStyle(
                                            color: AppColors.error,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),
                              ],

                              if (isDesktop)
                                DesktopResponsiveColumns(
                                  primaryFlex: 5,
                                  secondaryFlex: 6,
                                  columnGap: 24,
                                  primary: cardShowcaseSection,
                                  secondary: cardManagementSection,
                                )
                              else ...[
                                cardShowcaseSection,
                                const SizedBox(height: 18),
                                cardManagementSection,
                              ],
                              const SizedBox(height: 20),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
      ),
    );
  }
}

/// Stunning 3D Claymorphic Quick Action Pad (Load, Unload, Reveal, Freeze)
class _CardActionPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool isPrimaryAccent;
  final bool isActive;
  final bool isDanger;

  const _CardActionPill({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isPrimaryAccent = false,
    this.isActive = false,
    this.isDanger = false,
  });

  @override
  Widget build(BuildContext context) {
    final useGradient = isPrimaryAccent || isActive;
    final bgColor = isDanger ? AppColors.errorSoft : AppColors.surface;

    return SafiClayContainer(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
      radius: 22,
      color: bgColor,
      child: Column(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              gradient: useGradient
                  ? AppColors.primaryGradient
                  : null,
              color: useGradient
                  ? null
                  : (isDanger ? AppColors.errorSoft : AppColors.secondarySurface),
              borderRadius: BorderRadius.circular(14),
              boxShadow: useGradient ? AppShadows.clayPrimaryButton : null,
            ),
            child: Icon(
              icon,
              color: useGradient
                  ? AppColors.onPrimary
                  : (isDanger ? AppColors.error : AppColors.primaryDark),
              size: 20,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: isDanger ? AppColors.error : AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Elevated 3D Claymorphic Control Card for Bottom Card Settings
class _ClayCardControlTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final Color? iconBg;
  final Color? iconColor;
  final bool isDanger;
  final VoidCallback? onTap;

  const _ClayCardControlTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.iconBg,
    this.iconColor,
    this.isDanger = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SafiClayContainer(
      onTap: onTap,
      radius: 22,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      color: isDanger ? AppColors.errorSoft : AppColors.surface,
      borderColor: isDanger
          ? AppColors.error.withValues(alpha: 0.25)
          : AppColors.border,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: iconBg ??
                  (isDanger ? AppColors.errorSoft : AppColors.secondarySurface),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(
              icon,
              color: iconColor ??
                  (isDanger ? AppColors.error : AppColors.primaryDark),
              size: 21,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                    color: isDanger ? AppColors.error : AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: isDanger
                        ? AppColors.error.withValues(alpha: 0.8)
                        : AppColors.textSecondary,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          trailing ??
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: isDanger ? AppColors.errorSoft : AppColors.background,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  Icons.chevron_right_rounded,
                  size: 19,
                  color: isDanger ? AppColors.error : AppColors.primaryDark,
                ),
              ),
        ],
      ),
    );
  }
}

/// Custom Claymorphic Animated Toggle Pill
class _ClayTogglePill extends StatelessWidget {
  final bool value;
  final Color activeColor;

  const _ClayTogglePill({required this.value, required this.activeColor});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: 50,
      height: 28,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: value ? activeColor : AppColors.border,
        borderRadius: BorderRadius.circular(16),
        boxShadow: value ? AppShadows.clayPrimaryButton : null,
      ),
      child: AnimatedAlign(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        alignment: value
            ? AlignmentDirectional.centerEnd
            : AlignmentDirectional.centerStart,
        child: Container(
          width: 22,
          height: 22,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }
}

/// Flagship Claymorphic Load / Unload Bidirectional Transfer Sheet
class _LoadUnloadClaySheet extends StatefulWidget {
  final VirtualCardModel card;
  final bool initialIsLoad;
  final double walletBalanceUsd;
  final double cardBalanceUsd;
  final Future<String> Function(
    bool isLoad,
    double amountUsd,
    String idempotencyKey,
  ) onExecute;

  const _LoadUnloadClaySheet({
    required this.card,
    required this.initialIsLoad,
    required this.walletBalanceUsd,
    required this.cardBalanceUsd,
    required this.onExecute,
  });

  @override
  State<_LoadUnloadClaySheet> createState() => _LoadUnloadClaySheetState();
}

class _LoadUnloadClaySheetState extends State<_LoadUnloadClaySheet> {
  late bool _isLoad;
  final TextEditingController _amountCtrl = TextEditingController(text: '25');
  bool _submitting = false;
  String? _sheetError;
  String? _pendingKey;
  double? _pendingAmt;
  bool? _pendingDir;

  static const _presets = ['10', '25', '50', '100'];

  @override
  void initState() {
    super.initState();
    _isLoad = widget.initialIsLoad;
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amt = parsePaymentAmount(_amountCtrl.text) ?? 0.0;
    if (amt <= 0) {
      setState(
          () => _sheetError = 'Enter a positive USD amount with up to 2 decimal places.');
      return;
    }
    // Reuse exact same Idempotency-Key when retrying identical failed/timed-out request
    if (_pendingKey == null || _pendingAmt != amt || _pendingDir != _isLoad) {
      _pendingKey =
          '${_isLoad ? "load" : "unload"}_${widget.card.id.replaceAll("-", "").substring(0, widget.card.id.replaceAll("-", "").length.clamp(0, 8))}_${DateTime.now().millisecondsSinceEpoch}';
      _pendingAmt = amt;
      _pendingDir = _isLoad;
    }

    setState(() {
      _submitting = true;
      _sheetError = null;
    });

    try {
      final msg = await widget.onExecute(_isLoad, amt, _pendingKey!);
      if (mounted) Navigator.pop(context, msg);
    } catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _sheetError = AppException.readable(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom +
        MediaQuery.viewPaddingOf(context).bottom;
    final amount = parsePaymentAmount(_amountCtrl.text) ?? 0.0;
    final availableSource =
        _isLoad ? widget.walletBalanceUsd : widget.cardBalanceUsd;
    final projectedCard = _isLoad
        ? widget.cardBalanceUsd + amount
        : (widget.cardBalanceUsd - amount).clamp(0.0, double.infinity);

    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        24 + bottomInset + MediaQuery.of(context).padding.bottom,
      ),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.vertical(top: Radius.circular(34)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 46,
                height: 5,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Sheet Header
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
                    _isLoad ? Icons.add_card_rounded : Icons.south_west_rounded,
                    color: AppColors.onPrimary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppLocalizations.tr(_isLoad
                            ? 'Load Card from Wallet'
                            : 'Unload Card to Wallet'),
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        '${AppLocalizations.tr('Visa')} •••• ${widget.card.last4} • ${AppLocalizations.tr('Instant Zero-Fee Float')}',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Bidirectional Claymorphic Switcher (Load <-> Unload)
            SafiClayContainer(
              radius: 20,
              padding: const EdgeInsets.all(5),
              child: Row(
                children: [
                  Expanded(
                    child: _SheetSwitchTab(
                      label: AppLocalizations.tr('Load Card'),
                      icon: Icons.north_east_rounded,
                      selected: _isLoad,
                      onTap: () => setState(() {
                        _isLoad = true;
                        _sheetError = null;
                      }),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _SheetSwitchTab(
                      label: AppLocalizations.tr('Unload Card'),
                      icon: Icons.south_west_rounded,
                      selected: !_isLoad,
                      onTap: () => setState(() {
                        _isLoad = false;
                        _sheetError = null;
                      }),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Flow Direction Summary Pill
            SafiClayContainer(
              radius: 22,
              color: AppColors.secondarySurface,
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppLocalizations.tr(_isLoad ? 'FROM WALLET' : 'FROM CARD'),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textMuted,
                            letterSpacing: 0.6,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _isLoad
                              ? '${AppLocalizations.tr('SafiPay USD')} (${AppFormatters.usd(widget.walletBalanceUsd)})'
                              : '${AppLocalizations.tr('Visa')} •••• ${widget.card.last4} (${AppFormatters.usd(widget.cardBalanceUsd)})',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Icon(
                      AppLocalizations.isRtl
                          ? Icons.arrow_back_rounded
                          : Icons.arrow_forward_rounded,
                      size: 16,
                      color: AppColors.primary,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          AppLocalizations.tr(_isLoad ? 'TO CARD' : 'TO WALLET'),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textMuted,
                            letterSpacing: 0.6,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _isLoad
                              ? '${AppLocalizations.tr('Visa')} •••• ${widget.card.last4}'
                              : AppLocalizations.tr('SafiPay USD Wallet'),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            if (_sheetError != null) ...[
              SafiErrorBanner(message: _sheetError!),
              const SizedBox(height: 12),
            ],

            // Recessed Clay Amount Box + Presets
            SafiClayContainer(
              radius: 24,
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      Text(
                        AppLocalizations.tr('TRANSFER AMOUNT (USD)'),
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textMuted,
                          letterSpacing: 0.7,
                        ),
                      ),
                      GestureDetector(
                        onTap: () => setState(
                          () => _amountCtrl.text =
                              availableSource.toStringAsFixed(2),
                        ),
                        child: Text(
                          '${AppLocalizations.tr('Max')}: ${AppFormatters.usd(availableSource)}',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.secondarySurface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Text(
                          '\$',
                          style: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w900,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _amountCtrl,
                            onChanged: (_) => setState(() {}),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            style: TextStyle(
                              fontSize: 30,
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
                  const SizedBox(height: 12),
                  Row(
                    children: _presets.map((amt) {
                      final active = _amountCtrl.text.trim() == amt;
                      return Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                            right: amt == _presets.last ? 0 : 8,
                          ),
                          child: GestureDetector(
                            onTap: () => setState(() => _amountCtrl.text = amt),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                gradient: active
                                    ? AppColors.primaryGradient
                                    : null,
                                color:
                                    active ? null : AppColors.secondarySurface,
                                borderRadius: BorderRadius.circular(14),
                                boxShadow: active
                                    ? AppShadows.clayPrimaryButton
                                    : null,
                              ),
                              child: Center(
                                child: Text(
                                  '\$$amt',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: active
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
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.secondarySurface.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      children: [
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          alignment: WrapAlignment.spaceBetween,
                          children: [
                            Text(
                              AppLocalizations.tr('Ktap Float Fee'),
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            Text(
                              '\$0.00 (Free)',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: AppColors.success,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          alignment: WrapAlignment.spaceBetween,
                          children: [
                            Text(
                              AppLocalizations.tr('Projected Card Float'),
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            Text(
                              AppFormatters.usd(projectedCard),
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w900,
                                color: AppColors.primaryDark,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            SafiClayButton(
              label: _submitting
                  ? 'Processing...'
                  : (_isLoad
                      ? 'Confirm Card Load (${AppFormatters.usd(amount)})'
                      : 'Confirm Unload (${AppFormatters.usd(amount)})'),
              icon: _isLoad ? Icons.add_card_rounded : Icons.south_west_rounded,
              isLoading: _submitting,
              onPressed: _submitting ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetSwitchTab extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _SheetSwitchTab({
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
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          gradient: selected
              ? AppColors.primaryGradient
              : null,
          color: selected ? null : Colors.transparent,
          borderRadius: BorderRadius.circular(15),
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
            const SizedBox(width: 6),
            Flexible(child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: selected ? AppColors.onPrimary : AppColors.primaryDark,
              ),
            )),
          ],
        ),
      ),
    );
  }
}
