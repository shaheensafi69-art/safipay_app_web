// ==============================================================================
// SCREEN 07: POST-SIGNUP EMAIL VERIFICATION (6-DIGIT CODE + EMAIL APP CHOOSER)
// File: lib/features/authentication/presentation/verify_email_screen.dart
// ==============================================================================

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/api/supabase_service.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/security/app_security.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/desktop_auth_shell.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';

import '../../../app/localization/app_localizations.dart';

class VerifyEmailScreen extends ConsumerStatefulWidget {
  final String email;
  final String phone;

  const VerifyEmailScreen({
    super.key,
    required this.email,
    this.phone = '',
  });

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  final List<TextEditingController> _otpCtrls =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _otpNodes = List.generate(6, (_) => FocusNode());

  int _resendSeconds = 45;
  Timer? _timer;
  bool _verifying = false;
  bool _checkingApps = false;
  String? _error;

  static final List<_EmailClientOption> _knownEmailApps = [
    _EmailClientOption(
      name: 'Apple Mail',
      subtitle: AppLocalizations.tr('Open default iOS Mail inbox'),
      scheme: 'message://',
      icon: Icons.mail_rounded,
      accentColor: Color(0xFF2B7DE9),
    ),
    _EmailClientOption(
      name: 'Gmail',
      subtitle: AppLocalizations.tr('Open Google Gmail app'),
      scheme: 'googlegmail://',
      icon: Icons.mark_email_unread_rounded,
      accentColor: Color(0xFFEA4335),
    ),
    _EmailClientOption(
      name: 'Microsoft Outlook',
      subtitle: AppLocalizations.tr('Open Outlook inbox'),
      scheme: 'ms-outlook://',
      icon: Icons.email_outlined,
      accentColor: Color(0xFF0078D4),
    ),
    _EmailClientOption(
      name: 'Yahoo Mail',
      subtitle: AppLocalizations.tr('Open Yahoo Mail app'),
      scheme: 'ymail://',
      icon: Icons.inbox_rounded,
      accentColor: Color(0xFF6001D2),
    ),
    _EmailClientOption(
      name: 'Spark Mail',
      subtitle: AppLocalizations.tr('Open Spark inbox'),
      scheme: 'readdle-spark://',
      icon: Icons.send_rounded,
      accentColor: Color(0xFF3E6EF5),
    ),
    _EmailClientOption(
      name: 'Proton Mail',
      subtitle: AppLocalizations.tr('Open encrypted Proton inbox'),
      scheme: 'protonmail://',
      icon: Icons.shield_outlined,
      accentColor: Color(0xFF6D4AFF),
    ),
    _EmailClientOption(
      name: 'Airmail',
      subtitle: AppLocalizations.tr('Open Airmail client'),
      scheme: 'airmail://',
      icon: Icons.flight_takeoff_rounded,
      accentColor: Color(0xFF1E88E5),
    ),
  ];

  String get _code => _otpCtrls.map((c) => c.text.trim()).join();

