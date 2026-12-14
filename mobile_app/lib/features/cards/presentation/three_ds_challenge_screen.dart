// ==============================================================================
// 3-D SECURE CHALLENGE APPROVAL, DECLINE & EXPIRED STATE SCREEN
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
import '../../../shared/widgets/safipay_components.dart';

class ThreeDsChallengeSheet extends ConsumerStatefulWidget {
  final ThreeDsChallengeModel challenge;
  final String cardLast4;

  const ThreeDsChallengeSheet({
    super.key,
    required this.challenge,
    required this.cardLast4,
  });

  @override
  ConsumerState<ThreeDsChallengeSheet> createState() =>
      _ThreeDsChallengeSheetState();
}

class _ThreeDsChallengeSheetState extends ConsumerState<ThreeDsChallengeSheet> {
  Timer? _timer;
  int _secondsRemaining = 0;
  bool _submitting = false;
  String? _completedDecision; // APPROVED, DECLINED, AUTO_APPROVED, EXPIRED
  String? _error;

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
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(22, 14, 22, 24 + bottomInset),
      decoration: const BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.vertical(top: Radius.circular(34)),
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
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: _completedDecision == 'DECLINED' ||
                        _completedDecision == 'EXPIRED'
                    ? AppColors.errorSoft
                    : _completedDecision == 'APPROVED' ||
                            _completedDecision == 'AUTO_APPROVED'
                        ? AppColors.successSoft
                        : AppColors.secondarySurface,
                borderRadius: BorderRadius.circular(20),
                boxShadow: AppShadows.claySurface,
              ),
              child: Icon(
                _completedDecision == 'DECLINED' ||
                        _completedDecision == 'EXPIRED'
                    ? Icons.gpp_bad_rounded
                    : _completedDecision == 'APPROVED' ||
                            _completedDecision == 'AUTO_APPROVED'
                        ? Icons.verified_user_rounded
                        : Icons.shield_outlined,
                color: _completedDecision == 'DECLINED' ||
                        _completedDecision == 'EXPIRED'
                    ? AppColors.error
                    : AppColors.primary,
                size: 30,
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            '3-D Secure Purchase Verification',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w900,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _completedDecision == 'EXPIRED'
                ? 'This verification request has expired and was not approved.'
                : _completedDecision == 'APPROVED'
                    ? 'You approved this purchase. Waiting for merchant completion.'
                    : _completedDecision == 'AUTO_APPROVED'
                        ? 'This transaction was automatically approved by security rules.'
                        : _completedDecision == 'DECLINED'
                            ? 'You declined this purchase. The charge was blocked.'
                            : 'Approve or decline this online card transaction before the timer expires.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12.5,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 18),
          SafiClayContainer(
            radius: 22,
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _InfoRow('Merchant', c.merchant),
                if (c.merchantCountry != null && c.merchantCountry!.isNotEmpty) ...[
                  const Divider(height: 18),
                  _InfoRow('Country', c.merchantCountry!),
                ],
                const Divider(height: 18),
                _InfoRow(
                  'Amount',
                  '${c.amount.toStringAsFixed(2)} ${c.currency}',
                  bold: true,
                ),
                const Divider(height: 18),
                _InfoRow('Card', 'Visa •••• ${widget.cardLast4}'),
                const Divider(height: 18),
                _InfoRow(
                  'Status',
                  _completedDecision ?? 'AWAITING DECISION (${_secondsRemaining}s)',
                ),
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            SafiErrorBanner(message: _error!),
          ],
          const SizedBox(height: 20),
          if (_completedDecision == null)
            Row(
              children: [
                Expanded(
                  child: SafiClayButton(
                    label: 'Decline',
                    isDanger: true,
                    icon: Icons.close_rounded,
                    isLoading: _submitting,
                    onPressed: _submitting ? null : () => _submitDecision(false),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SafiClayButton(
                    label: 'Approve',
                    icon: Icons.check_rounded,
                    isLoading: _submitting,
                    onPressed: _submitting ? null : () => _submitDecision(true),
                  ),
                ),
              ],
            )
          else
            SafiClayButton(
              label: 'Done',
              isSecondary: true,
              onPressed: () => Navigator.pop(context),
            ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;

  const _InfoRow(this.label, this.value, {this.bold = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: bold ? 16 : 13.5,
              fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
              color: AppColors.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}
