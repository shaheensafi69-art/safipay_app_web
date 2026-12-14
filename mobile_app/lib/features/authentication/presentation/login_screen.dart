// ==============================================================================
// SCREEN 11: CLAYMORPHIC EMAIL-ONLY LOGIN (PASSWORD + 6-DIGIT EMAIL OTP + PIN)
// File: lib/features/authentication/presentation/login_screen.dart
// ==============================================================================

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/api/supabase_service.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/routing/deep_link_parser.dart';
import '../../../core/security/app_security.dart';
import '../../../core/validators/app_validators.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/desktop_auth_shell.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';

class LoginScreen extends ConsumerStatefulWidget {
  final bool unlockMode;
  final String? redirectTo;

  const LoginScreen({
    super.key,
    this.unlockMode = false,
    this.redirectTo,
  });

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final List<TextEditingController> _otpCtrls =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _otpNodes = List.generate(6, (_) => FocusNode());

  bool _useEmailOtpMode = false;
  bool _otpSent = false;
  int _resendSeconds = 0;
  Timer? _resendTimer;

  bool _rememberDevice = true;
  bool _obscurePass = true;
  bool _isLoading = false;
  bool _showPinUnlock = false;
  String _pin = '';
  String? _error;

  String get _otpCode => _otpCtrls.map((c) => c.text.trim()).join();

  @override
  void initState() {
    super.initState();
    _showPinUnlock = widget.unlockMode && SupabaseService().isAuthenticated;
    if (_showPinUnlock) {
      _tryBiometricUnlock();
    }
  }

