import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/api/supabase_service.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/security/app_security.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/app_back_navigation_scope.dart';
import '../../../shared/widgets/safipay_components.dart';

class AccountDeletionScreen extends ConsumerStatefulWidget {
  const AccountDeletionScreen({super.key});

  @override
  ConsumerState<AccountDeletionScreen> createState() =>
      _AccountDeletionScreenState();
}

class _AccountDeletionScreenState extends ConsumerState<AccountDeletionScreen> {
  int _step = 0; // 0..6 (Steps 1..7)
  bool _loading = true;
  bool _busy = false;
  String? _error;

  Map<String, dynamic>? _eligibility;
  Map<String, dynamic>? _activeRequest;

  String _selectedReason = 'PREFER_NOT_TO_SAY';
  final _reasonNoteCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscurePassword = true;
  String _verifiedMethod = 'SESSION';
  bool _finalConfirmed = false;
  late final String _idempotencyKey;

  static const _reasons = <(String, String)>[
    ('NO_LONGER_NEED', 'I no longer need SafiPay.'),
    ('PRIVACY_CONCERN', 'I am concerned about privacy.'),
    ('TECHNICAL_ISSUES', 'I experienced technical difficulties.'),
    ('NOT_SATISFIED', 'I am not satisfied with the service.'),
    ('ANOTHER_SERVICE', 'I am using another financial service.'),
    ('OTHER', 'Other.'),
    ('PREFER_NOT_TO_SAY', 'Prefer not to say.'),
  ];

  @override
  void initState() {
    super.initState();
    _idempotencyKey = 'del_${DateTime.now().millisecondsSinceEpoch}';
    _loadInitial();
  }

  @override
  void dispose() {
    _reasonNoteCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadInitial() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await SupabaseService().getAccountDeletionStatus();
      if (!mounted) return;
      final req = res['request'] as Map<String, dynamic>?;
      final elig = res['eligibility'] as Map<String, dynamic>?;
      setState(() {
        _activeRequest = req;
        _eligibility = elig;
        _loading = false;
        if (req != null &&
            !['COMPLETED', 'CANCELLED']
                .contains(req['status']?.toString().toUpperCase())) {
          _step = 6; // Jump to Request Confirmation / Status Tracker
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = AppException.readable(e);
      });
    }
  }

