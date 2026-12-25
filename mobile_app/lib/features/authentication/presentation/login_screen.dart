// ==============================================================================
// SCREEN 11: CLAYMORPHIC EMAIL-ONLY LOGIN (PASSWORD + 6-DIGIT EMAIL OTP + PIN)
// File: lib/features/authentication/presentation/login_screen.dart
// ==============================================================================

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/api/supabase_service.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/notifications/push_notification_service.dart';
import '../../../core/routing/deep_link_parser.dart';
import '../../../core/security/app_security.dart';
import '../../../core/security/web_passkey_service.dart';
import '../../../core/validators/app_validators.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/desktop_auth_shell.dart';
import '../../../shared/widgets/safi_otp_input.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';

import '../../../app/localization/app_localizations.dart';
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
  SafiOtpStatus _otpStatus = SafiOtpStatus.neutral;

  String get _otpCode => _otpCtrls.map((c) => c.text.trim()).join();

  @override
  void initState() {
    super.initState();
    _showPinUnlock = widget.unlockMode && SupabaseService().isAuthenticated;
    if (_showPinUnlock && !kIsWeb) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _tryBiometricUnlock();
      });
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
    if (kIsWeb) return;
    final bioEnabled = await AppSecurity.isBiometricsEnabled();
    if (!bioEnabled) return;
    final ok = await AppSecurity.authenticateWithBiometrics(
      reason: 'Unlock SafiPay with Face ID or Fingerprint',
    );
    if (ok && mounted) {
      AppSecurity.markSessionUnlocked();
      unawaited(PushNotificationService.instance.ensureRegistered(forceRefresh: true));
      unawaited(SupabaseService().recordSecurityEvent(
          eventType: 'BIOMETRIC_UNLOCK', isNewLogin: false));
      refreshAllFinancialData(ref);
      final target = SafiDeepLink.sanitizeInternalRedirect(widget.redirectTo) ??
          AppSecurity.consumePendingDeepLink();
      context.go(target ?? '/home');
    }
  }

  Future<void> _signInWithPasskey() async {
    if (_isLoading) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final expectedUser =
          _showPinUnlock ? SupabaseService().currentUser?.id : null;
      await WebPasskeyService.signIn(expectedUserId: expectedUser);
      await AppSecurity.syncFromDatabase();
      AppSecurity.markSessionUnlocked();
      unawaited(PushNotificationService.instance.ensureRegistered(forceRefresh: true));
      unawaited(SupabaseService().recordSecurityEvent(
        eventType: expectedUser != null ? 'PASSKEY_UNLOCK' : 'PASSKEY_LOGIN',
        isNewLogin: expectedUser == null,
      ));
      if (!mounted) return;
      refreshAllFinancialData(ref);
      final target = SafiDeepLink.sanitizeInternalRedirect(widget.redirectTo) ??
          AppSecurity.consumePendingDeepLink();
      context.go(target ?? '/home');
    } catch (e) {
      if (mounted) {
        setState(() => _error =
            'Passkey sign in was cancelled or could not be verified. Try again or use your PIN or password.');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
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
      TextInput.finishAutofillContext();

      await AppSecurity.setRememberDevice(_rememberDevice);
      await AppSecurity.syncFromDatabase();
      unawaited(PushNotificationService.instance.ensureRegistered(forceRefresh: true));
      unawaited(SupabaseService()
          .recordSecurityEvent(eventType: 'PASSWORD_LOGIN', isNewLogin: true));
      final hasPin = await AppSecurity.isPinSet();

      if (!mounted) return;
      setState(() => _otpStatus = SafiOtpStatus.valid);
      await Future.delayed(const Duration(milliseconds: 420));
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
      setState(() {
        _otpStatus = SafiOtpStatus.invalid;
        _error = AppException.readable(e);
      });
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
      setState(() =>
          _error = 'Please enter the 6-digit login code sent to your email.');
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
      unawaited(SupabaseService()
          .recordSecurityEvent(eventType: 'EMAIL_OTP_LOGIN', isNewLogin: true));
      final hasPin = await AppSecurity.isPinSet();

      if (!mounted) return;
      setState(() => _otpStatus = SafiOtpStatus.valid);
      await Future.delayed(const Duration(milliseconds: 420));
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
      setState(() {
        _otpStatus = SafiOtpStatus.invalid;
        _error = AppException.readable(e);
      });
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
    final res = await AppSecurity.verifyPinDetailed(_pin);
    if (res.ok && mounted) {
      AppSecurity.markSessionUnlocked();
      unawaited(PushNotificationService.instance.ensureRegistered(forceRefresh: true));
      unawaited(SupabaseService()
          .recordSecurityEvent(eventType: 'PIN_UNLOCK', isNewLogin: false));
      refreshAllFinancialData(ref);
      final target = SafiDeepLink.sanitizeInternalRedirect(widget.redirectTo) ??
          AppSecurity.consumePendingDeepLink();
      context.go(target ?? '/home');
    } else if (mounted) {
      String msg;
      if (res.lockedFor != null) {
        final secs = res.lockedFor!.inSeconds;
        msg = secs >= 60
            ? 'Too many failed PIN attempts. Locked for ${(secs / 60).ceil()}m.'
            : 'Too many failed PIN attempts. Try again in ${secs}s.';
      } else if (res.attemptsRemaining > 0) {
        msg =
            'Incorrect PIN. ${res.attemptsRemaining} attempt${res.attemptsRemaining == 1 ? '' : 's'} remaining before lockout.';
      } else {
        msg = 'Incorrect PIN. Please try again.';
      }
      setState(() {
        _error = msg;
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
                Text(
                  AppLocalizations.tr('Welcome Back'),
                  style: TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  AppLocalizations.tr('Enter your 6-digit security PIN to unlock SafiPay'),
                  style:
                      TextStyle(fontSize: 13, color: AppColors.textSecondary),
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
              onBiometric: kIsWeb
                  ? (WebPasskeyService.supported && !_isLoading
                      ? _signInWithPasskey
                      : null)
                  : _tryBiometricUnlock,
              biometricTooltip:
                  kIsWeb ? 'Unlock with device passkey' : 'Biometric unlock',
              highlightBiometric: kIsWeb,
            ),
            if (WebPasskeyService.supported)
              TextButton.icon(
                onPressed: _isLoading ? null : _signInWithPasskey,
                icon: const Icon(Icons.key_rounded, size: 18),
                label: Text(AppLocalizations.tr('Unlock with Passkey')),
              ),
            TextButton(
              onPressed: () async {
                AppSecurity.lockSession();
                await SupabaseService().signOutCurrentDevice();
                if (!mounted) return;
                setState(() => _showPinUnlock = false);
              },
              child: Text(
                AppLocalizations.tr('Sign In with Another Account'),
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
          badge: AppLocalizations.tr('PIN VAULT VERIFICATION'),
          headline: 'Unlock Your\nSafiPay Vault.',
          subtitle:
              AppLocalizations.tr('Your account is protected by a persistent 6-digit security PIN synced across trusted sessions.'),
          leftShowcase: const DesktopEmeraldVisaPreview(),
          highlights: [
            DesktopTrustItem(
              icon: Icons.fingerprint_rounded,
              title: AppLocalizations.tr('Hardware-Verified Unlock'),
              subtitle:
                  AppLocalizations.tr('Instant PIN & biometric authorization before card/fund actions.'),
            ),
            DesktopTrustItem(
              icon: Icons.security_outlined,
              title: AppLocalizations.tr('Session IP & Device Audit'),
              subtitle:
                  AppLocalizations.tr('Every unlock records timestamp, browser/device model, and origin.'),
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
            Text(
              AppLocalizations.tr('Welcome Back to SafiPay'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                letterSpacing: -0.6,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              AppLocalizations.tr('Sign in securely with your email password or a 6-digit email OTP code.'),
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 13, color: AppColors.textSecondary, height: 1.45),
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
                          AppLocalizations.tr('Password'),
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
                          AppLocalizations.tr('6-Digit Email Code'),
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
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: _useEmailOtpMode
                          ? TextInputAction.done
                          : TextInputAction.next,
                      autofillHints: const [
                        AutofillHints.username,
                        AutofillHints.email,
                      ],
                      validator: AppValidators.email,
                      decoration: InputDecoration(
                        labelText: AppLocalizations.tr('Email Address'),
                        hintText: 'you@safipay.net',
                        prefixIcon: Icon(Icons.mail_outline_rounded, size: 20),
                      ),
                    ),
                    if (!_useEmailOtpMode) ...[
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _passwordCtrl,
                        obscureText: _obscurePass,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.password],
                        onFieldSubmitted: (_) => _handleEmailPasswordLogin(),
                        validator: (v) =>
                            AppValidators.requiredField(v, label: AppLocalizations.tr('Password')),
                        decoration: InputDecoration(
                          labelText: AppLocalizations.tr('Password'),
                          prefixIcon:
                              const Icon(Icons.lock_outline_rounded, size: 20),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePass
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              size: 20,
                            ),
                            onPressed: () =>
                                setState(() => _obscurePass = !_obscurePass),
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
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              onChanged: (v) =>
                                  setState(() => _rememberDevice = v ?? true),
                            ),
                            Text(
                              AppLocalizations.tr('Remember device'),
                              style: TextStyle(
                                  fontSize: 12, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                        TextButton(
                          onPressed: () => context.go('/auth/forgot-password'),
                          child: Text(
                            AppLocalizations.tr('Forgot Password?'),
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
                    Text(
                      AppLocalizations.tr('Enter 6-Digit Email Code'),
                      textAlign: TextAlign.center,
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
                        if (!_isLoading) _verifyEmailOtp();
                      },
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

            if (WebPasskeyService.supported) ...[
              const SizedBox(height: 12),
              SafiClayButton(
                label: AppLocalizations.tr('Sign In with Passkey'),
                icon: Icons.key_rounded,
                isSecondary: true,
                onPressed: _isLoading ? null : _signInWithPasskey,
              ),
            ],
            if (!kIsWeb && SupabaseService().isAuthenticated) ...[
              const SizedBox(height: 12),
              SafiClayButton(
                label: AppLocalizations.tr('Sign In with Biometrics'),
                icon: Icons.fingerprint_rounded,
                isSecondary: true,
                onPressed: _tryBiometricUnlock,
              ),
            ],
            const SizedBox(height: 20),

            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.center,
              children: [
                Text(
                  AppLocalizations.tr("New to SafiPay? "),
                  style:
                      TextStyle(color: AppColors.textSecondary, fontSize: 13),
                ),
                GestureDetector(
                  onTap: () => context.go('/auth/register'),
                  child: Text(
                    AppLocalizations.tr('Create Account'),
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

            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.lock_outline_rounded,
                    size: 13, color: AppColors.textMuted),
                SizedBox(width: 5),
                Flexible(
                  child: Text(
                    AppLocalizations.tr('Protected by 256-bit encryption & SafiPay PIN Vault'),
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
        badge: AppLocalizations.tr('SECURE WEB BANKING ACCESS'),
        headline: AppLocalizations.tr('Sign In to Your\nSafiPay Account.'),
        subtitle:
            AppLocalizations.tr('Access your USD ledger, permanent USDT & USDC vault addresses, and virtual Visa cards seamlessly from desktop or mobile.'),
        leftShowcase: const DesktopEmeraldVisaPreview(),
        highlights: [
          DesktopTrustItem(
            icon: Icons.mark_email_read_outlined,
            title: AppLocalizations.tr('Password or 6-Digit Email OTP'),
            subtitle:
                AppLocalizations.tr('Flexible email-verified authentication powered by SafiPay Security.'),
          ),
          DesktopTrustItem(
            icon: Icons.shield_outlined,
            title: AppLocalizations.tr('Zero-Float Ledger & R2 Compliance'),
            subtitle:
                AppLocalizations.tr('Every financial movement is protected by server-side cryptographic checks.'),
          ),
        ],
        maxFormWidth: 500,
        onBack: () => context.go('/welcome'),
        topRightAction: TextButton(
          onPressed: () => context.go('/auth/register'),
          child: Text(
            AppLocalizations.tr('New here? Create Account'),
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
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SafiPayBrandMark(size: 24, showContainer: false),
            SizedBox(width: 8),
            Text(AppLocalizations.tr('Sign In')),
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