  @override
  void initState() {
    super.initState();
    _startTimer();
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

  Future<void> _verify6DigitCode() async {
    if (_code.length != 6) {
      setState(() => _error =
          'Please enter the 6-digit verification code sent to your email.');
      return;
    }

    setState(() {
      _verifying = true;
      _error = null;
    });

    try {
      final client = SupabaseService().client;
      final res = await client.auth.verifyOTP(
        email: widget.email,
        token: _code,
        type: OtpType.signup,
      );

      // Sync profile data from signup metadata if session is now active
      final meta = res.user?.userMetadata;
      if (res.session != null && meta != null) {
        try {
          await SupabaseService().upsertFullProfile({
            'first_name': meta['first_name'] ?? '',
            'last_name': meta['last_name'] ?? '',
            'date_of_birth': meta['date_of_birth'],
            'safi_tag': meta['safi_tag'],
            'email': widget.email,
            'phone_number': meta['phone_number'],
            'nationality': meta['nationality'],
            'country_residence': meta['country_residence'],
            'residential_address': meta['residential_address'],
            'billing_address': meta['billing_address'],
            'occupation': meta['occupation'],
            'income_range': meta['income_range'],
            'id_type': meta['id_type'],
            'passport_or_id_number': meta['passport_or_id_number'],
            'personal_number': meta['personal_number'],
            'id_issue_date': meta['id_issue_date'],
            'id_expiry_date': meta['id_expiry_date'],
            'referral_code': meta['referral_code'],
            'preferred_language': 'en',
          });
        } catch (_) {}
      }

      if (!mounted) return;
      refreshAllFinancialData(ref);
      final hasPin = await AppSecurity.isPinSet();
      if (!mounted) return;
      if (hasPin) {
        AppSecurity.markSessionUnlocked();
        context.go(AppSecurity.consumePendingDeepLink() ?? '/home');
      } else {
        context.go('/security/create-pin');
      }
    } catch (e) {
      setState(() => _error = AppException.readable(e));
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  Future<void> _openEmailAppChooser() async {
    setState(() {
      _checkingApps = true;
      _error = null;
    });

    final List<_EmailClientOption> installedApps = [];
    for (final app in _knownEmailApps) {
      try {
        final uri = Uri.parse(app.scheme);
        if (await canLaunchUrl(uri)) {
          installedApps.add(app);
        }
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() => _checkingApps = false);

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  AppLocalizations.tr('Open Email App'),
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  installedApps.isNotEmpty
                      ? 'Choose one of the email apps installed on your device:'
                      : 'Select your system email client to open your inbox:',
                  style:
                      TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 16),
                ...installedApps.map(
                  (app) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: SafiClayContainer(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                      radius: 16,
                      onTap: () async {
                        Navigator.pop(ctx);
                        await launchUrl(
                          Uri.parse(app.scheme),
                          mode: LaunchMode.externalApplication,
                        );
                      },
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: app.accentColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(app.icon,
                                color: app.accentColor, size: 22),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  app.name,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  app.subtitle,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.open_in_new_rounded,
                              size: 18, color: AppColors.primary),
                        ],
                      ),
                    ),
                  ),
                ),
                SafiClayContainer(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  radius: 16,
                  onTap: () async {
                    Navigator.pop(ctx);
                    final launched = await launchUrl(
                      Uri.parse('mailto:'),
                      mode: LaunchMode.externalApplication,
                    );
                    if (!launched && mounted) {
                      setState(() => _error =
                          'Could not locate an email client on this device.');
                    }
                  },
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: AppColors.secondarySurface,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(Icons.apps_rounded,
                            color: AppColors.primary, size: 22),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppLocalizations.tr('Default Email Chooser'),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              AppLocalizations.tr(
                                  'Open your phone’s installed mail app list'),
                              style: TextStyle(
                                  fontSize: 12, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      Icon(AppLocalizations.chevronForward(context),
                          color: AppColors.primary),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _resendCode() async {
    if (_resendSeconds > 0 || widget.email.isEmpty) return;
    setState(() => _error = null);
    try {
      await SupabaseService().client.auth.resend(
            type: OtpType.signup,
            email: widget.email,
            emailRedirectTo: 'safipay://login-callback',
          );
      _startTimer();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              AppLocalizations.tr('Verification email & 6-digit code resent.')),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      setState(() => _error = AppException.readable(e));
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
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
    final targetEmail = widget.email.isNotEmpty
        ? widget.email
        : AppLocalizations.tr('your email address');
    final isDesktop = isDesktopViewport(context);

    final verifyBody = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!isDesktop) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => context.go('/welcome'),
              ),
              Row(
                children: [
                  SafiPayBrandMark(size: 24, showContainer: false),
                  SizedBox(width: 6),
                  Text(
                    AppLocalizations.tr('SafiPay'),
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 48),
            ],
          ),
          const SizedBox(height: 16),
          Center(
            child: SafiFloatingMotion(
              distance: 6,
              child: SafiClayContainer(
                padding: const EdgeInsets.all(16),
                radius: 34,
                child: const SafiIllustration(
                  type: SafiIllustrationType.emailVerification,
                  size: 124,
                ),
              ),
            ),
          ),
          const SizedBox(height: 22),
        ],
        Text(
          AppLocalizations.tr('Verify Your Email'),
          textAlign: isDesktop ? TextAlign.start : TextAlign.center,
          style: TextStyle(
            fontSize: 27,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
            letterSpacing: -0.6,
          ),
        ),
        const SizedBox(height: 10),
        SafiClayContainer(
          padding: const EdgeInsets.all(18),
          radius: 22,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                AppLocalizations.tr(
                    'We sent a verification code & confirmation link to your email:'),
                textAlign: isDesktop ? TextAlign.start : TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                targetEmail,
                textAlign: isDesktop ? TextAlign.start : TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                AppLocalizations.tr('Enter 6-Digit Verification Code'),
                textAlign: isDesktop ? TextAlign.start : TextAlign.center,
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
                  return Flexible(
                      child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 1),
                          child: SizedBox(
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
                          )));
                }),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (_error != null) ...[
          SafiErrorBanner(message: _error!),
          const SizedBox(height: 14),
        ],
        SafiClayButton(
          label: AppLocalizations.tr('Verify 6-Digit Code'),
          icon: Icons.verified_outlined,
          isLoading: _verifying,
          onPressed: _verify6DigitCode,
        ),
        const SizedBox(height: 10),
        SafiClayButton(
          label: AppLocalizations.tr('Open Email App'),
          icon: Icons.mark_email_read_outlined,
          isSecondary: true,
          isLoading: _checkingApps,
          onPressed: _openEmailAppChooser,
        ),
        const SizedBox(height: 10),
        SafiClayButton(
          label: AppLocalizations.tr('Go to Login'),
          icon: Icons.login_rounded,
          isSecondary: true,
          onPressed: () => context.go('/auth/login'),
        ),
        const SizedBox(height: 14),
        Center(
          child: TextButton(
            onPressed: _resendSeconds == 0 ? _resendCode : null,
            child: Text(
              _resendSeconds > 0
                  ? 'Resend code in ${_resendSeconds}s'
                  : 'Resend Verification Code',
              style: TextStyle(
                color: _resendSeconds == 0
                    ? AppColors.primary
                    : AppColors.textMuted,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );

    if (isDesktop) {
      return DesktopAuthSplitShell(
        badge: AppLocalizations.tr('EMAIL VERIFICATION'),
        headline: 'Confirm your\nidentity email.',
        subtitle: AppLocalizations.tr(
            'Enter the 6-digit verification code sent from no-reply@safipay.net or click your confirmation link to activate your account.'),
        highlights: [
          DesktopTrustItem(
            icon: Icons.verified_user_outlined,
            title: AppLocalizations.tr('Zero-Trust Protection'),
            subtitle: AppLocalizations.tr(
                'Mandatory email ownership check before issuing wallets or cards.'),
          ),
          DesktopTrustItem(
            icon: Icons.flash_on_rounded,
            title: AppLocalizations.tr('Instant Activation'),
            subtitle: AppLocalizations.tr(
                'Proceed directly to your 6-digit PIN setup once verified.'),
          ),
        ],
        backLabel: AppLocalizations.tr('Back to Overview'),
        onBack: () => context.go('/welcome'),
        child: verifyBody,
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: DedicatedLightSceneBackground(
        tintColor: AppColors.softBlueSurface,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: verifyBody,
          ),
        ),
      ),
    );
  }
}

class _EmailClientOption {
  final String name;
  final String subtitle;
  final String scheme;
  final IconData icon;
  final Color accentColor;

  const _EmailClientOption({
    required this.name,
    required this.subtitle,
    required this.scheme,
    required this.icon,
    required this.accentColor,
  });
}
