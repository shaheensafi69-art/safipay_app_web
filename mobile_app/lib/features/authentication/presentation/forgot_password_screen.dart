// ==============================================================================
// SCREENS 12 & 13: FORGOT PASSWORD (EMAIL -> CODE -> NEW PASSWORD -> AUTO LOGIN)
// File: lib/features/authentication/presentation/forgot_password_screen.dart
// ==============================================================================

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/api/supabase_service.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/security/app_security.dart';
import '../../../core/validators/app_validators.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/desktop_auth_shell.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';

import '../../../app/localization/app_localizations.dart';
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _emailCtrl = TextEditingController();
  final List<TextEditingController> _otpCtrls =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _otpNodes = List.generate(6, (_) => FocusNode());
  final _newPassCtrl = TextEditingController();
  final _confirmPassCtrl = TextEditingController();

  int _step = 0; // 0 = email, 1 = 6-digit email code + new password, 2 = auto-login success
  bool _obscurePass = true;
  int _resendSeconds = 0;
  Timer? _timer;
  bool _isLoading = false;
  String? _error;

  String get _code => _otpCtrls.map((c) => c.text.trim()).join();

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

  Future<void> _sendRecoveryCode() async {
    final err = AppValidators.email(_emailCtrl.text);
    if (err != null) {
      setState(() => _error = err);
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      await SupabaseService().client.auth.resetPasswordForEmail(
        _emailCtrl.text.trim(),
      );
      _startTimer();
      setState(() => _step = 1);
    } catch (e) {
      setState(() => _error = AppException.readable(e));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _verifyResetAndAutoLogin() async {
    if (_code.length != 6) {
      setState(() => _error = 'Please enter the 6-digit recovery code sent to your email.');
      return;
    }
    final passErr = AppValidators.password(_newPassCtrl.text);
    if (passErr != null) {
      setState(() => _error = passErr);
      return;
    }
    if (_newPassCtrl.text != _confirmPassCtrl.text) {
      setState(() => _error = 'Passwords do not match.');
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final email = _emailCtrl.text.trim();
      final client = SupabaseService().client;

      // 1. Verify OTP recovery code (creates an authenticated session)
      await client.auth.verifyOTP(
        email: email,
        token: _code,
        type: OtpType.recovery,
      );

      // 2. Update the user's password
      await client.auth.updateUser(UserAttributes(password: _newPassCtrl.text));

      // 3. Ensure fresh session via password sign-in (automatic login)
      await client.auth.signInWithPassword(
        email: email,
        password: _newPassCtrl.text,
      );

      if (!mounted) return;
      refreshAllFinancialData(ref);
      setState(() {
        _isLoading = false;
        _step = 2;
      });

      // Automatically continue into the app after brief confirmation animation
      await Future.delayed(const Duration(milliseconds: 1300));
      if (!mounted) return;
      final hasPin = await AppSecurity.isPinSet();
      if (!mounted) return;
      if (hasPin) {
        AppSecurity.markSessionUnlocked();
        context.go(AppSecurity.consumePendingDeepLink() ?? '/home');
      } else {
        context.go('/security/create-pin');
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _error = AppException.readable(e);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _emailCtrl.dispose();
    for (final c in _otpCtrls) {
      c.dispose();
    }
    for (final n in _otpNodes) {
      n.dispose();
    }
    _newPassCtrl.dispose();
    _confirmPassCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_step == 2) {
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
                  Center(
                    child: SafiFloatingMotion(
                      distance: 5,
                      child: SafiClayContainer(
                        padding: const EdgeInsets.all(18),
                        radius: 34,
                        child: const SafiIllustration(
                          type: SafiIllustrationType.verificationApproved,
                          size: 140,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  Text(
                    AppLocalizations.tr('Password Updated & Signed In'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    AppLocalizations.tr('Signing you into your SafiPay account automatically...'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, color: AppColors.textSecondary, height: 1.5),
                  ),
                  const SizedBox(height: 26),
                  Center(child: CircularProgressIndicator(color: AppColors.primary)),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final formContent = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!isDesktopViewport(context)) ...[
          Center(
            child: SafiFloatingMotion(
              distance: 4,
              child: SafiClayContainer(
                padding: const EdgeInsets.all(14),
                radius: 28,
                child: const SafiIllustration(
                  type: SafiIllustrationType.emailVerification,
                  size: 112,
                ),
              ),
            ),
          ),
          const SizedBox(height: 22),
        ],
        Text(
          AppLocalizations.tr(
              _step == 0 ? 'Forgot Password?' : 'Enter Code & New Password'),
          textAlign:
              isDesktopViewport(context) ? TextAlign.start : TextAlign.center,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Text(
          _step == 0
              ? AppLocalizations.tr(
                  'Enter your registered email address and we will send a 6-digit verification code.')
              : '${AppLocalizations.tr('Enter the 6-digit code sent to')} ${_emailCtrl.text.trim()} ${AppLocalizations.tr('and choose your new password to log in automatically.')}',
          textAlign:
              isDesktopViewport(context) ? TextAlign.start : TextAlign.center,
          style: TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.45),
        ),
        const SizedBox(height: 22),

        if (_error != null) ...[
          SafiErrorBanner(message: _error!),
          const SizedBox(height: 16),
        ],

        AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          child: _step == 0
              ? SafiClayContainer(
                  key: const ValueKey('step0'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          labelText: AppLocalizations.tr('Registered Email Address'),
                          hintText: 'you@safipay.net',
                          prefixIcon: Icon(Icons.mail_outline_rounded, size: 20),
                        ),
                      ),
                      const SizedBox(height: 20),
                      SafiClayButton(
                        label: AppLocalizations.tr('Send Recovery Code'),
                        icon: Icons.send_rounded,
                        isLoading: _isLoading,
                        onPressed: _sendRecoveryCode,
                      ),
                    ],
                  ),
                )
              : SafiClayContainer(
                  key: const ValueKey('step1'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        AppLocalizations.tr('6-Digit Email Code'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: List.generate(6, (i) {
                          return SizedBox(
                            width: 44,
                            height: 54,
                            child: TextField(
                              controller: _otpCtrls[i],
                              focusNode: _otpNodes[i],
                              textAlign: TextAlign.center,
                              maxLength: 1,
                              keyboardType: TextInputType.number,
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                              ),
                              decoration: const InputDecoration(
                                counterText: '',
                                contentPadding: EdgeInsets.zero,
                              ),
                              onChanged: (v) {
                                if (v.isNotEmpty && i < 5) {
                                  _otpNodes[i + 1].requestFocus();
                                } else if (v.isEmpty && i > 0) {
                                  _otpNodes[i - 1].requestFocus();
                                }
                              },
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 18),
                      TextField(
                        controller: _newPassCtrl,
                        obscureText: _obscurePass,
                        decoration: InputDecoration(
                          labelText: AppLocalizations.tr('New Password'),
                          prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePass
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              size: 20,
                            ),
                            onPressed: () => setState(() => _obscurePass = !_obscurePass),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _confirmPassCtrl,
                        obscureText: _obscurePass,
                        decoration: InputDecoration(
                          labelText: AppLocalizations.tr('Confirm New Password'),
                          prefixIcon: Icon(Icons.lock_outline_rounded, size: 20),
                        ),
                      ),
                      const SizedBox(height: 20),
                      SafiClayButton(
                        label: AppLocalizations.tr('Update Password & Log In'),
                        icon: Icons.check_circle_outline_rounded,
                        isLoading: _isLoading,
                        onPressed: _verifyResetAndAutoLogin,
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _resendSeconds == 0 ? _sendRecoveryCode : null,
                        child: Text(
                          _resendSeconds > 0
                              ? 'Resend code in ${_resendSeconds}s'
                              : 'Resend Recovery Code',
                          style: TextStyle(
                            color: _resendSeconds == 0
                                ? AppColors.primary
                                : AppColors.textMuted,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );

    if (isDesktopViewport(context)) {
      return DesktopAuthSplitShell(
        badge: AppLocalizations.tr('ACCOUNT RECOVERY'),
        headline: 'Restore access\nin seconds.',
        subtitle:
            AppLocalizations.tr('We verify your registered email with a time-limited 6-digit recovery token and keep your PIN and biometric lock safely intact.'),
        highlights: [
          DesktopTrustItem(
            icon: Icons.mark_email_read_outlined,
            title: AppLocalizations.tr('6-Digit Email OTP'),
            subtitle: AppLocalizations.tr('Single-use encrypted code delivered via SafiPay SMTP.'),
          ),
          DesktopTrustItem(
            icon: Icons.lock_reset_rounded,
            title: AppLocalizations.tr('Instant Password Reset'),
            subtitle: AppLocalizations.tr('Update credentials and re-enter your vault seamlessly.'),
          ),
        ],
        backLabel: _step == 1 ? 'Change Email' : 'Back to Login',
        onBack: () {
          if (_step == 1) {
            setState(() {
              _step = 0;
              _error = null;
            });
          } else {
            context.go('/auth/login');
          }
        },
        child: formContent,
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (_step == 1) {
              setState(() {
                _step = 0;
                _error = null;
              });
            } else {
              context.go('/auth/login');
            }
          },
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SafiPayBrandMark(size: 24, showContainer: false),
            SizedBox(width: 8),
            Flexible(child: Text(AppLocalizations.tr('Reset Password'))),
          ],
        ),
      ),
      body: DedicatedLightSceneBackground(
        tintColor: AppColors.softBlueSurface,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: formContent,
          ),
        ),
      ),
    );
  }
}
