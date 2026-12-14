// ==============================================================================
// SCREENS 37, 43, 44, 45 & 48: CARDS OVERVIEW, DETAILS, SECURITY & CLOSURE
// File: lib/features/cards/presentation/cards_overview_screen.dart
// ==============================================================================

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
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';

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
    final verified = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Security PIN'),
        content: TextField(
          controller: pinCtrl,
          obscureText: true,
          keyboardType: TextInputType.number,
          maxLength: 6,
          decoration: const InputDecoration(
            labelText: '6-Digit Security PIN',
            counterText: '',
          ),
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
            child: const Text('Verify'),
          ),
        ],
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

    final ok = await _reauthenticate('Verify identity to reveal card PAN and CVV');
    if (!ok) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('PIN or biometric authentication is required.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => _busy = true);
    try {
      final data = await SupabaseService().invokeCardAction('reveal', {'cardId': card.id});
      setState(() {
        _revealed = true;
        _pan = data['pan']?.toString();
        _cvv = data['cvv']?.toString();
        _expiry = '${data['expiryMonth']}/${data['expiryYear']?.toString().substring(2)}';
        _secondsLeft = 30;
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
      await SupabaseService().invokeCardAction('toggle-freeze', {'cardId': card.id});
      refreshAllFinancialData(ref);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(card.isFrozen ? 'Card unfrozen successfully' : 'Card frozen successfully'),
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

  Future<void> _showLoadUnloadSheet(VirtualCardModel card, {required bool isLoad}) async {
    final ctrl = TextEditingController(text: '25');
    await showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 24,
          right: 24,
          top: 24,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isLoad ? 'Load Card from Wallet' : 'Unload Card to Wallet',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            const Text(
              'Instant zero-fee transfer via SafiPay Float.',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: ctrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Amount (USD)',
                prefixText: '\$ ',
              ),
            ),
            const SizedBox(height: 20),
            SafiClayButton(
            label: isLoad ? 'Confirm Card Load' : 'Confirm Unload',
            icon: isLoad ? Icons.add_card_rounded : Icons.south_east_rounded,
            onPressed: () async {
              final amount = double.tryParse(ctrl.text.trim()) ?? 0.0;
              Navigator.pop(ctx);
              if (amount <= 0) return;
              setState(() => _busy = true);
              try {
                await SupabaseService().invokeCardAction(
                  isLoad ? 'load' : 'unload',
                  {'cardId': card.id, 'amountUsd': amount},
                );
                refreshAllFinancialData(ref);
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      isLoad
                          ? 'Loaded ${AppFormatters.usd(amount)} to card'
                          : 'Unloaded ${AppFormatters.usd(amount)} to wallet',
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
            },
          ),
          ],
        ),
      ),
    );
    ctrl.dispose();
  }

  Future<void> _confirmCloseCard(VirtualCardModel card) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Close Card Permanently?'),
        content: const Text(
          'Closing this virtual Visa card is permanent and cannot be undone. Any remaining balance should be unloaded back to your wallet first.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep Card'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Close Permanently'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _busy = true);
    try {
      await SupabaseService().invokeCardAction('close', {'cardId': card.id});
      refreshAllFinancialData(ref);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Card permanently closed.'),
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
    final cards = cardsAsync.valueOrNull ?? [];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('My Cards'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_card_rounded, color: AppColors.primary),
            onPressed: () => context.push('/cards/order'),
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: cardsAsync.isLoading
            ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
            : cards.isEmpty
                ? Padding(
                    padding: const EdgeInsets.only(bottom: 110),
                    child: SafiEmptyState(
                      illustration: SafiIllustrationType.onboardingCard,
                      title: 'No Virtual Visa Cards Yet',
                      subtitle:
                          'Issue your international SafiPay Virtual Visa Card for online checkout, subscriptions, and global commerce.',
                      actionLabel: 'Get Your Virtual Card',
                      onAction: () => context.push('/cards/order'),
                    ),
                  )
                : RefreshIndicator(
                    color: AppColors.primary,
                    onRefresh: () async => refreshAllFinancialData(ref),
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
                      child: Builder(
                        builder: (context) {
                          if (_selectedCardIndex >= cards.length) {
                            _selectedCardIndex = 0;
                          }
                          final card = cards[_selectedCardIndex];

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (cards.length > 1) ...[
                                SizedBox(
                                  height: 38,
                                  child: ListView.separated(
                                    scrollDirection: Axis.horizontal,
                                    itemCount: cards.length,
                                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                                    itemBuilder: (_, i) {
                                      final active = i == _selectedCardIndex;
                                      return ChoiceChip(
                                        label: Text('•••• ${cards[i].last4}'),
                                        selected: active,
                                        selectedColor: AppColors.primaryDark,
                                        backgroundColor: AppColors.surface,
                                        labelStyle: TextStyle(
                                          color: active ? Colors.white : AppColors.textPrimary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                        onSelected: (_) {
                                          _maskNow();
                                          setState(() => _selectedCardIndex = i);
                                        },
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(height: 16),
                              ],

                              // Frozen Warning Banner (Screen 45)
                              if (card.isFrozen) ...[
                                SafiClayContainer(
                                  color: AppColors.errorSoft,
                                  radius: 20,
                                  padding: const EdgeInsets.all(14),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.ac_unit_rounded, color: AppColors.error),
                                      const SizedBox(width: 12),
                                      const Expanded(
                                        child: Text(
                                          'This card is temporarily frozen. All transactions are paused.',
                                          style: TextStyle(
                                            color: AppColors.error,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: _busy ? null : () => _toggleFreeze(card),
                                        child: const Text(
                                          'Unfreeze',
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

                              // SafiPay Obsidian & Platinum Virtual Visa Card
                              SafiFloatingMotion(
                                distance: 4.5,
                                child: SafiVisaCardWidget(
                                  card: card,
                                  cardholderName: profile?.fullName ?? 'SAFIPAY MEMBER',
                                  showFullDetails: _revealed,
                                  revealedPan: _pan,
                                  revealedCvv: _cvv,
                                  revealedExpiry: _expiry,
                                ),
                              ),
                              const SizedBox(height: 18),

                              // Quick Controls Row (Load, Unload, Reveal)
                              Row(
                                children: [
                                  Expanded(
                                    child: _CardActionPill(
                                      icon: Icons.add_rounded,
                                      label: 'Load',
                                      onTap: card.isClosed || _busy
                                          ? null
                                          : () => _showLoadUnloadSheet(card, isLoad: true),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _CardActionPill(
                                      icon: Icons.south_east_rounded,
                                      label: 'Unload',
                                      onTap: card.isClosed || _busy
                                          ? null
                                          : () => _showLoadUnloadSheet(card, isLoad: false),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _CardActionPill(
                                      icon: _revealed
                                          ? Icons.visibility_off_outlined
                                          : Icons.visibility_outlined,
                                      label: _revealed ? 'Mask (${_secondsLeft}s)' : 'Reveal',
                                      onTap: card.isClosed || _busy
                                          ? null
                                          : () => _toggleReveal(card),
                                    ),
                                  ),
                                ],
                              ),

                              if (_revealed && _pan != null) ...[
                                const SizedBox(height: 14),
                                SafiClayButton(
                                  label: 'Copy Card Number',
                                  icon: Icons.copy_rounded,
                                  isSecondary: true,
                                  onPressed: () {
                                    Clipboard.setData(ClipboardData(text: _pan!));
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Card number copied to clipboard'),
                                        backgroundColor: AppColors.success,
                                      ),
                                    );
                                  },
                                ),
                              ],
                              const SizedBox(height: 20),

                              // 60-Day / $200 Activity Monitor Card
                              SafiClayContainer(
                                radius: 22,
                                padding: const EdgeInsets.all(18),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        const Text(
                                          '60-Day Qualifying Activity',
                                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                                        ),
                                        Text(
                                          '${AppFormatters.usd(card.cumulative60dVolume)} / \$200.00',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13,
                                            color: card.cumulative60dVolume >= 200
                                                ? AppColors.success
                                                : AppColors.primary,
                                            fontFeatures: const [FontFeature.tabularFigures()],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    LinearProgressIndicator(
                                      value: card.activityProgress,
                                      minHeight: 8,
                                      backgroundColor: AppColors.secondarySurface,
                                      color: card.cumulative60dVolume >= 200
                                          ? AppColors.success
                                          : AppColors.primary,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    const SizedBox(height: 8),
                                    const Text(
                                      'Maintain at least \$200 in qualifying activity every 60 consecutive days to keep this card active.',
                                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),

                              // Card Management List
                              SafiClayContainer(
                                radius: 22,
                                padding: EdgeInsets.zero,
                                child: Column(
                                  children: [
                                    SwitchListTile(
                                      secondary: const Icon(
                                        Icons.visibility_outlined,
                                        color: AppColors.primary,
                                      ),
                                      title: const Text(
                                        'Show virtual card number',
                                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                                      ),
                                      activeThumbColor: AppColors.primary,
                                      value: _revealed,
                                      onChanged: card.isClosed || _busy
                                          ? null
                                          : (_) => _toggleReveal(card),
                                    ),
                                    const Divider(),
                                    SwitchListTile(
                                      secondary: const Icon(
                                        Icons.lock_outline_rounded,
                                        color: AppColors.primary,
                                      ),
                                      title: const Text(
                                        'Freeze virtual card',
                                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                                      ),
                                      activeThumbColor: AppColors.error,
                                      value: card.isFrozen,
                                      onChanged: card.isClosed || _busy
                                          ? null
                                          : (_) => _toggleFreeze(card),
                                    ),
                                    const Divider(),
                                    ListTile(
                                      leading: const Icon(
                                        Icons.receipt_long_outlined,
                                        color: AppColors.primary,
                                      ),
                                      title: const Text(
                                        'Card Transaction History',
                                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                                      ),
                                      trailing: const Icon(Icons.chevron_right_rounded),
                                      onTap: () => context.push('/cards/transactions'),
                                    ),
                                    const Divider(),
                                    ListTile(
                                      leading: const Icon(
                                        Icons.download_rounded,
                                        color: AppColors.primary,
                                      ),
                                      title: const Text(
                                        'Receive via Visa Direct',
                                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                                      ),
                                      trailing: const Icon(Icons.chevron_right_rounded),
                                      onTap: () => context.push('/visa-direct/receive'),
                                    ),
                                    if (!card.isClosed) ...[
                                      const Divider(),
                                      ListTile(
                                        leading: const Icon(
                                          Icons.delete_outline_rounded,
                                          color: AppColors.error,
                                        ),
                                        title: const Text(
                                          'Close Card Permanently',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14,
                                            color: AppColors.error,
                                          ),
                                        ),
                                        onTap: _busy ? null : () => _confirmCloseCard(card),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(height: 24),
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

class _CardActionPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  const _CardActionPill({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SafiClayContainer(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      radius: 18,
      child: Column(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.secondarySurface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: AppColors.primary, size: 20),
          ),
          const SizedBox(height: 7),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
