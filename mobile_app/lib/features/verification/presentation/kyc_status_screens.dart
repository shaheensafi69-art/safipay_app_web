// ==============================================================================
// SCREENS 24, 25, 26 & 27: VERIFICATION STATUS SCREENS (CLAYMORPHIC)
// File: lib/features/verification/presentation/kyc_status_screens.dart
// World-class Approved Certificate UI + R2-backed Pending & Resubmit views.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/country_picker.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';

/// Screen 24: Verification Pending
class KycPendingScreen extends ConsumerWidget {
  const KycPendingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider).valueOrNull;
    final latestKyc = ref.watch(latestKycProvider).valueOrNull;
    final refId = profile?.id.isNotEmpty == true
        ? 'KYC-${profile!.id.substring(0, 8).toUpperCase()}'
        : 'KYC-SUBMITTED';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Verification Status')),
      body: DedicatedLightSceneBackground(
        tintColor: AppColors.softBlueSurface,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(
                  child: SafiFloatingMotion(
                    distance: 5,
                    child: SafiIllustration(
                      type: SafiIllustrationType.verificationPending,
                      size: 156,
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                const Center(
                  child: SafiStatusBadge(
                    label: 'UNDER COMPLIANCE REVIEW',
                    textColor: AppColors.info,
                    bgColor: AppColors.infoSoft,
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Verification Pending',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Your documents are encrypted in our Cloudflare R2 Private Vault and queued for compliance officer inspection.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: AppColors.textSecondary,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 22),

                SafiClayContainer(
                  radius: 24,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: [
                      _StatusDetailRow('Submission Reference', refId),
                      const Divider(height: 20),
                      _StatusDetailRow(
                        'Document Type',
                        (latestKyc?['document_type']?.toString() ?? 'PASSPORT')
                            .replaceAll('_', ' '),
                      ),
                      const Divider(height: 20),
                      _StatusDetailRow(
                        'Vault Storage',
                        'Cloudflare R2 Private Vault (AES-256)',
                      ),
                      const Divider(height: 20),
                      _StatusDetailRow(
                        'Submitted At',
                        AppFormatters.shortDate(
                          latestKyc?['submitted_at']?.toString(),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 26),

                SafiClayButton(
                  label: 'Refresh Status & Return Home',
                  icon: Icons.home_rounded,
                  onPressed: () {
                    refreshAllFinancialData(ref);
                    context.go('/home');
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Screen 25: Verification Approved (World-Class Verified Identity Certificate)
class KycApprovedScreen extends ConsumerWidget {
  const KycApprovedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider).valueOrNull;
    final latestKyc = ref.watch(latestKycProvider).valueOrNull;

    final fullName = profile?.fullName ?? 'Verified Member';
    final tag = profile?.safipayTag.isNotEmpty == true
        ? '@${profile!.safipayTag}'
        : '@safipay_member';
    final docType = (latestKyc?['document_type']?.toString() ??
            profile?.idType ??
            'INTERNATIONAL PASSPORT')
        .replaceAll('_', ' ');
    final verifiedAt = latestKyc?['verified_at']?.toString() ??
        latestKyc?['updated_at']?.toString();
    final countryIso = profile?.countryCode ?? 'AF';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Verified Identity')),
      body: DedicatedLightSceneBackground(
        tintColor: AppColors.successSoft,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Hero Claymorphic Emerald Verification Certificate
                SafiClayContainer(
                  radius: 30,
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      SafiFloatingMotion(
                        distance: 5,
                        child: Container(
                          width: 92,
                          height: 92,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF2EA08A), Color(0xFF173C37)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            shape: BoxShape.circle,
                            boxShadow: AppShadows.clayPrimaryButton,
                          ),
                          child: const Icon(
                            Icons.verified_user_rounded,
                            color: Colors.white,
                            size: 46,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      const SafiStatusBadge(
                        label: 'TIER 1 IDENTITY VERIFIED',
                        textColor: AppColors.success,
                        bgColor: AppColors.successSoft,
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'You Are Fully Verified',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Your legal identity and residency profile have passed global banking compliance checks.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.secondarySurface,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Row(
                          children: [
                            CircularCountryFlag(isoCode: countryIso, size: 32),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    fullName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15,
                                    ),
                                  ),
                                  Text(
                                    tag,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.check_circle_rounded,
                              color: AppColors.success,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Verified Document & Archive Summary
                SafiClayContainer(
                  radius: 24,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Verification Certificate',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _StatusDetailRow('Verified Document', docType),
                      const Divider(height: 18),
                      _StatusDetailRow(
                        'Approved On',
                        verifiedAt != null
                            ? AppFormatters.dateOnly(verifiedAt)
                            : 'Active Account',
                      ),
                      const Divider(height: 18),
                      const _StatusDetailRow(
                        'Archive Vault',
                        'Cloudflare R2 Private Vault',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Unlocked Banking Capabilities
                SafiClayContainer(
                  radius: 24,
                  padding: const EdgeInsets.all(18),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Unlocked Privileges',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      SizedBox(height: 12),
                      _UnlockedRow(
                        icon: Icons.credit_card_rounded,
                        title: 'Virtual Visa Card Issuance',
                        subtitle: 'Global online & recurring USD payments',
                      ),
                      SizedBox(height: 10),
                      _UnlockedRow(
                        icon: Icons.bolt_rounded,
                        title: 'Visa Direct & Instant P2P',
                        subtitle: 'Send & receive USD across verified accounts',
                      ),
                      SizedBox(height: 10),
                      _UnlockedRow(
                        icon: Icons.account_balance_wallet_outlined,
                        title: 'USDT / USDC On-Chain Top-Ups',
                        subtitle: 'TRC20, BEP20 & ERC20 automated funding',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                SafiClayButton(
                  label: 'Continue to SafiPay',
                  icon: Icons.arrow_forward_rounded,
                  onPressed: () => context.go('/home'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Screens 26 & 27: Verification Rejected / Resubmission
class KycRejectedScreen extends ConsumerWidget {
  const KycRejectedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider).valueOrNull;
    final latestKyc = ref.watch(latestKycProvider).valueOrNull;
    final reason = latestKyc?['rejection_reason']?.toString() ??
        profile?.kycRejectionReason ??
        'Document photo was unclear or mismatched personal information. Please resubmit clear high-resolution photos.';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Verification Attention')),
      body: DedicatedLightSceneBackground(
        tintColor: AppColors.errorSoft,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(
                  child: SafiIllustration(
                    type: SafiIllustrationType.verificationRejected,
                    size: 156,
                  ),
                ),
                const SizedBox(height: 22),
                const Center(
                  child: SafiStatusBadge(
                    label: 'ACTION REQUIRED',
                    textColor: AppColors.error,
                    bgColor: AppColors.errorSoft,
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Verification Needs Attention',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                SafiClayContainer(
                  color: AppColors.errorSoft,
                  radius: 22,
                  child: Text(
                    reason,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.error,
                      fontWeight: FontWeight.w700,
                      height: 1.5,
                    ),
                  ),
                ),
                const SizedBox(height: 26),
                SafiClayButton(
                  label: 'Resubmit Documents',
                  icon: Icons.refresh_rounded,
                  onPressed: () => context.go('/kyc/personal-information'),
                ),
                const SizedBox(height: 12),
                SafiClayButton(
                  label: 'Contact Compliance Support',
                  icon: Icons.support_agent_rounded,
                  isSecondary: true,
                  onPressed: () => context.go('/support'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusDetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _StatusDetailRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _UnlockedRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _UnlockedRow({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: AppColors.successSoft,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: AppColors.success, size: 19),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                ),
              ),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
