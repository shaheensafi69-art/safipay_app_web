// ==============================================================================
// SCREEN 14: VERIFICATION INTRODUCTION
// File: lib/features/verification/presentation/kyc_intro_screen.dart
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';

import '../../../app/localization/app_localizations.dart';
class KycIntroScreen extends ConsumerWidget {
  const KycIntroScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(userProfileProvider).valueOrNull?.kycStatus;
    final statusRoute = switch (status?.toUpperCase()) {
      'PENDING' ||
      'SUBMITTED' ||
      'IN_REVIEW' ||
      'UNDER_REVIEW' =>
        '/kyc/pending',
      'APPROVED' || 'VERIFIED' => '/kyc/approved',
      'REJECTED' || 'DENIED' || 'RESUBMIT_REQUIRED' => '/kyc/rejected',
      _ => null,
    };
    if (statusRoute != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.go(statusRoute);
      });
      return Scaffold(
        backgroundColor: AppColors.background,
        body:
            Center(child: CircularProgressIndicator(color: AppColors.primary)),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go('/home'),
        ),
        title: Text(AppLocalizations.tr('Identity Verification')),
      ),
      body: DedicatedLightSceneBackground(
        tintColor: AppColors.softBlueSurface,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(
                  child: SafiIllustration(
                    type: SafiIllustrationType.identityShield,
                    size: 152,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Verify Your Identity',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  AppLocalizations.tr('To protect your account and meet international card program compliance, please complete these quick verification steps.'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 24),
                SafiCardContainer(
                  child: Column(
                    children: [
                      _ChecklistRow(
                        icon: Icons.badge_outlined,
                        title: AppLocalizations.tr('Government-Issued ID or Passport'),
                        subtitle:
                            AppLocalizations.tr('Valid Afghan Passport, Residence Permit, or National ID.'),
                      ),
                      const Divider(height: 24),
                      _ChecklistRow(
                        icon: Icons.face_retouching_natural_outlined,
                        title: AppLocalizations.tr('Selfie Verification'),
                        subtitle:
                            AppLocalizations.tr('Voice-guided liveness video and a matching still photo.'),
                      ),
                      const Divider(height: 24),
                      _ChecklistRow(
                        icon: Icons.location_on_outlined,
                        title: AppLocalizations.tr('Residential Address'),
                        subtitle:
                            AppLocalizations.tr('Current residential street, city, and postal details.'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: AppColors.softBlueSurface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline_rounded,
                          color: AppColors.info, size: 20),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          AppLocalizations.tr('Your documents are encrypted and stored privately in our compliance vault. Status updates once reviewed by our compliance team.'),
                          style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                              height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                ElevatedButton(
                  onPressed: () => context.go('/kyc/personal-information'),
                  child: Text(AppLocalizations.tr('Start Verification')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChecklistRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _ChecklistRow({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: AppColors.secondarySurface,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: AppColors.primary, size: 22),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: TextStyle(
                    fontSize: 12, color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