  Future<void> _refreshEligibility() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final elig = await SupabaseService().getAccountDeletionEligibility();
      if (!mounted) return;
      setState(() {
        _eligibility = elig;
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = AppException.readable(e);
      });
    }
  }

  Future<void> _verifyIdentityAndAdvance() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_passwordCtrl.text.trim().isNotEmpty) {
        await SupabaseService().verifyAccountDeletionIdentity(
          method: 'PASSWORD',
          password: _passwordCtrl.text,
        );
        _verifiedMethod = 'PASSWORD';
      } else {
        final bioOk = await AppSecurity.authenticateWithBiometrics(
          reason: 'Confirm your identity to request SafiPay account deletion',
        );
        await SupabaseService().verifyAccountDeletionIdentity(
          method: bioOk ? 'BIOMETRIC_SESSION' : 'AUTHENTICATED_SESSION',
        );
        _verifiedMethod = bioOk ? 'BIOMETRIC_SESSION' : 'AUTHENTICATED_SESSION';
      }
      if (!mounted) return;
      setState(() {
        _busy = false;
        _step = 5;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = AppException.readable(e);
      });
    }
  }

  Future<void> _submitDeletion() async {
    if (!_finalConfirmed || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = await SupabaseService().submitAccountDeletionRequest(
        reasonCode: _selectedReason,
        reasonNote: _reasonNoteCtrl.text.trim(),
        idempotencyKey: _idempotencyKey,
        verifiedMethod: _verifiedMethod,
        password: _passwordCtrl.text.trim().isNotEmpty ? _passwordCtrl.text : null,
      );
      if (!mounted) return;
      final req = res['request'] as Map<String, dynamic>?;
      final status = req?['status']?.toString().toUpperCase() ?? 'REQUESTED';

      if (status == 'COMPLETED') {
        AppSecurity.lockSession();
        await SupabaseService().signOutCurrentDevice();
        refreshAllFinancialData(ref);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppColors.primaryDark,
              content: Text(
                AppLocalizations.tr(
                    'Your SafiPay account has been permanently closed.'),
              ),
            ),
          );
          context.go('/welcome');
        }
        return;
      }

      setState(() {
        _activeRequest = req;
        _eligibility = res['eligibility'] as Map<String, dynamic>? ?? _eligibility;
        _busy = false;
        _step = 6;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = AppException.readable(e);
      });
    }
  }

  Future<void> _cancelRequest() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await SupabaseService().cancelAccountDeletionRequest();
      if (!mounted) return;
      setState(() {
        _activeRequest = null;
        _busy = false;
        _step = 0;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.success,
          content: Text(
            AppLocalizations.tr('Account deletion request cancelled.'),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = AppException.readable(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;

    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(
        leading: const SafiBackButton(),
        title: Text(AppLocalizations.tr('Delete Account')),
      ),
      body: SafeArea(
        child: _loading
            ? Center(child: CircularProgressIndicator(color: c.primary))
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Step Progress Bar
                    Row(
                      children: List.generate(7, (idx) {
                        final active = idx <= _step;
                        return Expanded(
                          child: Container(
                            height: 4,
                            margin: EdgeInsets.only(right: idx < 6 ? 4 : 0),
                            decoration: BoxDecoration(
                              color: active
                                  ? (_step >= 5 ? AppColors.error : c.primary)
                                  : c.border,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 16),

                    if (_error != null) ...[
                      SafiErrorBanner(message: _error!),
                      const SizedBox(height: 14),
                    ],

                    if (_step == 0) _buildStep1Info(c),
                    if (_step == 1) _buildStep2Eligibility(c),
                    if (_step == 2) _buildStep3Settlement(c),
                    if (_step == 3) _buildStep4Reason(c),
                    if (_step == 4) _buildStep5Verification(c),
                    if (_step == 5) _buildStep6FinalConfirm(c),
                    if (_step == 6) _buildStep7Submitted(c),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildStep1Info(SafiColorPalette c) {
    final items = [
      'Permanent loss of SafiPay account access after completion.',
      'Closure of eligible active Virtual Visa cards.',
      'Remaining USD wallet, crypto vault, and card balances must be settled first.',
      'Pending transactions and card authorizations must complete before closure.',
      'Linked services (push notifications, saved contacts, passkeys) will be removed.',
      'Financial, KYC, and transaction records required by law are retained under restricted compliance storage.',
      'Account deletion is permanent and differs from temporary account suspension.',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SafiClayContainer(
          radius: 24,
          color: AppColors.errorSoft,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: AppColors.error),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      AppLocalizations.tr('Account Closure Information'),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.error,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                AppLocalizations.tr(
                  'Deleting your SafiPay account will permanently close your access to SafiPay services. Your active cards, wallets, account access, and associated services may be affected. Certain financial, identity verification, and transaction records may be retained where required by applicable laws and regulatory obligations.',
                ),
                style: TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: c.textPrimary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SafiClayContainer(
          radius: 24,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final line in items) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.circle, size: 7, color: c.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        AppLocalizations.tr(line),
                        style: TextStyle(fontSize: 12.5, height: 1.4, color: c.textSecondary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.error,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 15),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          onPressed: () {
            setState(() => _step = 1);
            _refreshEligibility();
          },
          child: Text(
            AppLocalizations.tr('Continue to Account Deletion'),
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
        const SizedBox(height: 10),
        SafiClayButton(
          label: AppLocalizations.tr('Keep My Account'),
          isSecondary: true,
          onPressed: () => context.pop(),
        ),
      ],
    );
  }

  Widget _buildStep2Eligibility(SafiColorPalette c) {
    final balances = (_eligibility?['balances'] as Map<String, dynamic>?) ?? {};
    final counts = (_eligibility?['counts'] as Map<String, dynamic>?) ?? {};
    final blockers = (_eligibility?['blockers'] as List?) ?? [];
    final eligible = _eligibility?['eligibleForImmediateClosure'] == true;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SafiClayContainer(
          radius: 24,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    AppLocalizations.tr('Account Eligibility Check'),
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  IconButton(
                    onPressed: _busy ? null : _refreshEligibility,
                    icon: const Icon(Icons.refresh_rounded, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _statusRow('USD Wallet Balance', AppFormatters.usd((balances['usdWalletUsd'] as num?)?.toDouble() ?? 0)),
              _statusRow('Tatum Crypto (USDT)', '${((balances['tatumUsdt'] as num?)?.toDouble() ?? 0).toStringAsFixed(2)} USDT'),
              _statusRow('Tatum Crypto (USDC)', '${((balances['tatumUsdc'] as num?)?.toDouble() ?? 0).toStringAsFixed(2)} USDC'),
              _statusRow('Active Virtual Cards', '${counts['activeCards'] ?? 0}'),
              _statusRow('Card Balance', AppFormatters.usd((balances['ktapCardBalanceUsd'] as num?)?.toDouble() ?? 0)),
              _statusRow('Pending Card Authorizations', '${counts['pendingCardAuths'] ?? 0}'),
              _statusRow('Pending Deposits / Withdrawals', '${((counts['pendingDeposits'] as num?) ?? 0) + ((counts['pendingWithdrawals'] as num?) ?? 0)}'),
              _statusRow('Pending Transfers / Orders', '${((counts['pendingTransfers'] as num?) ?? 0) + ((counts['pendingDigitalOrders'] as num?) ?? 0)}'),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (blockers.isNotEmpty)
          SafiClayContainer(
            radius: 20,
            color: AppColors.warningSoft,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLocalizations.tr('Items Requiring Attention'),
                  style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.warning),
                ),
                const SizedBox(height: 8),
                for (final b in blockers)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      '• ${b['title']}: ${b['detail']}',
                      style: const TextStyle(fontSize: 12.5, height: 1.4),
                    ),
                  ),
              ],
            ),
          )
        else
          SafiClayContainer(
            radius: 20,
            color: AppColors.successSoft,
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(Icons.check_circle_rounded, color: AppColors.success),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    AppLocalizations.tr('Your account has zero remaining balances and no pending transactions. Ready for closure.'),
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.success),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 20),
        SafiClayButton(
          label: eligible
              ? AppLocalizations.tr('Continue')
              : AppLocalizations.tr('Review Settlement Options'),
          onPressed: _busy ? null : () => setState(() => _step = eligible ? 3 : 2),
        ),
      ],
    );
  }

  Widget _buildStep3Settlement(SafiColorPalette c) {
    final blockers = (_eligibility?['blockers'] as List?) ?? [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SafiClayContainer(
          radius: 24,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppLocalizations.tr('Financial Settlement'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(
                AppLocalizations.tr(
                  'SafiPay never confiscates or discards remaining customer funds. Please withdraw or unload any remaining balances before final closure, or submit your request now to track settlement progress.',
                ),
                style: TextStyle(fontSize: 12.5, height: 1.45, color: c.textSecondary),
              ),
              const SizedBox(height: 14),
              for (final b in blockers) ...[
                SafiClayContainer(
                  radius: 16,
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              b['title']?.toString() ?? '',
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              b['detail']?.toString() ?? '',
                              style: TextStyle(fontSize: 11.5, color: c.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      if (b['actionRoute'] != null)
                        TextButton(
                          onPressed: () => context.push(b['actionRoute'].toString()),
                          child: Text(AppLocalizations.tr('Open')),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        SafiClayButton(
          label: AppLocalizations.tr('Re-check Balances'),
          isSecondary: true,
          isLoading: _busy,
          onPressed: _refreshEligibility,
        ),
        const SizedBox(height: 10),
        SafiClayButton(
          label: AppLocalizations.tr('Continue to Submit Request'),
          onPressed: () => setState(() => _step = 3),
        ),
      ],
    );
  }

  Widget _buildStep4Reason(SafiColorPalette c) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SafiClayContainer(
          radius: 24,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppLocalizations.tr('Reason for Leaving (Optional)'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              for (final r in _reasons)
                RadioListTile<String>(
                  value: r.$1,
                  groupValue: _selectedReason,
                  activeColor: c.primary,
                  contentPadding: EdgeInsets.zero,
                  title: Text(AppLocalizations.tr(r.$2), style: const TextStyle(fontSize: 13.5)),
                  onChanged: (v) {
                    if (v != null) setState(() => _selectedReason = v);
                  },
                ),
              const SizedBox(height: 8),
              TextField(
                controller: _reasonNoteCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: AppLocalizations.tr('Additional feedback (optional)'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        SafiClayButton(
          label: AppLocalizations.tr('Continue'),
          onPressed: () => setState(() => _step = 4),
        ),
      ],
    );
  }

  Widget _buildStep5Verification(SafiColorPalette c) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SafiClayContainer(
          radius: 24,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppLocalizations.tr('Identity Confirmation'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                AppLocalizations.tr(
                  'Verify your identity using your account password or device biometrics before submitting an irreversible deletion request.',
                ),
                style: TextStyle(fontSize: 12.5, color: c.textSecondary, height: 1.45),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _passwordCtrl,
                obscureText: _obscurePassword,
                decoration: InputDecoration(
                  labelText: AppLocalizations.tr('Account Password (or leave blank for Biometric)'),
                  suffixIcon: IconButton(
                    icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
                    onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        SafiClayButton(
          label: AppLocalizations.tr('Verify & Continue'),
          isLoading: _busy,
          onPressed: _verifyIdentityAndAdvance,
        ),
      ],
    );
  }

  Widget _buildStep6FinalConfirm(SafiColorPalette c) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SafiClayContainer(
          radius: 24,
          color: AppColors.errorSoft,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppLocalizations.tr('Permanently Delete Your SafiPay Account'),
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  color: AppColors.error,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                AppLocalizations.tr(
                  'By confirming, you are requesting the permanent closure of your SafiPay account and deletion of personal information that SafiPay is not legally required to retain. This action cannot be reversed once completed.',
                ),
                style: TextStyle(fontSize: 13, height: 1.5, color: c.textPrimary),
              ),
              const SizedBox(height: 14),
              CheckboxListTile(
                value: _finalConfirmed,
                activeColor: AppColors.error,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(
                  AppLocalizations.tr('I understand this action is permanent and cannot be reversed.'),
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                onChanged: (v) => setState(() => _finalConfirmed = v ?? false),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.error,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 15),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          onPressed: (_finalConfirmed && !_busy) ? _submitDeletion : null,
          child: _busy
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                )
              : Text(
                  AppLocalizations.tr('Permanently Delete My Account'),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
        ),
        const SizedBox(height: 10),
        SafiClayButton(
          label: AppLocalizations.tr('Cancel'),
          isSecondary: true,
          onPressed: () => context.pop(),
        ),
      ],
    );
  }

  Widget _buildStep7Submitted(SafiColorPalette c) {
    final req = _activeRequest ?? {};
    final refCode = req['request_reference']?.toString() ?? 'DEL-PENDING';
    final status = req['status']?.toString() ?? 'REQUESTED';
    final createdAt = req['created_at']?.toString() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SafiClayContainer(
          radius: 24,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.mark_email_read_outlined, color: c.primary, size: 26),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      AppLocalizations.tr('Your account deletion request has been received.'),
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _statusRow('Request Reference', refCode),
              _statusRow('Current Status', status.replaceAll('_', ' ')),
              if (createdAt.isNotEmpty)
                _statusRow('Submitted At', AppFormatters.shortDate(createdAt)),
              _statusRow('Expected Timeframe', 'Immediate once zero balance / within 7 business days'),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SafiClayButton(
          label: AppLocalizations.tr('Refresh Status'),
          isSecondary: true,
          isLoading: _busy,
          onPressed: _loadInitial,
        ),
        const SizedBox(height: 10),
        if (!['COMPLETED', 'CANCELLED', 'PROCESSING'].contains(status.toUpperCase()))
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.error,
              side: BorderSide(color: AppColors.error.withValues(alpha: 0.4)),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: _busy ? null : _cancelRequest,
            child: Text(
              AppLocalizations.tr('Cancel Deletion Request'),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
      ],
    );
  }

  Widget _statusRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              AppLocalizations.tr(label),
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            ),
          ),
          Text(
            value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}
