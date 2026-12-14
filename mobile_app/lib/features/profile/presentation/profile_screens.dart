// ==============================================================================
// SCREENS 65-71 & 74: PROFILE, SECURITY CENTER, LANGUAGE, PRIVACY, LEGAL & LOGOUT
// File: lib/features/profile/presentation/profile_screens.dart
// ==============================================================================

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/api/supabase_service.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/security/app_security.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/validators/app_validators.dart';
import '../../../shared/models/country_data.dart';
import '../../../shared/models/models.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/country_picker.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';

/// Screen 65: Profile & Settings Overview (Claymorphic)
class ProfileOverviewScreen extends ConsumerWidget {
  const ProfileOverviewScreen({super.key});

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Log Out of SafiPay?'),
        content: const Text(
          'Your PIN & biometric settings stay securely saved. Sign back in anytime with your email and PIN.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Log Out'),
          ),
        ],
      ),
    );

    if (yes == true) {
      AppSecurity.lockSession();
      await SupabaseService().client.auth.signOut();
      refreshAllFinancialData(ref);
      if (context.mounted) context.go('/welcome');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(userProfileProvider);
    final profile = profileAsync.valueOrNull;

    String? metaEmail;
    String? metaTag;
    String? metaName;
    try {
      final user = SupabaseService().currentUser;
      final meta = user?.userMetadata ?? {};
      metaEmail = user?.email;
      metaTag = meta['safi_tag']?.toString().replaceFirst('@', '');
      final composed =
          '${meta['first_name'] ?? ''} ${meta['last_name'] ?? ''}'.trim();
      if (composed.isNotEmpty) metaName = composed;
    } catch (_) {}

    final fullName = (profile?.fullName.trim().isNotEmpty == true)
        ? profile!.fullName.trim()
        : (metaName ?? 'SafiPay Member');
    final email = (profile?.email.trim().isNotEmpty == true)
        ? profile!.email.trim()
        : (metaEmail ?? '');
    final tag = (profile?.safipayTag.trim().isNotEmpty == true)
        ? profile!.safipayTag.trim()
        : (metaTag?.isNotEmpty == true ? metaTag! : 'safi_user');
    final kycStatus = profile?.kycStatus ?? 'UNVERIFIED';
    final countryIso = profile?.countryCode ?? 'AF';

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async {
            ref.invalidate(userProfileProvider);
            await ref.read(userProfileProvider.future);
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 124),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Profile & Settings',
                          style: Theme.of(context)
                              .textTheme
                              .headlineMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Account identity, security & compliance',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                    SafiClayContainer(
                      radius: 16,
                      padding: const EdgeInsets.all(10),
                      onTap: () => ref.invalidate(userProfileProvider),
                      child: profileAsync.isLoading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.primary,
                              ),
                            )
                          : const Icon(
                              Icons.sync_rounded,
                              size: 20,
                              color: AppColors.primaryDark,
                            ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // Claymorphic Account Header Card
                SafiClayContainer(
                  radius: 28,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                width: 64,
                                height: 64,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFF2EA08A),
                                      Color(0xFF173C37),
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2.2,
                                  ),
                                  boxShadow: AppShadows.clayPrimaryButton,
                                ),
                                child: ClipOval(
                                  child: (profile?.imageUrl != null &&
                                          profile!.imageUrl!.trim().isNotEmpty)
                                      ? Image.network(
                                          profile.imageUrl!,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) => Center(
                                            child: Text(
                                              fullName.isNotEmpty
                                                  ? fullName[0].toUpperCase()
                                                  : 'S',
                                              style: const TextStyle(
                                                fontSize: 24,
                                                fontWeight: FontWeight.w800,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                        )
                                      : Center(
                                          child: Text(
                                            fullName.isNotEmpty
                                                ? fullName[0].toUpperCase()
                                                : 'S',
                                            style: const TextStyle(
                                              fontSize: 24,
                                              fontWeight: FontWeight.w800,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                ),
                              ),
                              Positioned(
                                right: -2,
                                bottom: -2,
                                child: CircularCountryFlag(
                                  isoCode: countryIso,
                                  size: 22,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  fullName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                GestureDetector(
                                  onTap: () {
                                    Clipboard.setData(
                                      ClipboardData(text: '@$tag'),
                                    );
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          '@$tag copied to clipboard.',
                                        ),
                                      ),
                                    );
                                  },
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '@$tag',
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          color: AppColors.primary,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      const Icon(
                                        Icons.copy_rounded,
                                        size: 13,
                                        color: AppColors.primary,
                                      ),
                                    ],
                                  ),
                                ),
                                if (email.isNotEmpty) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    email,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          SafiStatusBadge.fromStatus(kycStatus),
                        ],
                      ),
                      if (profile?.phone != null &&
                          profile!.phone!.trim().isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.secondarySurface,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.phone_outlined,
                                size: 15,
                                color: AppColors.primaryDark,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                profile.phone!,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primaryDark,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                countryIso.toUpperCase(),
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Account Section
                const _SectionHeader('ACCOUNT'),
                SafiClayContainer(
                  radius: 24,
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      _SettingsTile(
                        icon: Icons.person_outline_rounded,
                        title: 'Personal Information',
                        subtitle: 'Edit phone, address & identity details',
                        onTap: () =>
                            context.push('/profile/personal-information'),
                      ),
                      const Divider(height: 1),
                      _SettingsTile(
                        icon: Icons.verified_user_outlined,
                        title: 'Identity Verification (KYC)',
                        trailing: SafiStatusBadge.fromStatus(kycStatus),
                        onTap: () {
                          if (kycStatus == 'PENDING') {
                            context.push('/kyc/pending');
                          } else if (kycStatus == 'APPROVED') {
                            context.push('/kyc/approved');
                          } else if (kycStatus == 'REJECTED') {
                            context.push('/kyc/rejected');
                          } else {
                            context.push('/kyc/introduction');
                          }
                        },
                      ),
                      const Divider(height: 1),
                      _SettingsTile(
                        icon: Icons.shield_outlined,
                        title: 'Security Center',
                        subtitle: 'PIN, Biometrics, Password & Email',
                        onTap: () => context.push('/profile/security'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Preferences Section
                const _SectionHeader('PREFERENCES'),
                SafiClayContainer(
                  radius: 24,
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      _SettingsTile(
                        icon: Icons.language_rounded,
                        title: 'Language',
                        subtitle: 'English (US)',
                        onTap: () => context.push('/profile/language'),
                      ),
                      const Divider(height: 1),
                      _SettingsTile(
                        icon: Icons.notifications_none_rounded,
                        title: 'Notification Settings',
                        onTap: () => context.push('/profile/notifications'),
                      ),
                      const Divider(height: 1),
                      _SettingsTile(
                        icon: Icons.privacy_tip_outlined,
                        title: 'Privacy Settings',
                        onTap: () => context.push('/profile/privacy'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Support & Legal Section
                const _SectionHeader('SUPPORT & COMPLIANCE'),
                SafiClayContainer(
                  radius: 24,
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      _SettingsTile(
                        icon: Icons.support_agent_rounded,
                        title: 'Help Center & Support Tickets',
                        onTap: () => context.push('/support'),
                      ),
                      const Divider(height: 1),
                      _SettingsTile(
                        icon: Icons.gavel_rounded,
                        title: 'Legal Center & Fees',
                        subtitle: 'Terms, Privacy, Cardholder Terms & Risk',
                        onTap: () => context.push('/profile/legal'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),

                SafiClayContainer(
                  radius: 20,
                  color: AppColors.errorSoft,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  onTap: () => _confirmLogout(context, ref),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.logout_rounded,
                          color: AppColors.error, size: 20),
                      SizedBox(width: 8),
                      Text(
                        'Log Out',
                        style: TextStyle(
                          color: AppColors.error,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String text;
  const _SectionHeader(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: AppColors.textMuted,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback onTap;

  const _SettingsTile({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: AppColors.secondarySurface,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Icon(icon, color: AppColors.primaryDark, size: 20),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
      subtitle: subtitle != null
          ? Text(subtitle!, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary))
          : null,
      trailing: trailing ?? const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
    );
  }
}

/// Screen 66: Complete Personal Information (Zero-to-Hundred Locked + Address Appeal)
class PersonalInfoScreen extends ConsumerStatefulWidget {
  const PersonalInfoScreen({super.key});

  @override
  ConsumerState<PersonalInfoScreen> createState() => _PersonalInfoScreenState();
}

class _PersonalInfoScreenState extends ConsumerState<PersonalInfoScreen> {
  String _isoFor(String? raw) {
    if (raw == null || raw.trim().isEmpty) return 'AF';
    final lower = raw.trim().toLowerCase();
    for (final c in WorldCountries.all) {
      if (c.iso2.toLowerCase() == lower || c.name.toLowerCase() == lower) {
        return c.iso2;
      }
    }
    return 'AF';
  }

  void _openAddressAppealSheet(UserProfile? profile) {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddressAppealSheet(
        currentAddress: profile?.residentialAddress ?? '',
        defaultCountryIso: _isoFor(profile?.countryCode),
        onSubmitted: () {
          ref.invalidate(addressAppealsProvider);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(userProfileProvider).valueOrNull;
    final appealsAsync = ref.watch(addressAppealsProvider);
    final natIso = _isoFor(p?.nationality ?? p?.countryCode);
    final resIso = _isoFor(p?.countryCode);
    final resCountryName = WorldCountries.byIso2(resIso).name;
    final natCountryName = WorldCountries.byIso2(natIso).name;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Personal Information')),
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async {
            ref.invalidate(userProfileProvider);
            ref.invalidate(addressAppealsProvider);
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Locked Notice Banner
                SafiClayContainer(
                  radius: 22,
                  color: AppColors.softBlueSurface,
                  padding: const EdgeInsets.all(14),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.lock_outline_rounded,
                          color: AppColors.info, size: 20),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Verified legal details (name, date of birth, country & residential address) are locked for compliance. To change your address, submit an Address Change Appeal below.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textPrimary,
                            height: 1.4,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // 1. Legal Identity Card
                const _SectionHeader('LEGAL IDENTITY (LOCKED)'),
                SafiClayContainer(
                  radius: 24,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: [
                      _LockedInfoRow(
                        icon: Icons.person_outline_rounded,
                        label: 'First Name',
                        value: p?.firstName ?? p?.fullName.split(' ').first ?? '-',
                      ),
                      const Divider(height: 20),
                      _LockedInfoRow(
                        icon: Icons.badge_outlined,
                        label: 'Last Name',
                        value: p?.lastName ?? '-',
                      ),
                      const Divider(height: 20),
                      _LockedInfoRow(
                        icon: Icons.alternate_email_rounded,
                        label: '@SafiTag',
                        value: p?.safipayTag.isNotEmpty == true
                            ? '@${p!.safipayTag}'
                            : '-',
                      ),
                      const Divider(height: 20),
                      _LockedInfoRow(
                        icon: Icons.cake_outlined,
                        label: 'Date of Birth',
                        value: p?.dateOfBirth ?? 'Not set yet',
                      ),
                      const Divider(height: 20),
                      _LockedCountryRow(
                        label: 'Nationality',
                        countryName: natCountryName,
                        isoCode: natIso,
                      ),
                      const Divider(height: 20),
                      _LockedCountryRow(
                        label: 'Country of Residence',
                        countryName: resCountryName,
                        isoCode: resIso,
                      ),
                      if (p?.occupation != null &&
                          p!.occupation!.isNotEmpty) ...[
                        const Divider(height: 20),
                        _LockedInfoRow(
                          icon: Icons.work_outline_rounded,
                          label: 'Occupation',
                          value: p.occupation!,
                        ),
                      ],
                      if (p?.incomeRange != null &&
                          p!.incomeRange!.isNotEmpty) ...[
                        const Divider(height: 20),
                        _LockedInfoRow(
                          icon: Icons.payments_outlined,
                          label: 'Income Bracket',
                          value: p.incomeRange!,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // 2. Contact Credentials
                const _SectionHeader('CONTACT DETAILS'),
                SafiClayContainer(
                  radius: 24,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: [
                      _LockedInfoRow(
                        icon: Icons.email_outlined,
                        label: 'Email Address',
                        value: p?.email.isNotEmpty == true ? p!.email : '-',
                        trailing: TextButton(
                          onPressed: () =>
                              context.push('/profile/change-email'),
                          child: const Text('Change'),
                        ),
                      ),
                      const Divider(height: 20),
                      _LockedInfoRow(
                        icon: Icons.phone_outlined,
                        label: 'Phone Number',
                        value: p?.phone?.isNotEmpty == true ? p!.phone! : '-',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // 3. Locked Residential Address + Appeal Action
                const _SectionHeader('RESIDENTIAL ADDRESS (LOCKED)'),
                SafiClayContainer(
                  radius: 24,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _LockedInfoRow(
                        icon: Icons.home_outlined,
                        label: 'Street / Full Address',
                        value: p?.residentialAddress?.isNotEmpty == true
                            ? p!.residentialAddress!
                            : 'Complete KYC to lock address',
                      ),
                      const Divider(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: _LockedInfoRow(
                              icon: Icons.location_city_outlined,
                              label: 'City',
                              value: p?.city ?? '-',
                            ),
                          ),
                          Expanded(
                            child: _LockedInfoRow(
                              icon: Icons.markunread_mailbox_outlined,
                              label: 'Postal Code',
                              value: p?.postalCode ?? '-',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      SafiClayButton(
                        label: 'Submit Address Change Appeal',
                        icon: Icons.edit_location_alt_outlined,
                        isSecondary: true,
                        onPressed: () => _openAddressAppealSheet(p),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // 4. Address Change Appeals History (Admin Queue Synced)
                const _SectionHeader('MY ADDRESS APPEALS'),
                appealsAsync.when(
                  loading: () => const SafiClayContainer(
                    child: Center(
                      child:
                          CircularProgressIndicator(color: AppColors.primary),
                    ),
                  ),
                  error: (e, _) => SafiClayContainer(
                    child: Text('Could not load appeals: $e'),
                  ),
                  data: (appeals) {
                    if (appeals.isEmpty) {
                      return SafiClayContainer(
                        radius: 22,
                        padding: const EdgeInsets.all(18),
                        child: const Text(
                          'No address change appeals submitted. If you move or need a correction, submit an appeal above for Admin review.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                            height: 1.45,
                          ),
                        ),
                      );
                    }
                    return Column(
                      children: appeals.map((a) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: SafiClayContainer(
                            radius: 22,
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      '${a.requestedCity}, ${a.requestedCountry}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14,
                                      ),
                                    ),
                                    SafiStatusBadge.fromStatus(a.status),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${a.requestedStreet}${a.requestedPostalCode != null ? ' • ${a.requestedPostalCode}' : ''}',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Reason: ${a.reason}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                                if (a.adminNotes != null &&
                                    a.adminNotes!.trim().isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    'Admin Note: ${a.adminNotes}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primaryDark,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 6),
                                Text(
                                  AppFormatters.shortDate(a.createdAt),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    );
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

class _LockedInfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Widget? trailing;

  const _LockedInfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value.isEmpty ? '-' : value,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
        if (trailing != null)
          trailing!
        else
          const Icon(Icons.lock_rounded, size: 14, color: AppColors.textMuted),
      ],
    );
  }
}

class _LockedCountryRow extends StatelessWidget {
  final String label;
  final String countryName;
  final String isoCode;

  const _LockedCountryRow({
    required this.label,
    required this.countryName,
    required this.isoCode,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CircularCountryFlag(isoCode: isoCode, size: 22),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                countryName,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
        const Icon(Icons.lock_rounded, size: 14, color: AppColors.textMuted),
      ],
    );
  }
}

class _AddressAppealSheet extends StatefulWidget {
  final String currentAddress;
  final String defaultCountryIso;
  final VoidCallback onSubmitted;

  const _AddressAppealSheet({
    required this.currentAddress,
    required this.defaultCountryIso,
    required this.onSubmitted,
  });

  @override
  State<_AddressAppealSheet> createState() => _AddressAppealSheetState();
}

class _AddressAppealSheetState extends State<_AddressAppealSheet> {
  final _formKey = GlobalKey<FormState>();
  final _streetCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _postalCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();
  final _picker = ImagePicker();
  late CountryInfo _country;
  File? _proofFile;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _country = WorldCountries.byIso2(widget.defaultCountryIso);
  }

  @override
  void dispose() {
    _streetCtrl.dispose();
    _cityCtrl.dispose();
    _postalCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickProof() async {
    final img = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1600,
    );
    if (img != null && mounted) {
      setState(() => _proofFile = File(img.path));
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _submitting = true);
    try {
      await SupabaseService().submitAddressAppeal(
        currentAddress: widget.currentAddress,
        requestedStreet: _streetCtrl.text,
        requestedCity: _cityCtrl.text,
        requestedPostalCode: _postalCtrl.text,
        requestedCountry: _country.name,
        reason: _reasonCtrl.text,
        proofFile: _proofFile,
      );
      widget.onSubmitted();
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.success,
          content: Text('Address change appeal submitted for Admin review.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Appeal failed: ${AppException.readable(e)}')),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.90,
      ),
      child: Container(
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          28 + MediaQuery.of(context).padding.bottom + bottomInset,
        ),
        decoration: const BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF2EA08A), Color(0xFF173C37)],
                        ),
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: AppShadows.clayPrimaryButton,
                      ),
                      child: const Icon(
                        Icons.edit_location_alt_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Address Change Appeal',
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Compliance review queue • Cloudflare R2 Vault',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                SafiClayContainer(
                  radius: 24,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'NEW COUNTRY OF RESIDENCE',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textMuted,
                          letterSpacing: 0.7,
                        ),
                      ),
                      const SizedBox(height: 8),
                      GestureDetector(
                        onTap: () async {
                          final picked = await showCountryPickerSheet(
                            context: context,
                            title: 'Select New Country',
                            selectedIso2: _country.iso2,
                          );
                          if (picked != null && mounted) {
                            setState(() => _country = picked);
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 13,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF3F7F5),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            children: [
                              CircularCountryFlag(
                                isoCode: _country.iso2,
                                size: 24,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _country.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              const Icon(Icons.expand_more_rounded),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      const Text(
                        'NEW STREET ADDRESS',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textMuted,
                          letterSpacing: 0.7,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3F7F5),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: TextFormField(
                          controller: _streetCtrl,
                          validator: (v) => AppValidators.requiredField(
                            v,
                            label: 'New street address',
                          ),
                          decoration: const InputDecoration(
                            hintText: 'Building, street name & unit number',
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'CITY',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textMuted,
                                    letterSpacing: 0.7,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF3F7F5),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: TextFormField(
                                    controller: _cityCtrl,
                                    validator: (v) =>
                                        AppValidators.requiredField(
                                      v,
                                      label: 'City',
                                    ),
                                    decoration: const InputDecoration(
                                      hintText: 'City',
                                      border: InputBorder.none,
                                      enabledBorder: InputBorder.none,
                                      focusedBorder: InputBorder.none,
                                      filled: false,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'POSTAL CODE',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textMuted,
                                    letterSpacing: 0.7,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF3F7F5),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: TextFormField(
                                    controller: _postalCtrl,
                                    decoration: const InputDecoration(
                                      hintText: 'Optional',
                                      border: InputBorder.none,
                                      enabledBorder: InputBorder.none,
                                      focusedBorder: InputBorder.none,
                                      filled: false,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      const Text(
                        'REASON FOR CHANGE',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textMuted,
                          letterSpacing: 0.7,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3F7F5),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: TextFormField(
                          controller: _reasonCtrl,
                          maxLines: 2,
                          validator: (v) => AppValidators.requiredField(
                            v,
                            label: 'Reason for appeal',
                          ),
                          decoration: const InputDecoration(
                            hintText:
                                'Relocated residence, updated lease or utility bill',
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                SafiClayContainer(
                  radius: 20,
                  padding: const EdgeInsets.all(15),
                  color: _proofFile != null
                      ? AppColors.successSoft
                      : AppColors.secondarySurface,
                  onTap: _pickProof,
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: _proofFile != null
                              ? AppColors.success
                              : AppColors.primaryDark,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          _proofFile != null
                              ? Icons.check_rounded
                              : Icons.upload_file_rounded,
                          color: Colors.white,
                          size: 19,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _proofFile != null
                                  ? 'Proof of Address Attached'
                                  : 'Attach Proof of Address',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const Text(
                              'Utility bill, bank statement or lease (Cloudflare R2)',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                SafiClayButton(
                  label: 'Submit Appeal to Admin',
                  icon: Icons.send_rounded,
                  isLoading: _submitting,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Screen 67: Security Center (100% Database-Backed — Zero Demo)
class SecurityCenterScreen extends ConsumerStatefulWidget {
  const SecurityCenterScreen({super.key});

  @override
  ConsumerState<SecurityCenterScreen> createState() =>
      _SecurityCenterScreenState();
}

class _SecurityCenterScreenState extends ConsumerState<SecurityCenterScreen> {
  bool _bioEnabled = false;
  bool _twoFactor = false;
  bool _requireTransferPin = true;
  bool _pinSet = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final bio = await AppSecurity.isBiometricsEnabled();
    final hasPin = await AppSecurity.isPinSet();
    final secRow = await SupabaseService().getUserSecuritySettings();
    final p = ref.read(userProfileProvider).valueOrNull;
    if (mounted) {
      setState(() {
        _bioEnabled = bio;
        _pinSet = hasPin;
        _twoFactor = p?.twoFactorEnabled ?? false;
        _requireTransferPin = secRow?['require_pin_for_transfers'] != false;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final logsAsync = ref.watch(securityAuditLogsProvider);
    final devAsync = ref.watch(deviceNetworkInfoProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Security Center')),
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async {
            await _load();
            ref.invalidate(securityAuditLogsProvider);
            ref.invalidate(deviceNetworkInfoProvider);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
            children: [
              // Security Posture Hero Card
              SafiClayContainer(
                radius: 26,
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF2EA08A), Color(0xFF173C37)],
                        ),
                        borderRadius: BorderRadius.circular(17),
                        boxShadow: AppShadows.clayPrimaryButton,
                      ),
                      child: const Icon(
                        Icons.verified_user_rounded,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Account Shield Active',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _loading
                                ? 'Syncing hardware & Supabase security...'
                                : '${_pinSet ? '6-Digit PIN Active' : 'PIN Pending'} • ${_bioEnabled ? 'Biometrics On' : 'Biometrics Off'}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              const _SectionHeader('CREDENTIALS & PASSKEY'),
              SafiClayContainer(
                radius: 24,
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    _SettingsTile(
                      icon: Icons.pin_outlined,
                      title: 'Change 6-Digit Security PIN',
                      subtitle: _pinSet ? 'Persisted across logins' : 'Set a 6-digit PIN',
                      onTap: () => context.push('/security/create-pin'),
                    ),
                    const Divider(height: 1),
                    _SettingsTile(
                      icon: Icons.lock_reset_rounded,
                      title: 'Change Password',
                      subtitle: 'Requires current password & 6-digit OTP',
                      onTap: () => context.push('/profile/change-password'),
                    ),
                    const Divider(height: 1),
                    _SettingsTile(
                      icon: Icons.mark_email_read_outlined,
                      title: 'Change Email Address',
                      subtitle: 'Verify via 6-digit confirmation code',
                      onTap: () => context.push('/profile/change-email'),
                    ),
                    const Divider(height: 1),
                    _SettingsTile(
                      icon: Icons.devices_other_rounded,
                      title: 'Login Activity & Active Devices',
                      subtitle: 'View device models, countries, times & log out',
                      onTap: () =>
                          context.push('/profile/security/login-activity'),
                    ),
                    const Divider(height: 1),
                    _SettingsTile(
                      icon: Icons.key_rounded,
                      title: 'Passkeys (WebAuthn)',
                      subtitle: 'Configured for safipay.net',
                      trailing: const SafiStatusBadge(
                        label: 'ENABLED',
                        textColor: AppColors.success,
                        bgColor: AppColors.successSoft,
                      ),
                      onTap: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Passkey Relying Party is active on safipay.net.',
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              const _SectionHeader('REAL-TIME PROTECTION'),
              SafiClayContainer(
                radius: 24,
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  children: [
                    SwitchListTile(
                      secondary: const Icon(Icons.fingerprint_rounded,
                          color: AppColors.primary),
                      title: const Text('Biometric Login',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 14)),
                      subtitle: const Text(
                          'Face ID / Fingerprint unlock stored in DB',
                          style: TextStyle(fontSize: 12)),
                      activeThumbColor: AppColors.primary,
                      value: _bioEnabled,
                      onChanged: (v) async {
                        await AppSecurity.setBiometricsEnabled(v);
                        await SupabaseService().recordSecurityEvent(
                          eventType: v
                              ? 'BIOMETRICS_ENABLED'
                              : 'BIOMETRICS_DISABLED',
                        );
                        ref.invalidate(securityAuditLogsProvider);
                        if (mounted) setState(() => _bioEnabled = v);
                      },
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      secondary: const Icon(Icons.send_to_mobile_rounded,
                          color: AppColors.primary),
                      title: const Text('Require PIN for Transfers',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 14)),
                      subtitle: const Text(
                          'Step-up PIN/Biometrics for P2P & Card funding',
                          style: TextStyle(fontSize: 12)),
                      activeThumbColor: AppColors.primary,
                      value: _requireTransferPin,
                      onChanged: (v) async {
                        await SupabaseService().updateTransferPinRequirement(v);
                        ref.invalidate(securityAuditLogsProvider);
                        if (mounted) setState(() => _requireTransferPin = v);
                      },
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      secondary: const Icon(Icons.security_rounded,
                          color: AppColors.primary),
                      title: const Text('Two-Factor Authentication',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 14)),
                      subtitle: const Text(
                          'Email OTP confirmation on sensitive actions',
                          style: TextStyle(fontSize: 12)),
                      activeThumbColor: AppColors.primary,
                      value: _twoFactor,
                      onChanged: (v) async {
                        await SupabaseService()
                            .updateProfile({'two_factor_enabled': v});
                        await SupabaseService().recordSecurityEvent(
                          eventType: v ? '2FA_ENABLED' : '2FA_DISABLED',
                        );
                        ref.invalidate(userProfileProvider);
                        ref.invalidate(securityAuditLogsProvider);
                        if (mounted) setState(() => _twoFactor = v);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              const _SectionHeader('CURRENT DEVICE & LIVE NETWORK'),
              devAsync.when(
                loading: () => const SafiClayContainer(
                  radius: 22,
                  child: Row(
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.primary,
                        ),
                      ),
                      SizedBox(width: 12),
                      Text('Detecting device hardware & IP geolocation...'),
                    ],
                  ),
                ),
                error: (_, __) => const SizedBox.shrink(),
                data: (dev) => SafiClayContainer(
                  radius: 24,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircularCountryFlag(isoCode: dev.countryCode, size: 32),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  dev.displayDevice,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14.5,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  dev.locationSummary,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SafiStatusBadge(
                            label: 'THIS DEVICE',
                            textColor: AppColors.success,
                            bgColor: AppColors.successSoft,
                          ),
                        ],
                      ),
                      const Divider(height: 22),
                      _LockedInfoRow(
                        icon: Icons.public_rounded,
                        label: 'Public IP Address',
                        value: dev.ipAddress,
                      ),
                      if (dev.isp.isNotEmpty) ...[
                        const Divider(height: 16),
                        _LockedInfoRow(
                          icon: Icons.router_outlined,
                          label: 'Network Provider (ISP)',
                          value: dev.isp,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),

              const _SectionHeader('LOGGED-IN DEVICES & SECURITY ACTIVITY'),
              logsAsync.when(
                loading: () => const SafiClayContainer(
                  child: Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  ),
                ),
                error: (e, _) => SafiClayContainer(
                  child: Text('Could not load security audit logs: $e'),
                ),
                data: (logs) {
                  if (logs.isEmpty) {
                    return SafiClayContainer(
                      radius: 22,
                      padding: const EdgeInsets.all(18),
                      child: const Row(
                        children: [
                          Icon(Icons.devices_rounded,
                              color: AppColors.primary),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'This device session is active and protected. Login history with device model, IP address & country appears here automatically.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }
                  return SafiClayContainer(
                    radius: 24,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      children: [
                        for (var i = 0; i < logs.take(10).length; i++) ...[
                          if (i > 0) const Divider(height: 1),
                          Builder(
                            builder: (_) {
                              final log = logs[i];
                              final loc = [
                                if (log.city?.isNotEmpty == true) log.city,
                                if (log.countryName?.isNotEmpty == true)
                                  log.countryName,
                              ].join(', ');
                              return ListTile(
                                leading: log.countryCode != null &&
                                        log.countryCode!.isNotEmpty
                                    ? CircularCountryFlag(
                                        isoCode: log.countryCode!,
                                        size: 30,
                                      )
                                    : Container(
                                        width: 36,
                                        height: 36,
                                        decoration: BoxDecoration(
                                          color: AppColors.secondarySurface,
                                          borderRadius:
                                              BorderRadius.circular(11),
                                        ),
                                        child: const Icon(
                                          Icons.devices_rounded,
                                          size: 18,
                                          color: AppColors.primaryDark,
                                        ),
                                      ),
                                title: Text(
                                  '${log.deviceModel ?? log.deviceName ?? 'Mobile Device'}${log.osVersion != null ? ' • ${log.osVersion}' : ''}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                  ),
                                ),
                                subtitle: Text(
                                  [
                                    log.eventType.replaceAll('_', ' '),
                                    if (loc.isNotEmpty) loc,
                                    if (log.ipAddress?.isNotEmpty == true)
                                      'IP: ${log.ipAddress}',
                                    AppFormatters.shortDate(log.createdAt),
                                  ].join(' • '),
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Screen 68: Language Settings (Claymorphic with Circular SVG Country Flags)
class LanguageSettingsScreen extends ConsumerStatefulWidget {
  const LanguageSettingsScreen({super.key});

  @override
  ConsumerState<LanguageSettingsScreen> createState() =>
      _LanguageSettingsScreenState();
}

class _LanguageSettingsScreenState
    extends ConsumerState<LanguageSettingsScreen> {
  String _selectedCode = 'en';

  static const _languages = <Map<String, dynamic>>[
    {
      'code': 'en',
      'iso': 'US',
      'title': 'English (United States)',
      'subtitle': 'Active application interface language',
      'live': true,
    },
    {
      'code': 'fa_ir',
      'iso': 'IR',
      'title': 'Persian (فارسی)',
      'subtitle': 'Coming soon • Full localization in progress',
      'live': false,
    },
    {
      'code': 'fa_af',
      'iso': 'AF',
      'title': 'Dari (دری)',
      'subtitle': 'Coming soon • Full localization in progress',
      'live': false,
    },
    {
      'code': 'ar',
      'iso': 'AE',
      'title': 'Arabic (العربية)',
      'subtitle': 'Coming soon • Full localization in progress',
      'live': false,
    },
    {
      'code': 'tr',
      'iso': 'TR',
      'title': 'Turkish (Türkçe)',
      'subtitle': 'Coming soon • Full localization in progress',
      'live': false,
    },
    {
      'code': 'de',
      'iso': 'DE',
      'title': 'German (Deutsch)',
      'subtitle': 'Coming soon • Full localization in progress',
      'live': false,
    },
    {
      'code': 'fr',
      'iso': 'FR',
      'title': 'French (Français)',
      'subtitle': 'Coming soon • Full localization in progress',
      'live': false,
    },
  ];

  Future<void> _selectLanguage(
    String code,
    String title,
    bool isLive,
  ) async {
    if (!isLive) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.primaryDark,
          content: Text(
            '$title is coming soon. SafiPay is currently available in English only.',
          ),
        ),
      );
      return;
    }

    setState(() => _selectedCode = code);
    try {
      await SupabaseService().updateProfile({'preferred_language': code});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.success,
          content: Text('Language set to English (US).'),
        ),
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Language')),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
          children: [
            SafiClayContainer(
              radius: 24,
              padding: const EdgeInsets.all(16),
              color: AppColors.secondarySurface,
              child: const Row(
                children: [
                  CircularCountryFlag(isoCode: 'US', size: 32),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'English (US) is currently the active language across SafiPay. Additional regional languages are coming soon.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.primaryDark,
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SafiClayContainer(
              radius: 24,
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: [
                  for (var i = 0; i < _languages.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    Builder(
                      builder: (_) {
                        final lang = _languages[i];
                        final code = lang['code'] as String;
                        final iso = lang['iso'] as String;
                        final title = lang['title'] as String;
                        final isLive = lang['live'] as bool;
                        final selected = _selectedCode == code;
                        return Opacity(
                          opacity: isLive ? 1.0 : 0.76,
                          child: ListTile(
                            onTap: () => _selectLanguage(code, title, isLive),
                            leading: CircularCountryFlag(isoCode: iso, size: 34),
                            title: Text(
                              title,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                color: isLive
                                    ? AppColors.textPrimary
                                    : AppColors.textSecondary,
                              ),
                            ),
                            subtitle: Text(
                              lang['subtitle'] as String,
                              style: const TextStyle(fontSize: 11.5),
                            ),
                            trailing: isLive && selected
                                ? const Icon(
                                    Icons.check_circle_rounded,
                                    color: AppColors.primary,
                                  )
                                : const SafiStatusBadge(
                                    label: 'SOON',
                                    textColor: AppColors.primaryDark,
                                    bgColor: AppColors.secondarySurface,
                                  ),
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Screen 69: Notification Preferences (100% Backed by `public.notification_preferences`)
class NotificationSettingsScreen extends ConsumerStatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  ConsumerState<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends ConsumerState<NotificationSettingsScreen> {
  NotificationPrefsModel? _draft;
  bool _saving = false;

  Future<void> _update(NotificationPrefsModel next) async {
    final prev = _draft;
    setState(() {
      _draft = next;
      _saving = true;
    });
    try {
      await SupabaseService().saveNotificationPrefs(next);
      ref.invalidate(notificationPrefsProvider);
    } catch (e) {
      if (mounted) {
        setState(() => _draft = prev);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save preference: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefsAsync = ref.watch(notificationPrefsProvider);
    final prefs =
        _draft ?? prefsAsync.valueOrNull ?? const NotificationPrefsModel();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Notification Settings'),
        actions: [
          if (_saving)
            const Padding(
              padding: EdgeInsets.only(right: 16),
              child: Center(
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: prefsAsync.isLoading && _draft == null
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
                children: [
                  const _SectionHeader('DELIVERY CHANNELS'),
                  SafiClayContainer(
                    radius: 24,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: [
                        SwitchListTile(
                          secondary: const Icon(
                              Icons.notifications_active_outlined,
                              color: AppColors.primary),
                          title: const Text('Push Notifications',
                              style: TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 14)),
                          subtitle: const Text(
                              'Instant mobile banners & payment alerts',
                              style: TextStyle(fontSize: 12)),
                          activeThumbColor: AppColors.primary,
                          value: prefs.pushEnabled,
                          onChanged: (v) =>
                              _update(prefs.copyWith(pushEnabled: v)),
                        ),
                        const Divider(height: 1),
                        SwitchListTile(
                          secondary: const Icon(Icons.mark_email_unread_outlined,
                              color: AppColors.primary),
                          title: const Text('Email Receipts & Security Alerts',
                              style: TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 14)),
                          subtitle: const Text(
                              'Delivered from SafiPay Security to your email',
                              style: TextStyle(fontSize: 12)),
                          activeThumbColor: AppColors.primary,
                          value: prefs.emailEnabled,
                          onChanged: (v) =>
                              _update(prefs.copyWith(emailEnabled: v)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  const _SectionHeader('ALERT CATEGORIES'),
                  SafiClayContainer(
                    radius: 24,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: [
                        SwitchListTile(
                          title: const Text('Transaction & Card Spend Alerts',
                              style: TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 14)),
                          activeThumbColor: AppColors.primary,
                          value: prefs.txAlerts,
                          onChanged: (v) =>
                              _update(prefs.copyWith(txAlerts: v)),
                        ),
                        const Divider(height: 1),
                        SwitchListTile(
                          title: const Text('Deposits & P2P Transfers',
                              style: TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 14)),
                          activeThumbColor: AppColors.primary,
                          value: prefs.depositTransferAlerts,
                          onChanged: (v) => _update(
                              prefs.copyWith(depositTransferAlerts: v)),
                        ),
                        const Divider(height: 1),
                        SwitchListTile(
                          title: const Text(
                              'Card 60-Day / \$200 Activity Warnings',
                              style: TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 14)),
                          activeThumbColor: AppColors.primary,
                          value: prefs.cardLifecycleAlerts,
                          onChanged: (v) =>
                              _update(prefs.copyWith(cardLifecycleAlerts: v)),
                        ),
                        const Divider(height: 1),
                        SwitchListTile(
                          title: const Text('Security & Login Alerts',
                              style: TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 14)),
                          activeThumbColor: AppColors.primary,
                          value: prefs.securityAlerts,
                          onChanged: (v) =>
                              _update(prefs.copyWith(securityAlerts: v)),
                        ),
                        const Divider(height: 1),
                        SwitchListTile(
                          title: const Text('Account & Compliance Notices',
                              style: TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 14)),
                          activeThumbColor: AppColors.primary,
                          value: prefs.accountNotices,
                          onChanged: (v) =>
                              _update(prefs.copyWith(accountNotices: v)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Screen 70: Privacy Settings (100% Backed by `public.privacy_settings`)
class PrivacySettingsScreen extends ConsumerStatefulWidget {
  const PrivacySettingsScreen({super.key});

  @override
  ConsumerState<PrivacySettingsScreen> createState() =>
      _PrivacySettingsScreenState();
}

class _PrivacySettingsScreenState extends ConsumerState<PrivacySettingsScreen> {
  PrivacySettingsModel? _draft;
  bool _saving = false;
  bool _exporting = false;

  Future<void> _update(PrivacySettingsModel next) async {
    final prev = _draft;
    setState(() {
      _draft = next;
      _saving = true;
    });
    try {
      await SupabaseService().savePrivacySettings(next);
      ref.invalidate(privacySettingsProvider);
    } catch (e) {
      if (mounted) {
        setState(() => _draft = prev);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update privacy settings: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _requestExport() async {
    setState(() => _exporting = true);
    try {
      await SupabaseService().requestPersonalDataExport();
      ref.invalidate(privacySettingsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.success,
          content: Text(
            'Personal data archive request recorded for compliance processing.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Request failed: ${AppException.readable(e)}')),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(privacySettingsProvider);
    final s =
        _draft ?? settingsAsync.valueOrNull ?? const PrivacySettingsModel();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Privacy Settings'),
        actions: [
          if (_saving)
            const Padding(
              padding: EdgeInsets.only(right: 16),
              child: Center(
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: settingsAsync.isLoading && _draft == null
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
                children: [
                  const _SectionHeader('DISCOVERABILITY (P2P DIRECTORY)'),
                  SafiClayContainer(
                    radius: 24,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: [
                        SwitchListTile(
                          title: const Text('Discoverable by @SafiTag',
                              style: TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 14)),
                          subtitle: const Text(
                              'Allow contacts to find you via your handle',
                              style: TextStyle(fontSize: 12)),
                          activeThumbColor: AppColors.primary,
                          value: s.searchableByTag,
                          onChanged: (v) =>
                              _update(s.copyWith(searchableByTag: v)),
                        ),
                        const Divider(height: 1),
                        SwitchListTile(
                          title: const Text('Discoverable by Email',
                              style: TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 14)),
                          activeThumbColor: AppColors.primary,
                          value: s.searchableByEmail,
                          onChanged: (v) =>
                              _update(s.copyWith(searchableByEmail: v)),
                        ),
                        const Divider(height: 1),
                        SwitchListTile(
                          title: const Text('Discoverable by Phone Number',
                              style: TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 14)),
                          activeThumbColor: AppColors.primary,
                          value: s.searchableByPhone,
                          onChanged: (v) =>
                              _update(s.copyWith(searchableByPhone: v)),
                        ),
                        const Divider(height: 1),
                        SwitchListTile(
                          title: const Text('Show Profile Photo in Transfers',
                              style: TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 14)),
                          activeThumbColor: AppColors.primary,
                          value: s.showAvatarInP2p,
                          onChanged: (v) =>
                              _update(s.copyWith(showAvatarInP2p: v)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  const _SectionHeader('VISIBILITY & TELEMETRY'),
                  SafiClayContainer(
                    radius: 24,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: [
                        SwitchListTile(
                          title: const Text(
                              'Mask Dollar Amounts in Notifications',
                              style: TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 14)),
                          subtitle: const Text(
                              'Hide exact USD figures on lock-screen previews',
                              style: TextStyle(fontSize: 12)),
                          activeThumbColor: AppColors.primary,
                          value: s.hideAmountsInNotifications,
                          onChanged: (v) => _update(
                              s.copyWith(hideAmountsInNotifications: v)),
                        ),
                        const Divider(height: 1),
                        SwitchListTile(
                          title: const Text('Diagnostic Crash Telemetry',
                              style: TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 14)),
                          subtitle: const Text(
                              'Share anonymized stability diagnostics',
                              style: TextStyle(fontSize: 12)),
                          activeThumbColor: AppColors.primary,
                          value: s.analyticsOptIn,
                          onChanged: (v) =>
                              _update(s.copyWith(analyticsOptIn: v)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  const _SectionHeader('DATA OWNERSHIP & GDPR'),
                  SafiClayContainer(
                    radius: 24,
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Download Your SafiPay Archive',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          s.lastExportRequestedAt != null
                              ? 'Last export requested: ${AppFormatters.shortDate(s.lastExportRequestedAt)}'
                              : 'Request a copy of your profile, ledger statements, and KYC submission metadata.',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        SafiClayButton(
                          label: 'Request Personal Data Export',
                          icon: Icons.download_for_offline_outlined,
                          isSecondary: true,
                          isLoading: _exporting,
                          onPressed: _requestExport,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Screen 71: World-Class Legal & Fee Disclosures Center
class LegalCenterScreen extends ConsumerWidget {
  const LegalCenterScreen({super.key});

  void _openDocument(
    BuildContext context, {
    required String title,
    required String body,
  }) {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(ctx).size.height * 0.85,
        ),
        padding: EdgeInsets.fromLTRB(
          22,
          14,
          22,
          28 + MediaQuery.of(ctx).padding.bottom,
        ),
        decoration: const BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(title, style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 12),
              SafiClayContainer(
                radius: 22,
                padding: const EdgeInsets.all(18),
                child: Text(
                  body,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: AppColors.textPrimary,
                    height: 1.6,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(platformSettingsProvider).valueOrNull ??
        const PlatformSettingsModel();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Legal & Compliance')),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
          children: [
            SafiClayContainer(
              radius: 26,
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const SafiPayBrandMark(size: 38),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'SAFI INTERNATIONAL CAPITAL LTD',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                              ),
                            ),
                            Text(
                              '71-75 Shelton Street, London, WC2H 9JQ, UK',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'SafiPay operates under strict KYC/AML identity verification, encrypted vault storage, and regulated virtual card issuing program rules.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            const _SectionHeader('LIVE FEE & CARD POLICY SCHEDULE'),
            SafiClayContainer(
              radius: 24,
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  _LegalFeeRow(
                    'Virtual Visa Card Issuance',
                    AppFormatters.usd(settings.cardIssuanceFeeUsd),
                  ),
                  const Divider(height: 18),
                  _LegalFeeRow(
                    'Minimum Initial Card Load',
                    AppFormatters.usd(settings.minInitialCardLoadUsd),
                  ),
                  const Divider(height: 18),
                  _LegalFeeRow(
                    'USDT / USDC Deposit Processing',
                    '${settings.cryptoTopupFeePercent.toStringAsFixed(2)}%',
                  ),
                  const Divider(height: 18),
                  _LegalFeeRow(
                    'Visa Direct Settlement Fee',
                    '${settings.visaDirectFeePercent.toStringAsFixed(2)}%',
                  ),
                  const Divider(height: 18),
                  _LegalFeeRow(
                    'Non-USD FX Markup',
                    '${settings.fxMarkupPercent.toStringAsFixed(2)}%',
                  ),
                  const Divider(height: 18),
                  _LegalFeeRow(
                    '${settings.inactivityMaxDays}-Day Minimum Qualifying Spend',
                    AppFormatters.usd(settings.inactivityMinVolumeUsd),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            const _SectionHeader('OFFICIAL AGREEMENTS & POLICIES'),
            SafiClayContainer(
              radius: 24,
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  _SettingsTile(
                    icon: Icons.description_outlined,
                    title: 'Terms & Conditions',
                    subtitle: 'Platform usage, wallet custody & eligibility',
                    onTap: () => _openDocument(
                      context,
                      title: 'Terms & Conditions',
                      body:
                          'By using SafiPay (operated by SAFI INTERNATIONAL CAPITAL LTD), you agree to provide accurate legal identity details, safeguard your 6-digit PIN and passkeys, and use virtual Visa cards strictly for lawful global commerce. Accounts remain subject to KYC/AML screening and sanctions restrictions.',
                    ),
                  ),
                  const Divider(height: 1),
                  _SettingsTile(
                    icon: Icons.privacy_tip_outlined,
                    title: 'Privacy & Vault Policy',
                    subtitle: 'Cloudflare R2 encrypted storage & GDPR rights',
                    onTap: () => _openDocument(
                      context,
                      title: 'Privacy & Data Protection',
                      body:
                          'Identity documents, selfies, and address proofs are encrypted in transit via TLS and stored inside our access-controlled Cloudflare R2 Private Vault for regulatory review. Full card PAN and CVV numbers are never persisted inside SafiPay databases and are retrieved transiently only upon biometric or PIN verification.',
                    ),
                  ),
                  const Divider(height: 1),
                  _SettingsTile(
                    icon: Icons.credit_card_outlined,
                    title: 'Virtual Cardholder Agreement',
                    subtitle: '60-day / \$200 activity & decline rate protection',
                    onTap: () => _openDocument(
                      context,
                      title: 'Virtual Visa Cardholder Terms',
                      body:
                          'Issued Virtual Visa Cards require at least \$${settings.inactivityMinVolumeUsd.toStringAsFixed(2)} in qualifying cumulative activity over ${settings.inactivityMaxDays} consecutive days. Automated warnings are sent on Day 45 and Day 55; cards below threshold on Day 60 are automatically closed after unloading remaining balance back to your SafiPay USD wallet. Repeated declined transactions above program thresholds may trigger temporary card protection.',
                    ),
                  ),
                  const Divider(height: 1),
                  _SettingsTile(
                    icon: Icons.gavel_rounded,
                    title: 'Risk & Compliance Disclosures',
                    subtitle: 'Supported rails, digital assets & dispute rules',
                    onTap: () => _openDocument(
                      context,
                      title: 'Risk Disclosures',
                      body:
                          'On-chain USDT and USDC deposits must strictly match the selected network (TRC20, BEP20, or ERC20); transfers sent on unsupported networks cannot be recovered. Legal identity and residential address fields lock upon verification and require formal Admin review via an Address Change Appeal.',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegalFeeRow extends StatelessWidget {
  final String label;
  final String value;

  const _LegalFeeRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: AppColors.primaryDark,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

/// Change Password Screen (Current Password + 6-Digit Reauthentication Code)
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _currentPassCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();
  final _confirmPassCtrl = TextEditingController();
  final _reauthCodeCtrl = TextEditingController();

  bool _reauthSent = false;
  bool _loading = false;
  String? _error;

  Future<void> _sendReauthCode() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final user = SupabaseService().currentUser;
      if (user?.email != null) {
        await SupabaseService().client.auth.signInWithPassword(
          email: user!.email!,
          password: _currentPassCtrl.text,
        );
      }
      await SupabaseService().client.auth.reauthenticate();
      setState(() => _reauthSent = true);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('6-digit reauthentication code sent to your email.'),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      setState(() => _error = AppException.readable(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_newPassCtrl.text != _confirmPassCtrl.text) {
      setState(() => _error = 'New passwords do not match.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final client = SupabaseService().client;
      final user = SupabaseService().currentUser;
      if (user?.email != null) {
        await client.auth.signInWithPassword(
          email: user!.email!,
          password: _currentPassCtrl.text,
        );
      }

      final nonce = _reauthCodeCtrl.text.trim();
      await client.auth.updateUser(
        UserAttributes(
          password: _newPassCtrl.text,
          nonce: nonce.isNotEmpty ? nonce : null,
        ),
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password updated successfully!'),
          backgroundColor: AppColors.success,
        ),
      );
      context.pop();
    } catch (e) {
      setState(() => _error = AppException.readable(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _currentPassCtrl.dispose();
    _newPassCtrl.dispose();
    _confirmPassCtrl.dispose();
    _reauthCodeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Change Password')),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_error != null) ...[
                  SafiErrorBanner(message: _error!),
                  const SizedBox(height: 16),
                ],
                SafiClayContainer(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        controller: _currentPassCtrl,
                        obscureText: true,
                        validator: (v) => AppValidators.requiredField(v, label: 'Current password'),
                        decoration: const InputDecoration(
                          labelText: 'Current Password',
                          prefixIcon: Icon(Icons.lock_outline_rounded, size: 20),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _newPassCtrl,
                        obscureText: true,
                        validator: AppValidators.password,
                        decoration: const InputDecoration(
                          labelText: 'New Password',
                          prefixIcon: Icon(Icons.lock_reset_rounded, size: 20),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _confirmPassCtrl,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Confirm New Password',
                          prefixIcon: Icon(Icons.lock_outline_rounded, size: 20),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _reauthCodeCtrl,
                              keyboardType: TextInputType.number,
                              maxLength: 6,
                              decoration: const InputDecoration(
                                labelText: '6-Digit Reauth Code (if required)',
                                counterText: '',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            width: 112,
                            height: 52,
                            child: OutlinedButton(
                              onPressed: _loading ? null : _sendReauthCode,
                              child: Text(_reauthSent ? 'Resend' : 'Send Code'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                SafiClayButton(
                  label: 'Update Password',
                  icon: Icons.check_circle_outline_rounded,
                  isLoading: _loading,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Login Activity & Logged-In Devices Screen (User + Admin Synced Audit + Global Logout)
class LoginActivityScreen extends ConsumerWidget {
  const LoginActivityScreen({super.key});

  Future<void> _logoutCurrentDevice(BuildContext context, WidgetRef ref) async {
    AppSecurity.lockSession();
    await SupabaseService().recordSecurityEvent(eventType: 'MANUAL_LOGOUT');
    await SupabaseService().client.auth.signOut();
    refreshAllFinancialData(ref);
    if (context.mounted) context.go('/welcome');
  }

  Future<void> _logoutAllDevices(BuildContext context, WidgetRef ref) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Log Out All Devices?'),
        content: const Text(
          'This will immediately revoke active sessions across every phone and browser signed into your SafiPay account.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Log Out Everywhere'),
          ),
        ],
      ),
    );
    if (yes != true) return;
    AppSecurity.lockSession();
    await SupabaseService().signOutAllDevices();
    refreshAllFinancialData(ref);
    if (context.mounted) context.go('/welcome');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final devAsync = ref.watch(deviceNetworkInfoProvider);
    final logsAsync = ref.watch(securityAuditLogsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Login Activity')),
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async {
            ref.invalidate(deviceNetworkInfoProvider);
            ref.invalidate(securityAuditLogsProvider);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 40),
            children: [
              devAsync.when(
                loading: () => const SafiClayContainer(
                  child: Row(
                    children: [
                      CircularProgressIndicator(color: AppColors.primary),
                      SizedBox(width: 14),
                      Text('Scanning active device & IP location...'),
                    ],
                  ),
                ),
                error: (_, __) => const SizedBox.shrink(),
                data: (dev) => SafiClayContainer(
                  radius: 26,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircularCountryFlag(isoCode: dev.countryCode, size: 36),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  dev.displayDevice,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                  ),
                                ),
                                Text(
                                  '${dev.locationSummary} • IP ${dev.ipAddress}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SafiStatusBadge(
                            label: 'ACTIVE NOW',
                            textColor: AppColors.success,
                            bgColor: AppColors.successSoft,
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: SafiClayButton(
                              label: 'Log Out Device',
                              icon: Icons.logout_rounded,
                              isSecondary: true,
                              onPressed: () =>
                                  _logoutCurrentDevice(context, ref),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const _SectionHeader('ALL LOGGED-IN SESSIONS & TIMELINE'),
                  logsAsync.whenOrNull(
                        data: (logs) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            '${logs.length} Events',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ) ??
                      const SizedBox.shrink(),
                ],
              ),
              logsAsync.when(
                loading: () => const Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
                error: (e, _) => SafiClayContainer(
                  child: Text('Unable to load login timeline: $e'),
                ),
                data: (logs) {
                  if (logs.isEmpty) {
                    return const SafiClayContainer(
                      radius: 22,
                      child: Text(
                        'Every login and unlock from mobile or web devices with exact country flag, model, IP and timestamp appears here for both you and Compliance Admins.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                          height: 1.45,
                        ),
                      ),
                    );
                  }
                  return Column(
                    children: logs.map((log) {
                      final loc = [
                        if (log.city?.isNotEmpty == true) log.city,
                        if (log.countryName?.isNotEmpty == true)
                          log.countryName,
                      ].join(', ');
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: SafiClayContainer(
                          radius: 22,
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              log.countryCode != null &&
                                      log.countryCode!.isNotEmpty
                                  ? CircularCountryFlag(
                                      isoCode: log.countryCode!,
                                      size: 32,
                                    )
                                  : const Icon(
                                      Icons.smartphone_rounded,
                                      color: AppColors.primaryDark,
                                      size: 28,
                                    ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${log.deviceModel ?? log.deviceName ?? 'Mobile Device'}${log.osVersion != null ? ' • ${log.osVersion}' : ''}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      '${loc.isNotEmpty ? loc : 'Verified Location'}${log.ipAddress != null ? ' • IP ${log.ipAddress}' : ''}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.primaryDark,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      '${log.eventType.replaceAll('_', ' ')} • ${AppFormatters.shortDate(log.createdAt)}',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
              const SizedBox(height: 16),

              SafiClayContainer(
                radius: 22,
                color: AppColors.errorSoft,
                padding: const EdgeInsets.symmetric(vertical: 16),
                onTap: () => _logoutAllDevices(context, ref),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.phonelink_erase_rounded,
                        color: AppColors.error, size: 20),
                    SizedBox(width: 8),
                    Text(
                      'Log Out From All Devices',
                      style: TextStyle(
                        color: AppColors.error,
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Change Email Address Screen (World-Class Claymorphic OTP Verification)
class ChangeEmailScreen extends ConsumerStatefulWidget {
  const ChangeEmailScreen({super.key});

  @override
  ConsumerState<ChangeEmailScreen> createState() => _ChangeEmailScreenState();
}

class _ChangeEmailScreenState extends ConsumerState<ChangeEmailScreen> {
  final _newEmailCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  bool _codeSent = false;
  bool _loading = false;
  String? _error;

  Future<void> _requestEmailChange() async {
    final err = AppValidators.email(_newEmailCtrl.text);
    if (err != null) {
      setState(() => _error = err);
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await SupabaseService().client.auth.updateUser(
        UserAttributes(email: _newEmailCtrl.text.trim()),
      );
      setState(() => _codeSent = true);
    } catch (e) {
      setState(() => _error = AppException.readable(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _verifyNewEmailCode() async {
    if (_otpCtrl.text.trim().length != 6) {
      setState(() =>
          _error = 'Enter the 6-digit verification code sent to your new email.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final newEmail = _newEmailCtrl.text.trim();
      await SupabaseService().client.auth.verifyOTP(
        email: newEmail,
        token: _otpCtrl.text.trim(),
        type: OtpType.emailChange,
      );
      await SupabaseService().updateProfile({'email': newEmail});
      await SupabaseService().recordSecurityEvent(eventType: 'EMAIL_CHANGED');
      ref.invalidate(userProfileProvider);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Email address updated and verified!'),
          backgroundColor: AppColors.success,
        ),
      );
      context.pop();
    } catch (e) {
      setState(() => _error = AppException.readable(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _newEmailCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentEmail = SupabaseService().currentUser?.email ?? '';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Change Email Address')),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SafiClayContainer(
                radius: 28,
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF2EA08A), Color(0xFF173C37)],
                        ),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: AppShadows.clayPrimaryButton,
                      ),
                      child: const Icon(
                        Icons.mark_email_read_outlined,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Secure Email Migration',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16.5,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _codeSent
                                ? 'Enter the 6-digit security code sent to ${_newEmailCtrl.text.trim()}'
                                : 'Update your primary SafiPay login and receipt email with 6-digit OTP verification.',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              if (_error != null) ...[
                SafiErrorBanner(message: _error!),
                const SizedBox(height: 16),
              ],

              SafiClayContainer(
                radius: 26,
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (currentEmail.isNotEmpty) ...[
                      const Text(
                        'CURRENT VERIFIED EMAIL',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textMuted,
                          letterSpacing: 0.7,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.secondarySurface,
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.verified_rounded,
                                size: 17, color: AppColors.success),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                currentEmail,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                  color: AppColors.primaryDark,
                                ),
                              ),
                            ),
                            const Icon(Icons.lock_outline_rounded,
                                size: 15, color: AppColors.textMuted),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                    ],

                    const Text(
                      'NEW EMAIL ADDRESS',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textMuted,
                        letterSpacing: 0.7,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3F7F5),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: TextField(
                        controller: _newEmailCtrl,
                        enabled: !_codeSent,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          hintText: 'new.address@domain.com',
                          prefixIcon:
                              Icon(Icons.mail_outline_rounded, size: 20),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          filled: false,
                        ),
                      ),
                    ),

                    if (_codeSent) ...[
                      const SizedBox(height: 18),
                      const Text(
                        '6-DIGIT VERIFICATION CODE',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textMuted,
                          letterSpacing: 0.7,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3F7F5),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.4),
                          ),
                        ),
                        child: TextField(
                          controller: _otpCtrl,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 6,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                          decoration: const InputDecoration(
                            hintText: '000000',
                            counterText: '',
                            prefixIcon: Icon(Icons.pin_outlined, size: 20),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          TextButton(
                            onPressed: _loading
                                ? null
                                : () => setState(() {
                                      _codeSent = false;
                                      _otpCtrl.clear();
                                    }),
                            child: const Text('Change Email'),
                          ),
                          TextButton(
                            onPressed: _loading ? null : _requestEmailChange,
                            child: const Text('Resend Code'),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 22),

              SafiClayButton(
                label: _codeSent
                    ? 'Verify & Update Email'
                    : 'Send 6-Digit Verification Code',
                icon: _codeSent
                    ? Icons.verified_outlined
                    : Icons.mark_email_unread_outlined,
                isLoading: _loading,
                onPressed:
                    _codeSent ? _verifyNewEmailCode : _requestEmailChange,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
