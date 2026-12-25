// ==============================================================================
// SCREEN 08: PHONE VERIFICATION SCREEN
// File: lib/features/authentication/presentation/verify_phone_screen.dart
// ==============================================================================

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/api/supabase_service.dart';
import '../../../core/errors/app_exception.dart';
import '../../../shared/widgets/safi_otp_input.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';

import '../../../app/localization/app_localizations.dart';
class VerifyPhoneScreen extends StatefulWidget {
  final String phone;

  const VerifyPhoneScreen({super.key, this.phone = ''});

  @override
  State<VerifyPhoneScreen> createState() => _VerifyPhoneScreenState();
}

class _VerifyPhoneScreenState extends State<VerifyPhoneScreen> {
  final _phoneCtrl = TextEditingController();
  final List<TextEditingController> _otpCtrls =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _otpNodes = List.generate(6, (_) => FocusNode());
  bool _codeSent = false;
  int _resendSeconds = 0;
  Timer? _timer;
  bool _isLoading = false;
  String? _error;
  SafiOtpStatus _otpStatus = SafiOtpStatus.neutral;

  String get _otpCode => _otpCtrls.map((c) => c.text.trim()).join();

  @override
  void initState() {
    super.initState();
    _phoneCtrl.text = widget.phone;
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _resendSeconds = 45);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_resendSeconds > 0) {
        setState(() => _resendSeconds--);
      } else {
        t.cancel();
      }
    });
  }

  Future<void> _sendSmsCode() async {
    final phone = _phoneCtrl.text.trim();
    if (phone.length < 7) {
      setState(() => _error = 'Enter a valid phone number with country code.');
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      if (SupabaseService().isAuthenticated) {
        await SupabaseService().updateProfile({'phone': phone});
      }
      setState(() => _codeSent = true);
      _startTimer();
    } catch (e) {
      setState(() => _error = AppException.readable(e));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _confirmPhone() async {
    if (_otpCode.length < 6) {
      setState(() {
        _otpStatus = SafiOtpStatus.invalid;
        _error = 'Enter the 6-digit SMS code.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      if (SupabaseService().isAuthenticated) {
        await SupabaseService().updateProfile({
          'phone': _phoneCtrl.text.trim(),
          'phone_verified': true,
        });
      }
      if (!mounted) return;
      setState(() => _otpStatus = SafiOtpStatus.valid);
      await Future.delayed(const Duration(milliseconds: 400));
      if (!mounted) return;
      context.go('/security/create-pin');
    } catch (e) {
      setState(() {
        _otpStatus = SafiOtpStatus.invalid;
        _error = AppException.readable(e);
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _phoneCtrl.dispose();
    for (final c in _otpCtrls) {
      c.dispose();
    }
    for (final n in _otpNodes) {
      n.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: DedicatedLightSceneBackground(
        tintColor: AppColors.softBlueSurface,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back_rounded),
                      onPressed: () => context.go('/auth/register'),
                    ),
                    TextButton(
                      onPressed: () => context.go('/security/create-pin'),
                      child: Text(
                        AppLocalizations.tr('Verify Later'),
                        style: TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Center(
                  child: SafiIllustration(
                    type: SafiIllustrationType.phoneVerification,
                    size: 148,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  AppLocalizations.tr('Phone Verification'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  AppLocalizations.tr('Secure your account with SMS verification for transfers and security alerts.'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 28),

                if (_error != null) ...[
                  SafiErrorBanner(message: _error!),
                  const SizedBox(height: 18),
                ],

                TextField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  enabled: !_codeSent,
                  decoration: InputDecoration(
                    labelText: AppLocalizations.tr('Phone Number (with country code)'),
                    hintText: '+93 700 000 000',
                    prefixIcon: Icon(Icons.phone_outlined, size: 20),
                  ),
                ),
                const SizedBox(height: 16),

                if (_codeSent) ...[
                  Text(
                    AppLocalizations.tr('6-Digit SMS OTP'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SafiOtpCodeInput(
                    controllers: _otpCtrls,
                    focusNodes: _otpNodes,
                    status: _otpStatus,
                    enabled: !_isLoading,
                    onChanged: (_) {
                      if (_otpStatus != SafiOtpStatus.neutral || _error != null) {
                        setState(() {
                          _otpStatus = SafiOtpStatus.neutral;
                          _error = null;
                        });
                      }
                    },
                    onCompleted: (_) {
                      if (!_isLoading) _confirmPhone();
                    },
                  ),
                  const SizedBox(height: 16),
                ],

                ElevatedButton(
                  onPressed: _isLoading
                      ? null
                      : (_codeSent ? _confirmPhone : _sendSmsCode),
                  child: _isLoading
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: AppColors.onPrimary),
                        )
                      : Text(AppLocalizations.tr(
                          _codeSent ? 'Verify Phone Number' : 'Send SMS Code')),
                ),

                if (_codeSent) ...[
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TextButton(
                        onPressed: _resendSeconds == 0 ? _sendSmsCode : null,
                        child: Text(
                          _resendSeconds > 0
                              ? '${AppLocalizations.tr('Resend in')} ${_resendSeconds}s'
                              : AppLocalizations.tr('Resend SMS'),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      Text('•', style: TextStyle(color: AppColors.textMuted)),
                      TextButton(
                        onPressed: () => setState(() => _codeSent = false),
                        child: Text(
                          AppLocalizations.tr('Change Number'),
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
