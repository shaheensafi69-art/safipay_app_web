import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/localization/app_localizations.dart';
import '../../app/theme/app_theme.dart';
import '../services/app_providers.dart';
import 'safipay_components.dart';
import 'safipay_illustrations.dart';

import 'app_back_navigation_scope.dart';

/// Keeps crypto funding and card issuance unavailable until compliance approves KYC.
class KycAccessGate extends ConsumerWidget {
  final Widget child;
  final String productName;

  const KycAccessGate(
      {super.key, required this.child, required this.productName});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider);
    if (profile.isLoading) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body:
            Center(child: CircularProgressIndicator(color: AppColors.primary)),
      );
    }
    if (profile.valueOrNull?.isKycApproved == true) return child;

    final status =
        profile.valueOrNull?.kycStatus.toUpperCase() ?? 'NOT_SUBMITTED';
    final pending = const {'PENDING', 'IN_REVIEW', 'UNDER_REVIEW', 'SUBMITTED'}
        .contains(status);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(leading: const SafiBackButton(), title: Text('${context.tr(productName)} — ${context.tr('KYC Verification')}')),
      body: DedicatedLightSceneBackground(
        tintColor: AppColors.softBlueSurface,
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: SafiClayContainer(
                  radius: 28,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SafiFloatingMotion(
                        distance: 4,
                        child: SafiIllustration(
                          type: pending
                              ? SafiIllustrationType.verificationPending
                              : SafiIllustrationType.identityShield,
                          size: 132,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        pending
                            ? context.tr('Verification in progress')
                            : context.tr('Verify your identity first'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 23, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        pending
                            ? context.tr(
                                'Your documents are waiting for review. Access will be available after approval.')
                            : context.tr(
                                'Complete identity verification and receive approval before accessing this feature.'),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: AppColors.textSecondary, height: 1.5),
                      ),
                      const SizedBox(height: 22),
                      if (pending)
                        SafiClayButton(
                          label: AppLocalizations.tr('View Verification Status'),
                          icon: Icons.hourglass_top_rounded,
                          onPressed: () => context.push('/kyc/pending'),
                        )
                      else
                        SafiClayButton(
                          label: AppLocalizations.tr('Start Identity Verification'),
                          icon: Icons.verified_user_outlined,
                          onPressed: () => context.push('/kyc/introduction'),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