  void _startResendTimer() {
    _resendTimer?.cancel();
    setState(() => _resendSeconds = 45);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_resendSeconds > 0) {
        setState(() => _resendSeconds--);
      } else {
        t.cancel();
      }
    });
  }

  Future<void> _tryBiometricUnlock() async {
    final bioEnabled = await AppSecurity.isBiometricsEnabled();
    if (!bioEnabled) return;
    final ok = await AppSecurity.authenticateWithBiometrics(
      reason: 'Unlock SafiPay with Face ID or Fingerprint',
    );
    if (ok && mounted) {
      AppSecurity.markSessionUnlocked();
      unawaited(SupabaseService().recordSecurityEvent(eventType: 'BIOMETRIC_UNLOCK'));
      refreshAllFinancialData(ref);
      final target = SafiDeepLink.sanitizeInternalRedirect(widget.redirectTo) ??
          AppSecurity.consumePendingDeepLink();
      context.go(target ?? '/home');
    }
  }

  Future<void> _handleEmailPasswordLogin() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      await SupabaseService().client.auth.signInWithPassword(
        email: _emailCtrl.text.trim(),
        password: _passwordCtrl.text,
      );

      await AppSecurity.setRememberDevice(_rememberDevice);
      await AppSecurity.syncFromDatabase();
      unawaited(SupabaseService().recordSecurityEvent(eventType: 'PASSWORD_LOGIN'));
      final hasPin = await AppSecurity.isPinSet();

      if (!mounted) return;
      refreshAllFinancialData(ref);
      if (hasPin) {
        setState(() {
          _showPinUnlock = true;
          _pin = '';
          _error = null;
        });
        _tryBiometricUnlock();
      } else {
        AppSecurity.setPendingDeepLink(widget.redirectTo);
        context.go('/security/create-pin');
      }
    } catch (e) {
      setState(() => _error = AppException.readable(e));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _sendEmailOtp() async {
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
      await SupabaseService().client.auth.signInWithOtp(
        email: _emailCtrl.text.trim(),
        shouldCreateUser: false,
      );
      _startResendTimer();
      setState(() => _otpSent = true);
    } catch (e) {
      setState(() => _error = AppException.readable(e));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _verifyEmailOtp() async {
    if (_otpCode.length != 6) {
      setState(() => _error = 'Please enter the 6-digit login code sent to your email.');
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      await SupabaseService().client.auth.verifyOTP(
        email: _emailCtrl.text.trim(),
        token: _otpCode,
        type: OtpType.email,
      );

      await AppSecurity.setRememberDevice(_rememberDevice);
      await AppSecurity.syncFromDatabase();
      unawaited(SupabaseService().recordSecurityEvent(eventType: 'EMAIL_OTP_LOGIN'));
      final hasPin = await AppSecurity.isPinSet();

      if (!mounted) return;
      refreshAllFinancialData(ref);
      if (hasPin) {
        setState(() {
          _showPinUnlock = true;
          _pin = '';
          _error = null;
        });
        _tryBiometricUnlock();
      } else {
        AppSecurity.setPendingDeepLink(widget.redirectTo);
        context.go('/security/create-pin');
      }
    } catch (e) {
      setState(() => _error = AppException.readable(e));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _onPinDigit(String digit) {
    if (_pin.length < 6) {
      setState(() {
        _pin += digit;
        _error = null;
      });
      if (_pin.length == 6) {
        _verifyPin();
      }
    }
  }

  Future<void> _verifyPin() async {
    final ok = await AppSecurity.verifyPin(_pin);
    if (ok && mounted) {
      AppSecurity.markSessionUnlocked();
      unawaited(SupabaseService().recordSecurityEvent(eventType: 'PIN_UNLOCK'));
      refreshAllFinancialData(ref);
      final target = SafiDeepLink.sanitizeInternalRedirect(widget.redirectTo) ??
          AppSecurity.consumePendingDeepLink();
      context.go(target ?? '/home');
    } else {
      setState(() {
        _error = 'Incorrect PIN. Please try again.';
        _pin = '';
      });
    }
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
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
    final isDesktop = isDesktopViewport(context);

    if (_showPinUnlock) {
      final pinBody = Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              children: [
                const SizedBox(height: 12),
                const SafiFloatingMotion(
                  distance: 4,
                  child: SafiPayAppIcon(size: 64),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Welcome Back',
                  style: TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Enter your 6-digit security PIN to unlock SafiPay',
                  style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  SafiErrorBanner(message: _error!),
                ],
              ],
            ),
            SafiPinPad(
              pin: _pin,
              onDigit: _onPinDigit,
              onDelete: () {
                if (_pin.isNotEmpty) {
                  setState(() => _pin = _pin.substring(0, _pin.length - 1));
                }
              },
              onBiometric: _tryBiometricUnlock,
            ),
            TextButton(
              onPressed: () async {
                AppSecurity.lockSession();
                await SupabaseService().client.auth.signOut();
                if (!mounted) return;
                setState(() => _showPinUnlock = false);
              },
              child: const Text(
                'Sign In with Another Account',
                style: TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );

      if (isDesktop) {
        return DesktopAuthSplitShell(
          badge: 'PIN VAULT VERIFICATION',
          headline: 'Unlock Your\nSafiPay Vault.',
          subtitle:
              'Your account is protected by a persistent 6-digit security PIN synced across trusted sessions.',
          leftShowcase: const DesktopEmeraldVisaPreview(),
          highlights: const [
            DesktopTrustItem(
              icon: Icons.fingerprint_rounded,
              title: 'Hardware-Verified Unlock',
              subtitle: 'Instant PIN & biometric authorization before card/fund actions.',
            ),
            DesktopTrustItem(
              icon: Icons.security_outlined,
              title: 'Session IP & Device Audit',
              subtitle: 'Every unlock records timestamp, browser/device model, and origin.',
            ),
          ],
          maxFormWidth: 460,
          onBack: () => context.go('/welcome'),
          child: SingleChildScrollView(child: pinBody),
        );
      }

      return Scaffold(
        backgroundColor: AppColors.background,
        body: DedicatedLightSceneBackground(
          tintColor: AppColors.secondarySurface,
          child: SafeArea(child: pinBody),
        ),
      );
    }

    final loginFormContent = SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
                  const SizedBox(height: 6),
                  Center(
                    child: SafiFloatingMotion(
                      distance: 5,
                      child: SafiClayContainer(
                        padding: const EdgeInsets.all(14),
                        radius: 26,
                        child: const SafiPayAppIcon(size: 62),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Welcome Back to SafiPay',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Sign in securely with your email password or a 6-digit email OTP code.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.45),
                  ),
                  const SizedBox(height: 20),

                  // Email-Only Login Method Toggle: Password vs 6-Digit Email Code
                  SafiClayContainer(
                    padding: const EdgeInsets.all(4),
                    radius: 16,
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() {
                              _useEmailOtpMode = false;
                              _otpSent = false;
                              _error = null;
                            }),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              decoration: BoxDecoration(
                                color: !_useEmailOtpMode
                                    ? AppColors.primaryDark
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                'Password',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                  color: !_useEmailOtpMode
                                      ? AppColors.white
                                      : AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() {
                              _useEmailOtpMode = true;
                              _error = null;
                            }),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              decoration: BoxDecoration(
                                color: _useEmailOtpMode
                                    ? AppColors.primaryDark
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                '6-Digit Email Code',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                  color: _useEmailOtpMode
                                      ? AppColors.white
                                      : AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  if (_error != null) ...[
                    SafiErrorBanner(message: _error!),
                    const SizedBox(height: 16),
                  ],

                  SafiClayContainer(
                    padding: const EdgeInsets.all(20),
                    radius: 24,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          validator: AppValidators.email,
                          decoration: const InputDecoration(
                            labelText: 'Email Address',
                            hintText: 'you@safipay.net',
                            prefixIcon: Icon(Icons.mail_outline_rounded, size: 20),
                          ),
                        ),

                        if (!_useEmailOtpMode) ...[
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _passwordCtrl,
                            obscureText: _obscurePass,
                            validator: (v) => AppValidators.requiredField(v, label: 'Password'),
                            decoration: InputDecoration(
                              labelText: 'Password',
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
                          const SizedBox(height: 10),
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            runSpacing: 4,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Checkbox(
                                    value: _rememberDevice,
                                    activeColor: AppColors.primary,
                                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    onChanged: (v) => setState(() => _rememberDevice = v ?? true),
                                  ),
                                  const Text(
                                    'Remember device',
                                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                  ),
                                ],
                              ),
                              TextButton(
                                onPressed: () => context.go('/auth/forgot-password'),
                                child: const Text(
                                  'Forgot Password?',
                                  style: TextStyle(
                                    color: AppColors.primary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ] else if (_otpSent) ...[
                          const SizedBox(height: 18),
                          const Text(
                            'Enter 6-Digit Email Code',
                            textAlign: TextAlign.center,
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
                                width: 42,
                                height: 52,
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
                          const SizedBox(height: 10),
                          TextButton(
                            onPressed: _resendSeconds == 0 ? _sendEmailOtp : null,
                            child: Text(
                              _resendSeconds > 0
                                  ? 'Resend code in ${_resendSeconds}s'
                                  : 'Resend 6-Digit Code',
                              style: TextStyle(
                                color: _resendSeconds == 0
                                    ? AppColors.primary
                                    : AppColors.textMuted,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),

                  SafiClayButton(
                    label: !_useEmailOtpMode
                        ? 'Log In'
                        : (_otpSent ? 'Verify Code & Log In' : 'Send 6-Digit Code'),
                    icon: !_useEmailOtpMode
                        ? Icons.login_rounded
                        : (_otpSent ? Icons.verified_outlined : Icons.send_rounded),
                    isLoading: _isLoading,
                    onPressed: !_useEmailOtpMode
                        ? _handleEmailPasswordLogin
                        : (_otpSent ? _verifyEmailOtp : _sendEmailOtp),
                  ),

                  if (SupabaseService().isAuthenticated) ...[
                    const SizedBox(height: 12),
                    SafiClayButton(
                      label: 'Sign In with Biometrics',
                      icon: Icons.fingerprint_rounded,
                      isSecondary: true,
                      onPressed: _tryBiometricUnlock,
                    ),
                  ],
                  const SizedBox(height: 20),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        "New to SafiPay? ",
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                      ),
                      GestureDetector(
                        onTap: () => context.go('/auth/register'),
                        child: const Text(
                          'Create Account',
                          style: TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.lock_outline_rounded, size: 13, color: AppColors.textMuted),
                      SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          'Protected by 256-bit encryption & SafiPay PIN Vault',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );

    if (isDesktop) {
      return DesktopAuthSplitShell(
        badge: 'SECURE WEB BANKING ACCESS',
        headline: 'Sign In to Your\nSafiPay Account.',
        subtitle:
            'Access your USD ledger, permanent USDT & USDC vault addresses, and virtual Visa cards seamlessly from desktop or mobile.',
        leftShowcase: const DesktopEmeraldVisaPreview(),
        highlights: const [
          DesktopTrustItem(
            icon: Icons.mark_email_read_outlined,
            title: 'Password or 6-Digit Email OTP',
            subtitle: 'Flexible email-verified authentication powered by SafiPay Security.',
          ),
          DesktopTrustItem(
            icon: Icons.shield_outlined,
            title: 'Zero-Float Ledger & R2 Compliance',
            subtitle: 'Every financial movement is protected by server-side cryptographic checks.',
          ),
        ],
        maxFormWidth: 500,
        onBack: () => context.go('/welcome'),
        topRightAction: TextButton(
          onPressed: () => context.go('/auth/register'),
          child: const Text(
            'New here? Create Account',
            style: TextStyle(
              color: AppColors.primary,
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
        ),
        child: loginFormContent,
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go('/welcome'),
        ),
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SafiPayBrandMark(size: 24, showContainer: false),
            SizedBox(width: 8),
            Text('Sign In'),
          ],
        ),
      ),
      body: DedicatedLightSceneBackground(
        tintColor: AppColors.secondarySurface,
        child: SafeArea(child: loginFormContent),
      ),
    );
  }
}
