// ==============================================================================
// SCREEN 10: ENABLE BIOMETRICS SCREEN
// File: lib/features/authentication/presentation/enable_biometrics_screen.dart
// ==============================================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/notifications/push_notification_service.dart';
import '../../../core/security/app_security.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/app_back_navigation_scope.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';

import '../../../app/localization/app_localizations.dart';
class EnableBiometricsScreen extends ConsumerStatefulWidget {
  const EnableBiometricsScreen({super.key});

  @override
  ConsumerState<EnableBiometricsScreen> createState() =>
      _EnableBiometricsScreenState();
}

class _EnableBiometricsScreenState extends ConsumerState<EnableBiometricsScreen> {
  bool _isLoading = false;

  Future<void> _enable() async {
    setState(() => _isLoading = true);
    final supported = await AppSecurity.isBiometricsSupported();
    if (supported) {
      final ok = await AppSecurity.authenticateWithBiometrics(
        reason: 'Enable biometric authentication for SafiPay',
      );
      await AppSecurity.setBiometricsEnabled(ok);
    } else {
      await AppSecurity.setBiometricsEnabled(true);
    }
    if (!mounted) return;
    setState(() => _isLoading = false);
    AppSecurity.markSessionUnlocked();
    unawaited(
        PushNotificationService.instance.ensureRegistered(forceRefresh: true));
    refreshAllFinancialData(ref);
    context.go(AppSecurity.consumePendingDeepLink() ?? '/home');
  }

  Future<void> _skip() async {
    await AppSecurity.setBiometricsEnabled(false);
    if (!mounted) return;
    AppSecurity.markSessionUnlocked();
    unawaited(
        PushNotificationService.instance.ensureRegistered(forceRefresh: true));
    refreshAllFinancialData(ref);
    context.go(AppSecurity.consumePendingDeepLink() ?? '/home');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: DedicatedLightSceneBackground(
        tintColor: AppColors.secondarySurface,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const SafiBackButton(),
                    TextButton(
                      onPressed: _skip,
                      child: Text(
                        AppLocalizations.tr('Skip for Now'),
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                const Center(
                  child: SafiIllustration(
                    type: SafiIllustrationType.onboardingSecurity,
                    size: 168,
                  ),
                ),
                const SizedBox(height: 32),
                Text(
                  AppLocalizations.tr('Enable Face ID & Fingerprint'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  AppLocalizations.tr('Use biometric authentication for fast sign-in and extra protection when viewing your Visa card details or approving transfers.'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 24),
                SafiCardContainer(
                  padding: EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(Icons.verified_user_outlined, color: AppColors.primary, size: 22),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          AppLocalizations.tr('Biometric templates remain encrypted on your device and never leave your phone.'),
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                ElevatedButton.icon(
                  onPressed: _isLoading ? null : _enable,
                  icon: const Icon(Icons.fingerprint_rounded),
                  label: Text(AppLocalizations.tr(_isLoading ? 'Verifying...' : 'Enable Biometrics')),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
