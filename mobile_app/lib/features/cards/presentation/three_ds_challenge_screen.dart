// ==============================================================================
// 3-D SECURE CHALLENGE FULL-SCREEN VERIFICATION PAGE
// File: lib/features/cards/presentation/three_ds_challenge_screen.dart
// ==============================================================================

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/api/supabase_service.dart';
import '../../../core/errors/app_exception.dart';
import '../../../shared/models/models.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/merchant_logo_avatar.dart';
import '../../../shared/widgets/safipay_components.dart';

import '../../../app/localization/app_localizations.dart';
class ThreeDsChallengeScreen extends ConsumerStatefulWidget {
  final ThreeDsChallengeModel challenge;
  final String cardLast4;

  const ThreeDsChallengeScreen({
    super.key,
    required this.challenge,
    required this.cardLast4,
  });

  @override
  ConsumerState<ThreeDsChallengeScreen> createState() =>
      _ThreeDsChallengeScreenState();
}

class _ThreeDsChallengeScreenState
    extends ConsumerState<ThreeDsChallengeScreen> {
  static const int _maxWindowSeconds = 300;
  Timer? _timer;
  int _secondsRemaining = 0;
  bool _submitting = false;
  String? _completedDecision; // APPROVED, DECLINED, AUTO_APPROVED, EXPIRED
  String? _error;

  static const Map<String, String> _isoCurrencies = {
    '840': 'USD',
    '978': 'EUR',
    '826': 'GBP',
    '344': 'HKD',
    '784': 'AED',
    '949': 'TRY',
    '124': 'CAD',
    '036': 'AUD',
    '392': 'JPY',
    '756': 'CHF',
    '702': 'SGD',
    '971': 'AFN',
    '156': 'CNY',
    '356': 'INR',
    '682': 'SAR',
  };

  static const Map<String, String> _isoCountries = {
    '840': 'United States (US)',
    '826': 'United Kingdom (GB)',
    '702': 'Singapore (SG)',
    '344': 'Hong Kong (HK)',
    '784': 'United Arab Emirates (AE)',
    '276': 'Germany (DE)',
    '250': 'France (FR)',
    '528': 'Netherlands (NL)',
    '372': 'Ireland (IE)',
    '792': 'Turkey (TR)',
    '124': 'Canada (CA)',
    '036': 'Australia (AU)',
  };

  @override
  void initState() {
    super.initState();
    if (widget.challenge.autoApproved ||
        widget.challenge.decision == 'AUTO_APPROVED') {
      _completedDecision = 'AUTO_APPROVED';
    } else if (widget.challenge.decision == 'APPROVED' ||
        widget.challenge.decision == 'DECLINED') {
      _completedDecision = widget.challenge.decision;
    } else {
      _recomputeRemaining();
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        _recomputeRemaining();
      });
    }
  }

  void _recomputeRemaining() {
    final exp = DateTime.tryParse(widget.challenge.expiresAt)?.toUtc();
    if (exp == null) {
      setState(() => _secondsRemaining = 180);
      return;
    }
    final diff = exp.difference(DateTime.now().toUtc()).inSeconds;
    if (diff <= 0) {
      _timer?.cancel();
      setState(() {
        _secondsRemaining = 0;
        _completedDecision ??= 'EXPIRED';
      });
    } else {
      setState(() => _secondsRemaining = diff);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _formatCurrency(String raw) {
    final trimmed = raw.trim().toUpperCase();
    return _isoCurrencies[trimmed] ?? trimmed;
  }

  String _formatCountry(String raw) {
    final trimmed = raw.trim().toUpperCase();
    return _isoCountries[trimmed] ?? trimmed;
  }

  String _formatCountdown(int seconds) {
    final mins = (seconds ~/ 60).toString().padLeft(2, '0');
    final secs = (seconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  Future<void> _submitDecision(bool approve) async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await SupabaseService().respondThreeDsChallenge(
        cardId: widget.challenge.cardId.isNotEmpty
            ? widget.challenge.cardId
            : widget.challenge.ktapCardId,
        challengeCode: widget.challenge.challengeCode,
        approve: approve,
      );
      _timer?.cancel();
      refreshAllFinancialData(ref);
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _completedDecision = approve ? 'APPROVED' : 'DECLINED';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = AppException.readable(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.challenge;
    final currencyCode = _formatCurrency(c.currency);
    final isPending = _completedDecision == null;
    final isDeniedOrExpired =
        _completedDecision == 'DECLINED' || _completedDecision == 'EXPIRED';
    final isApproved = _completedDecision == 'APPROVED' ||
        _completedDecision == 'AUTO_APPROVED';
    final progress = (_secondsRemaining / _maxWindowSeconds).clamp(0.0, 1.0);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: !isPending,
        leading: isPending
            ? null
            : IconButton(
                icon: Icon(Icons.close_rounded,
                    color: AppColors.textPrimary),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
        centerTitle: true,
        title: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.secondarySurface,
            borderRadius: BorderRadius.circular(20),
            border:
                Border.all(color: AppColors.primary.withValues(alpha: 0.18)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.verified_user_rounded,
                  size: 15, color: AppColors.primary),
              SizedBox(width: 6),
              Text(
                AppLocalizations.tr('SafiPay 3-D Secure'),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ),
        actions: [
          if (isPending)
            IconButton(
              tooltip: AppLocalizations.tr('Minimize'),
              icon: Icon(Icons.close_rounded,
                  color: AppColors.textSecondary),
              onPressed: _submitting
                  ? null
                  : () => Navigator.of(context).maybePop(),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (isPending)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 4,
                    backgroundColor: AppColors.border.withValues(alpha: 0.45),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      _secondsRemaining <= 45
                          ? AppColors.warning
                          : AppColors.primary,
                    ),
                  ),
                ),
              ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Merchant Logo + Verification Ring
                        Center(
                          child: Stack(
                            alignment: Alignment.bottomRight,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: isDeniedOrExpired
                                      ? AppColors.errorSoft
                                      : isApproved
                                          ? AppColors.successSoft
                                          : AppColors.primary
                                              .withValues(alpha: 0.10),
                                ),
                                child: MerchantLogoAvatar(
                                  merchantName: c.merchant,
                                  size: 80,
                                  radius: 26,
                                ),
                              ),
                              Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: isDeniedOrExpired
                                      ? AppColors.error
                                      : AppColors.primary,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                      color: AppColors.background, width: 2.5),
                                ),
                                child: Icon(
                                  isDeniedOrExpired
                                      ? Icons.close_rounded
                                      : isApproved
                                          ? Icons.check_rounded
                                          : Icons.lock_rounded,
                                  color: Colors.white,
                                  size: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),

                        // Title & Status Subtitle
                        Text(
                          isPending
                              ? '3-D Secure Purchase Verification'
                              : isApproved
                                  ? 'Payment Approved'
                                  : _completedDecision == 'EXPIRED'
                                      ? 'Verification Expired'
                                      : 'Payment Declined',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: AppColors.textPrimary,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _completedDecision == 'EXPIRED'
                              ? 'This verification request expired and was not approved.'
                              : _completedDecision == 'APPROVED'
                                  ? 'You approved this purchase. The merchant can now complete the charge.'
                                  : _completedDecision == 'AUTO_APPROVED'
                                      ? 'This transaction was automatically verified by security rules.'
                                      : _completedDecision == 'DECLINED'
                                          ? 'You declined this purchase. Your card was not charged.'
                                          : 'Review the merchant and amount below before approving.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 22),

                        // Hero Amount Card
                        SafiClayContainer(
                          radius: 26,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 22),
                          child: Column(
                            children: [
                              Text(
                                MerchantLogoAvatar.resolveDomain(c.merchant) ??
                                    'Online Card Purchase',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text(
                                    c.amount.toStringAsFixed(2),
                                    style: TextStyle(
                                      fontSize: 38,
                                      fontWeight: FontWeight.w900,
                                      color: AppColors.textPrimary,
                                      letterSpacing: -1.0,
                                      fontFeatures: [
                                        FontFeature.tabularFigures()
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    currencyCode,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                              if (isPending) ...[
                                const SizedBox(height: 12),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: _secondsRemaining <= 45
                                        ? AppColors.warning
                                            .withValues(alpha: 0.14)
                                        : AppColors.secondarySurface,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.timer_outlined,
                                        size: 14,
                                        color: _secondsRemaining <= 45
                                            ? AppColors.warning
                                            : AppColors.primary,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        AppLocalizations.localizeSystemMessage(
                                            'Expires in ${_formatCountdown(_secondsRemaining)}'),
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: _secondsRemaining <= 45
                                              ? AppColors.warning
                                              : AppColors.primary,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures()
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Transaction Details Card
                        SafiClayContainer(
                          radius: 22,
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            children: [
                              _InfoRow('Merchant', c.merchant),
                              const Divider(height: 20),
                              _InfoRow(
                                'Amount',
                                '${c.amount.toStringAsFixed(2)} $currencyCode',
                              ),
                              if (c.merchantCountry != null &&
                                  c.merchantCountry!.isNotEmpty) ...[
                                const Divider(height: 20),
                                _InfoRow(
                                  'Country',
                                  _formatCountry(c.merchantCountry!),
                                ),
                              ],
                              const Divider(height: 20),
                              _InfoRow(
                                'Card',
                                'SafiPay Visa •••• ${widget.cardLast4}',
                              ),
                              const Divider(height: 20),
                              _InfoRow(
                                'Status',
                                _completedDecision ?? 'AWAITING YOUR APPROVAL',
                              ),
                            ],
                          ),
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 14),
                          SafiErrorBanner(message: _error!),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Sticky Bottom Action Buttons
            Container(
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 20),
              decoration: BoxDecoration(
                color: AppColors.surface,
                border: Border(
                  top: BorderSide(
                    color: AppColors.border.withValues(alpha: 0.6),
                  ),
                ),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: isPending
                    ? Row(
                        children: [
                          Expanded(
                            child: SafiClayButton(
                              label: AppLocalizations.tr('Decline'),
                              isDanger: true,
                              icon: Icons.close_rounded,
                              isLoading: _submitting,
                              onPressed: _submitting
                                  ? null
                                  : () => _submitDecision(false),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: SafiClayButton(
                              label: AppLocalizations.tr('Approve'),
                              icon: Icons.verified_user_rounded,
                              isLoading: _submitting,
                              onPressed: _submitting
                                  ? null
                                  : () => _submitDecision(true),
                            ),
                          ),
                        ],
                      )
                    : SafiClayButton(
                        label: AppLocalizations.tr('Done'),
                        isSecondary: true,
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Backwards-compatible alias for widget tests & callers.
class ThreeDsChallengeSheet extends StatelessWidget {
  final ThreeDsChallengeModel challenge;
  final String cardLast4;

  const ThreeDsChallengeSheet({
    super.key,
    required this.challenge,
    required this.cardLast4,
  });

  @override
  Widget build(BuildContext context) {
    return ThreeDsChallengeScreen(
      challenge: challenge,
      cardLast4: cardLast4,
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          AppLocalizations.tr(label),
          style:
              TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            AppLocalizations.localizeSystemMessage(value),
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}
