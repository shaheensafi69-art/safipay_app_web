// ==============================================================================
// SCREENS 65-71 & 74: PROFILE, SECURITY CENTER, LANGUAGE, PRIVACY, LEGAL & LOGOUT
// File: lib/features/profile/presentation/profile_screens.dart
// ==============================================================================

// ignore_for_file: experimental_member_use

import 'dart:io';
import 'package:flutter/foundation.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../app/localization/app_localizations.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/api/supabase_service.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/security/app_security.dart';
import '../../../core/security/web_passkey_service.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/validators/app_validators.dart';
import '../../../shared/models/country_data.dart';
import '../../../shared/models/models.dart';
import '../../../shared/services/app_providers.dart';
import '../../../shared/widgets/country_picker.dart';
import '../../../shared/widgets/desktop_app_shell.dart';
import '../../../shared/widgets/safi_otp_input.dart';
import '../../../shared/widgets/safipay_components.dart';
import '../../../shared/widgets/safipay_illustrations.dart';

import '../../../shared/widgets/app_back_navigation_scope.dart';

/// Screen 65: Profile & Settings Overview (Claymorphic)
class ProfileOverviewScreen extends ConsumerWidget {
  const ProfileOverviewScreen({super.key});

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(AppLocalizations.tr('Log Out of SafiPay?')),
        content: Text(
          AppLocalizations.tr('Your PIN & biometric settings stay securely saved. Sign back in anytime with your email and PIN.'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(context.tr('Cancel')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(context.tr('Sign Out')),
          ),
        ],
      ),
    );

    if (yes == true) {
      AppSecurity.lockSession();
      await SupabaseService().signOutCurrentDevice();
      refreshAllFinancialData(ref);
      if (context.mounted) context.go('/welcome');
    }
  }

  Future<void> _showThemePicker(BuildContext context, WidgetRef ref) async {
    final current = ref.read(themeModeProvider);
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetCtx) {
        final c = sheetCtx.safiColors;
        final options = <(ThemeMode, String, IconData)>[
          (ThemeMode.light, sheetCtx.t('themeLight'), Icons.light_mode_rounded),
          (ThemeMode.dark, sheetCtx.t('themeDark'), Icons.dark_mode_rounded),
          (
            ThemeMode.system,
            sheetCtx.t('themeSystem'),
            Icons.brightness_auto_rounded
          ),
        ];
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: c.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  sheetCtx.tr('Appearance & Theme'),
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  sheetCtx.tr(
                      'Choose your preferred visual theme across SafiPay.'),
                  style: TextStyle(fontSize: 12.5, color: c.textSecondary),
                ),
                const SizedBox(height: 14),
                for (final opt in options) ...[
                  ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    tileColor: current == opt.$1
                        ? c.secondarySurface
                        : Colors.transparent,
                    leading: Icon(
                      opt.$3,
                      color: current == opt.$1 ? c.primary : c.textSecondary,
                    ),
                    title: Text(
                      opt.$2,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: c.textPrimary,
                      ),
                    ),
                    trailing: current == opt.$1
                        ? Icon(Icons.check_circle_rounded, color: c.primary)
                        : null,
                    onTap: () async {
                      await ref
                          .read(themeModeProvider.notifier)
                          .setThemeMode(opt.$1);
                      if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                    },
                  ),
                  const SizedBox(height: 6),
                ],
              ],
            ),
          ),
        );
      },
    );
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
    final isDesktop = isDesktopAppViewport(context);

    final identityCard = SafiClayContainer(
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
                      gradient: AppColors.primaryGradient,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.isDark
                            ? AppColors.darkAccentBright.withValues(alpha: 0.55)
                            : Colors.white,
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
                                  style: TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.onPrimary,
                                  ),
                                ),
                              ),
                            )
                          : Center(
                              child: Text(
                                fullName.isNotEmpty
                                    ? fullName[0].toUpperCase()
                                    : 'S',
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.onPrimary,
                                ),
                              ),
                            ),
                    ),
                  ),
                  PositionedDirectional(
                    end: -2,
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
                      style: TextStyle(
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
                          Flexible(child: Text(
                            '@$tag',
                            style: TextStyle(
                              fontSize: 13.5,
                              color: AppColors.primary,
                              fontWeight: FontWeight.w800,
                            ),
                          )),
                          const SizedBox(width: 4),
                          Icon(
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
                        style: TextStyle(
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
          if (profile?.phone != null && profile!.phone!.trim().isNotEmpty) ...[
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
                  Icon(
                    Icons.phone_outlined,
                    size: 15,
                    color: AppColors.primaryDark,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    profile.phone!,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryDark,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    countryIso.toUpperCase(),
                    style: TextStyle(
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
    );

    final logoutCard = SafiClayContainer(
      radius: 20,
      color: AppColors.errorSoft,
      padding: const EdgeInsets.symmetric(vertical: 16),
      onTap: () => _confirmLogout(context, ref),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.logout_rounded, color: AppColors.error, size: 20),
          SizedBox(width: 8),
          Text(
            AppLocalizations.tr('Log Out'),
            style: TextStyle(
              color: AppColors.error,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );

    final settingsSections = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(context.tr('ACCOUNT & SECURITY')),
        SafiClayContainer(
          radius: 24,
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              _SettingsTile(
                icon: Icons.person_outline_rounded,
                title: context.tr('Personal Information'),
                subtitle: context.tr('Edit phone, address & identity details'),
                onTap: () => context.push('/profile/personal-information'),
              ),
              const Divider(height: 1),
              _SettingsTile(
                icon: Icons.verified_user_outlined,
                title: context.tr('KYC Verification'),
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
                title: context.tr('Security Center'),
                subtitle: context.tr('PIN, Biometrics, Password & Email'),
                onTap: () => context.push('/profile/security'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _SectionHeader(context.tr('PREFERENCES')),
        SafiClayContainer(
          radius: 24,
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              _SettingsTile(
                icon: context.isDarkMode
                    ? Icons.dark_mode_rounded
                    : Icons.light_mode_rounded,
                title: context.tr('Appearance & Theme'),
                subtitle: switch (ref.watch(themeModeProvider)) {
                  ThemeMode.dark => context.t('themeDark'),
                  ThemeMode.system => context.t('themeSystem'),
                  ThemeMode.light => context.t('themeLight'),
                },
                onTap: () => _showThemePicker(context, ref),
              ),
              const Divider(height: 1),
              _SettingsTile(
                icon: Icons.language_rounded,
                title: context.tr('Language'),
                subtitle: AppLocalizations.languageDisplayName,
                onTap: () => context.push('/profile/language'),
              ),
              const Divider(height: 1),
              _SettingsTile(
                icon: Icons.notifications_none_rounded,
                title: context.tr('Notification Settings'),
                onTap: () => context.push('/profile/notifications'),
              ),
              const Divider(height: 1),
              _SettingsTile(
                icon: Icons.privacy_tip_outlined,
                title: context.tr('Privacy Settings'),
                onTap: () => context.push('/profile/privacy'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _SectionHeader(context.tr('SUPPORT & COMPLIANCE')),
        SafiClayContainer(
          radius: 24,
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              _SettingsTile(
                icon: Icons.support_agent_rounded,
                title: context.tr('Help Center & Support Tickets'),
                onTap: () => context.push('/support'),
              ),
              const Divider(height: 1),
              _SettingsTile(
                icon: Icons.gavel_rounded,
                title: context.tr('Legal Center & Fees'),
                subtitle:
                    context.tr('Terms, Privacy, Cardholder Terms & Risk'),
                onTap: () => context.push('/profile/legal'),
              ),
            ],
          ),
        ),
      ],
    );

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
            padding: EdgeInsets.fromLTRB(
              isDesktop ? 28 : 20,
              isDesktop ? 22 : 14,
              isDesktop ? 28 : 20,
              isDesktop ? 36 : 124,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    if (!isDesktop)
                      const Padding(
                        padding: EdgeInsetsDirectional.only(end: 4),
                        child: SafiBackButton(),
                      ),
                    Expanded(child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppLocalizations.tr('Profile & Settings'),
                          style: Theme.of(context)
                              .textTheme
                              .headlineMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          AppLocalizations.tr('Account identity, security & compliance'),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    )),
                    SafiClayContainer(
                      radius: 16,
                      padding: const EdgeInsets.all(10),
                      onTap: () => ref.invalidate(userProfileProvider),
                      child: profileAsync.isLoading
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.primary,
                              ),
                            )
                          : Icon(
                              Icons.sync_rounded,
                              size: 20,
                              color: AppColors.primaryDark,
                            ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                if (isDesktop)
                  DesktopResponsiveColumns(
                    primaryFlex: 5,
                    secondaryFlex: 7,
                    columnGap: 24,
                    primary: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        identityCard,
                        const SizedBox(height: 18),
                        logoutCard,
                      ],
                    ),
                    secondary: settingsSections,
                  )
                else ...[
                  identityCard,
                  const SizedBox(height: 20),
                  settingsSections,
                  const SizedBox(height: 22),
                  logoutCard,
                ],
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
      padding: const EdgeInsetsDirectional.only(start: 4, bottom: 8),
      child: Text(
        AppLocalizations.tr(text),
        style: TextStyle(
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
      title: Text(title,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
      subtitle: subtitle != null
          ? Text(subtitle!,
              style:
                  TextStyle(fontSize: 12, color: AppColors.textSecondary))
          : null,
      trailing: trailing ??
          Icon(AppLocalizations.chevronForward(context), color: AppColors.textMuted),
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
  Future<void> _changeAvatar() async {
    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (image == null || !mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      messenger.showSnackBar(
          SnackBar(content: Text(AppLocalizations.tr('Uploading profile photo…'))));
      await SupabaseService().uploadProfileAvatar(await image.readAsBytes());
      if (mounted) {
        ref.invalidate(userProfileProvider);
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(
            SnackBar(content: Text(AppLocalizations.tr('Profile photo updated.'))));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(AppLocalizations.localizeSystemMessage(
                'Photo upload failed: ${AppException.readable(error)}'))));
      }
    }
  }

  Future<void> _removeAvatar() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(AppLocalizations.tr('Remove profile photo?')),
        content: Text(AppLocalizations.tr('Your initials will appear on your profile.')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: Text(AppLocalizations.tr('Cancel'))),
          FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(AppLocalizations.tr('Remove'))),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await SupabaseService().removeProfileAvatar();
      ref.invalidate(userProfileProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(AppLocalizations.tr('Profile photo removed.'))));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(AppLocalizations.localizeSystemMessage(
                'Could not remove photo: ${AppException.readable(error)}'))));
      }
    }
  }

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
      appBar: AppBar(leading: const SafiBackButton(), title: Text(AppLocalizations.tr('Personal Information'))),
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
                const _SectionHeader('PROFILE PHOTO'),
                SafiClayContainer(
                  radius: 24,
                  padding: const EdgeInsets.all(18),
                  child: Row(children: [
                    CircleAvatar(
                      radius: 32,
                      backgroundColor: AppColors.secondarySurface,
                      foregroundImage: p?.imageUrl?.isNotEmpty == true
                          ? NetworkImage(p!.imageUrl!)
                          : null,
                      child: Icon(Icons.person_outline_rounded,
                          color: AppColors.primaryDark, size: 30),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                        child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(AppLocalizations.tr('Your profile photo'),
                            style: TextStyle(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Wrap(spacing: 8, children: [
                          TextButton.icon(
                              onPressed: _changeAvatar,
                              icon: const Icon(Icons.photo_library_outlined),
                              label: Text(AppLocalizations.tr('Choose photo'))),
                          if (p?.imageUrl?.isNotEmpty == true)
                            TextButton(
                                onPressed: _removeAvatar,
                                child: Text(AppLocalizations.tr('Remove'))),
                        ]),
                      ],
                    )),
                  ]),
                ),
                const SizedBox(height: 18),
                // Locked Notice Banner
                SafiClayContainer(
                  radius: 22,
                  color: AppColors.softBlueSurface,
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.lock_outline_rounded,
                          color: AppColors.info, size: 20),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          AppLocalizations.tr('Verified legal details (name, date of birth, country & residential address) are locked for compliance. To change your address, submit an Address Change Appeal below.'),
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
                        label: AppLocalizations.tr('First Name'),
                        value:
                            p?.firstName ?? p?.fullName.split(' ').first ?? '-',
                      ),
                      const Divider(height: 20),
                      _LockedInfoRow(
                        icon: Icons.badge_outlined,
                        label: AppLocalizations.tr('Last Name'),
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
                        label: AppLocalizations.tr('Date of Birth'),
                        value: p?.dateOfBirth ?? 'Not set yet',
                      ),
                      const Divider(height: 20),
                      _LockedCountryRow(
                        label: AppLocalizations.tr('Nationality'),
                        countryName: natCountryName,
                        isoCode: natIso,
                      ),
                      const Divider(height: 20),
                      _LockedCountryRow(
                        label: AppLocalizations.tr('Country of Residence'),
                        countryName: resCountryName,
                        isoCode: resIso,
                      ),
                      if (p?.occupation != null &&
                          p!.occupation!.isNotEmpty) ...[
                        const Divider(height: 20),
                        _LockedInfoRow(
                          icon: Icons.work_outline_rounded,
                          label: AppLocalizations.tr('Occupation'),
                          value: p.occupation!,
                        ),
                      ],
                      if (p?.incomeRange != null &&
                          p!.incomeRange!.isNotEmpty) ...[
                        const Divider(height: 20),
                        _LockedInfoRow(
                          icon: Icons.payments_outlined,
                          label: AppLocalizations.tr('Income Bracket'),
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
                        label: AppLocalizations.tr('Email Address'),
                        value: p?.email.isNotEmpty == true ? p!.email : '-',
                        trailing: TextButton(
                          onPressed: () =>
                              context.push('/profile/change-email'),
                          child: Text(AppLocalizations.tr('Change')),
                        ),
                      ),
                      const Divider(height: 20),
                      _LockedInfoRow(
                        icon: Icons.phone_outlined,
                        label: AppLocalizations.tr('Phone Number'),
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
                        label: AppLocalizations.tr('Street / Full Address'),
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
                              label: AppLocalizations.tr('City'),
                              value: p?.city ?? '-',
                            ),
                          ),
                          Expanded(
                            child: _LockedInfoRow(
                              icon: Icons.markunread_mailbox_outlined,
                              label: AppLocalizations.tr('Postal Code'),
                              value: p?.postalCode ?? '-',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      SafiClayButton(
                        label: AppLocalizations.tr('Submit Address Change Appeal'),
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
                  loading: () => SafiClayContainer(
                    child: Center(
                      child:
                          CircularProgressIndicator(color: AppColors.primary),
                    ),
                  ),
                  error: (e, _) => SafiClayContainer(
                    child: Text(AppLocalizations.localizeSystemMessage(
                        'Could not load appeals: $e')),
                  ),
                  data: (appeals) {
                    if (appeals.isEmpty) {
                      return SafiClayContainer(
                        radius: 22,
                        padding: const EdgeInsets.all(18),
                        child: Text(
                          AppLocalizations.tr('No address change appeals submitted. If you move or need a correction, submit an appeal above for Admin review.'),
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
                                Wrap(
                                  alignment:
                                      WrapAlignment.spaceBetween,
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
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${AppLocalizations.tr('Reason')}: ${a.reason}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                                if (a.adminNotes != null &&
                                    a.adminNotes!.trim().isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    '${AppLocalizations.tr('Admin Note')}: ${a.adminNotes}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primaryDark,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 6),
                                Text(
                                  AppFormatters.shortDate(a.createdAt),
                                  style: TextStyle(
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
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value.isEmpty ? '-' : value,
                style: TextStyle(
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
          Icon(Icons.lock_rounded, size: 14, color: AppColors.textMuted),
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
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                countryName,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
        Icon(Icons.lock_rounded, size: 14, color: AppColors.textMuted),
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
        SnackBar(
          backgroundColor: AppColors.success,
          content: Text(AppLocalizations.tr('Address change appeal submitted for Admin review.')),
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
        decoration: BoxDecoration(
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
                        gradient: AppColors.primaryGradient,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: AppShadows.clayPrimaryButton,
                      ),
                      child: Icon(
                        Icons.edit_location_alt_rounded,
                        color: AppColors.onPrimary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppLocalizations.tr('Address Change Appeal'),
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            AppLocalizations.tr('Compliance review queue • Cloudflare R2 Vault'),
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
                      Text(
                        AppLocalizations.tr('NEW COUNTRY OF RESIDENCE'),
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
                            title: AppLocalizations.tr('Select New Country'),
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
                            color: AppColors.secondarySurface,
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
                      Text(
                        AppLocalizations.tr('NEW STREET ADDRESS'),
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
                          color: AppColors.secondarySurface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: TextFormField(
                          controller: _streetCtrl,
                          validator: (v) => AppValidators.requiredField(
                            v,
                            label: AppLocalizations.tr('New street address'),
                          ),
                          decoration: InputDecoration(
                            hintText: AppLocalizations.tr('Building, street name & unit number'),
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
                                Text(
                                  AppLocalizations.tr('CITY'),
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
                                    color: AppColors.secondarySurface,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: TextFormField(
                                    controller: _cityCtrl,
                                    validator: (v) =>
                                        AppValidators.requiredField(
                                      v,
                                      label: AppLocalizations.tr('City'),
                                    ),
                                    decoration: InputDecoration(
                                      hintText: AppLocalizations.tr('City'),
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
                                Text(
                                  AppLocalizations.tr('POSTAL CODE'),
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
                                    color: AppColors.secondarySurface,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: TextFormField(
                                    controller: _postalCtrl,
                                    decoration: InputDecoration(
                                      hintText: AppLocalizations.tr('Optional'),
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
                      Text(
                        AppLocalizations.tr('REASON FOR CHANGE'),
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
                          color: AppColors.secondarySurface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: TextFormField(
                          controller: _reasonCtrl,
                          maxLines: 2,
                          validator: (v) => AppValidators.requiredField(
                            v,
                            label: AppLocalizations.tr('Reason for appeal'),
                          ),
                          decoration: InputDecoration(
                            hintText:
                                AppLocalizations.tr('Relocated residence, updated lease or utility bill'),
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
                            Text(
                              AppLocalizations.tr('Utility bill, bank statement or lease (Cloudflare R2)'),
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
                  label: AppLocalizations.tr('Submit Appeal to Admin'),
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
  int? _passkeyCount;
  bool _bioEnabled = false;
  bool _twoFactor = false;
  bool _requireTransferPin = true;
  bool _pinSet = false;
  bool _privacyShield = true;
  int _autoLockMinutes = 2;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (WebPasskeyService.supported) {
      try {
        final keys = await WebPasskeyService.listPasskeys();
        if (mounted) setState(() => _passkeyCount = keys.length);
      } catch (_) {
        if (mounted) setState(() => _passkeyCount = null);
      }
    }
    final bio = await AppSecurity.isBiometricsEnabled();
    final hasPin = await AppSecurity.isPinSet();
    final autoLock = await AppSecurity.getAutoLockMinutes();
    final shield = await AppSecurity.isPrivacyShieldEnabled();
    final secRow = await SupabaseService().getUserSecuritySettings();
    final p = ref.read(userProfileProvider).valueOrNull;
    if (mounted) {
      setState(() {
        _bioEnabled = bio;
        _pinSet = hasPin;
        _autoLockMinutes = autoLock;
        _privacyShield = shield;
        _twoFactor = p?.twoFactorEnabled ?? false;
        _requireTransferPin = secRow?['require_pin_for_transfers'] != false;
        _loading = false;
      });
    }
  }

  Future<void> _openPasskeysScreen() async {
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => const PasskeysScreen(),
      ),
    );
    if (mounted) {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final logsAsync = ref.watch(securityAuditLogsProvider);
    final devAsync = ref.watch(deviceNetworkInfoProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(leading: const SafiBackButton(), title: Text(AppLocalizations.tr('Security Center'))),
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
                        gradient: AppColors.primaryGradient,
                        borderRadius: BorderRadius.circular(17),
                        boxShadow: AppShadows.clayPrimaryButton,
                      ),
                      child: Icon(
                        Icons.verified_user_rounded,
                        color: AppColors.onPrimary,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppLocalizations.tr('Account Shield Active'),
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
                            style: TextStyle(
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
                      title: AppLocalizations.tr('Change 6-Digit Security PIN'),
                      subtitle: _pinSet
                          ? 'Persisted across logins'
                          : 'Set a 6-digit PIN',
                      onTap: () => context.push('/security/create-pin'),
                    ),
                    const Divider(height: 1),
                    _SettingsTile(
                      icon: Icons.lock_reset_rounded,
                      title: AppLocalizations.tr('Change Password'),
                      subtitle: AppLocalizations.tr('Requires current password & 6-digit OTP'),
                      onTap: () => context.push('/profile/change-password'),
                    ),
                    const Divider(height: 1),
                    _SettingsTile(
                      icon: Icons.mark_email_read_outlined,
                      title: AppLocalizations.tr('Change Email Address'),
                      subtitle: AppLocalizations.tr('Verify via 6-digit confirmation code'),
                      onTap: () => context.push('/profile/change-email'),
                    ),
                    const Divider(height: 1),
                    _SettingsTile(
                      icon: Icons.devices_other_rounded,
                      title: AppLocalizations.tr('Login Activity & Active Devices'),
                      subtitle:
                          AppLocalizations.tr('View device models, countries, times & log out'),
                      onTap: () =>
                          context.push('/profile/security/login-activity'),
                    ),
                    const Divider(height: 1),
                    _SettingsTile(
                      icon: Icons.key_rounded,
                      title: AppLocalizations.tr('Passkeys (WebAuthn)'),
                      subtitle: !WebPasskeyService.supported
                          ? AppLocalizations.tr('Unavailable on this device')
                          : _passkeyCount == null
                              ? AppLocalizations.tr('Tap to manage device passkeys (Max 3)')
                              : '$_passkeyCount / ${WebPasskeyService.maxPasskeysPerAccount} ${AppLocalizations.tr('registered')} · ${AppLocalizations.tr('1 per device')}',
                      onTap: _openPasskeysScreen,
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
                    if (kIsWeb)
                      ListTile(
                        leading: Icon(Icons.fingerprint_rounded,
                            color: AppColors.primary),
                        title: Text(AppLocalizations.tr('Device verification')),
                        subtitle: Text(
                            AppLocalizations.tr('Use Passkeys above to unlock with your device security prompt.')),
                      )
                    else
                      SwitchListTile(
                        secondary: Icon(Icons.fingerprint_rounded,
                            color: AppColors.primary),
                        title: Text(AppLocalizations.tr('Biometric Login'),
                            style: TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 14)),
                        subtitle: Text(
                            AppLocalizations.tr('Face ID / Fingerprint unlock stored in DB'),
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
                      secondary: Icon(Icons.send_to_mobile_rounded,
                          color: AppColors.primary),
                      title: Text(AppLocalizations.tr('Require PIN for Transfers'),
                          style: TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 14)),
                      subtitle: Text(
                          AppLocalizations.tr('Step-up PIN/Biometrics for P2P & Card funding'),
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
                      secondary: Icon(Icons.security_rounded,
                          color: AppColors.primary),
                      title: Text(AppLocalizations.tr('Two-Factor Authentication'),
                          style: TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 14)),
                      subtitle: Text(
                          AppLocalizations.tr('Email OTP confirmation on sensitive actions'),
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
                    const Divider(height: 1),
                    SwitchListTile(
                      secondary: Icon(Icons.visibility_off_outlined,
                          color: AppColors.primary),
                      title: Text(AppLocalizations.tr('App-Switcher Privacy Shield'),
                          style: TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 14)),
                      subtitle: Text(
                          AppLocalizations.tr('Hide balances & cards when switching apps'),
                          style: TextStyle(fontSize: 12)),
                      activeThumbColor: AppColors.primary,
                      value: _privacyShield,
                      onChanged: (v) async {
                        await AppSecurity.setPrivacyShieldEnabled(v);
                        if (mounted) setState(() => _privacyShield = v);
                      },
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: Icon(Icons.timer_outlined,
                          color: AppColors.primary),
                      title: Text(AppLocalizations.tr('Auto-Lock Timeout'),
                          style: TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 14)),
                      subtitle: Text(
                          AppLocalizations.tr('Lock session after background or inactivity'),
                          style: TextStyle(fontSize: 12)),
                      trailing: DropdownButton<int>(
                        value: _autoLockMinutes,
                        underline: const SizedBox.shrink(),
                        items: const [1, 2, 5, 15]
                            .map((m) => DropdownMenuItem<int>(
                                  value: m,
                                  child: Text('$m min',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13)),
                                ))
                            .toList(),
                        onChanged: (v) async {
                          if (v == null) return;
                          await AppSecurity.setAutoLockMinutes(v);
                          if (mounted) setState(() => _autoLockMinutes = v);
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              const _SectionHeader('CURRENT DEVICE & LIVE NETWORK'),
              devAsync.when(
                loading: () => SafiClayContainer(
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
                      Text(AppLocalizations.tr('Detecting device hardware & IP geolocation...')),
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
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: AppColors.secondarySurface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: AppColors.primary.withValues(alpha: 0.25),
                              ),
                            ),
                            child: Icon(
                              dev.deviceCategory == 'desktop'
                                  ? Icons.laptop_mac_rounded
                                  : dev.deviceCategory == 'tablet'
                                      ? Icons.tablet_mac_rounded
                                      : Icons.smartphone_rounded,
                              color: AppColors.primaryDark,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  dev.friendlyDeviceName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Row(
                                  children: [
                                    CircularCountryFlag(
                                      isoCode: dev.countryCode,
                                      size: 16,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        dev.locationSummary,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          SafiStatusBadge(
                            label: AppLocalizations.tr('THIS DEVICE'),
                            textColor: AppColors.success,
                            bgColor: AppColors.successSoft,
                          ),
                        ],
                      ),
                      const Divider(height: 22),
                      _LockedInfoRow(
                        icon: Icons.public_rounded,
                        label: AppLocalizations.tr('Public IP Address'),
                        value: dev.ipAddress,
                      ),
                      if (dev.detectedAtIso.isNotEmpty) ...[
                        const Divider(height: 16),
                        _LockedInfoRow(
                          icon: Icons.schedule_rounded,
                          label: AppLocalizations.tr('Date & Time'),
                          value: AppFormatters.shortDate(dev.detectedAtIso),
                        ),
                      ],
                      if (dev.osVersion.isNotEmpty) ...[
                        const Divider(height: 16),
                        _LockedInfoRow(
                          icon: Icons.memory_rounded,
                          label: AppLocalizations.tr('Operating System'),
                          value: dev.osVersion,
                        ),
                      ],
                      if (dev.isp.isNotEmpty) ...[
                        const Divider(height: 16),
                        _LockedInfoRow(
                          icon: Icons.router_outlined,
                          label: AppLocalizations.tr('Network Provider (ISP)'),
                          value: dev.isp,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),

              SafiClayContainer(
                radius: 22,
                color: AppColors.errorSoft,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                onTap: () => context.push('/profile/delete-account'),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.error.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.delete_forever_rounded, color: AppColors.error),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppLocalizations.tr('Delete Account'),
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14.5,
                              color: AppColors.error,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            AppLocalizations.tr(
                              'Permanently close your SafiPay account and request deletion of your personal information.',
                            ),
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: AppColors.error),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              const _SectionHeader('LOGGED-IN DEVICES & SECURITY ACTIVITY'),
              logsAsync.when(
                loading: () => SafiClayContainer(
                  child: Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  ),
                ),
                error: (e, _) => SafiClayContainer(
                  child: Text(AppLocalizations.localizeSystemMessage(
                      'Could not load security audit logs: $e')),
                ),
                data: (logs) {
                  if (logs.isEmpty) {
                    return SafiClayContainer(
                      radius: 22,
                      padding: const EdgeInsets.all(18),
                      child: Row(
                        children: [
                          Icon(Icons.devices_rounded, color: AppColors.primary),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              AppLocalizations.tr('This device session is active and protected. Login history with device model, IP address & country appears here automatically.'),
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
                              final deviceIcon = log.isDesktop
                                  ? Icons.laptop_mac_rounded
                                  : (log.isTablet
                                      ? Icons.tablet_mac_rounded
                                      : Icons.smartphone_rounded);
                              final activityTime =
                                  log.lastSeenAt?.isNotEmpty == true
                                      ? log.lastSeenAt!
                                      : log.createdAt;
                              return ListTile(
                                leading: Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: AppColors.secondarySurface,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: AppColors.primary
                                          .withValues(alpha: 0.16),
                                    ),
                                  ),
                                  child: Icon(
                                    deviceIcon,
                                    size: 20,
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
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 3),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          if (log.countryCode != null &&
                                              log.countryCode!
                                                  .isNotEmpty) ...[
                                            CircularCountryFlag(
                                              isoCode: log.countryCode!,
                                              size: 14,
                                            ),
                                            const SizedBox(width: 6),
                                          ],
                                          Expanded(
                                            child: Text(
                                              [
                                                if (loc.isNotEmpty) loc,
                                                if (log.ipAddress?.isNotEmpty ==
                                                    true)
                                                  'IP ${log.ipAddress}',
                                              ].join(' • '),
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                color: AppColors.primaryDark,
                                                fontWeight: FontWeight.w600,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${log.eventType.replaceAll('_', ' ')} • ${AppFormatters.shortDate(activityTime)}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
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

/// Dedicated Passkeys Management Screen (Web + Android + iOS, Max 3, 1 Per Device)
class PasskeysScreen extends StatefulWidget {
  const PasskeysScreen({super.key});

  @override
  State<PasskeysScreen> createState() => _PasskeysScreenState();
}

class _PasskeysScreenState extends State<PasskeysScreen> {
  List<Passkey> _keys = const [];
  String _deviceTag = '';
  String _deviceLabel = '';
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _deviceTag = await WebPasskeyService.currentDeviceTag();
      final fullLabel = await WebPasskeyService.currentDeviceFriendlyName();
      _deviceLabel = _cleanFriendlyName(fullLabel);
      final list = WebPasskeyService.supported
          ? await WebPasskeyService.listPasskeys()
          : const <Passkey>[];
      if (mounted) {
        setState(() {
          _keys = list;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = AppException.readable(e);
        });
      }
    }
  }

  bool get _hasPasskeyOnThisDevice =>
      _deviceTag.isNotEmpty &&
      _keys.any((k) => (k.friendlyName ?? '').contains('[$_deviceTag]'));

  bool get _canAddPasskey =>
      WebPasskeyService.supported &&
      !_busy &&
      _keys.length < WebPasskeyService.maxPasskeysPerAccount &&
      !_hasPasskeyOnThisDevice;

  Future<void> _addPasskey() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await WebPasskeyService.register();
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.success,
            content: Text(AppLocalizations.tr('Passkey registered successfully.')),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        String msg;
        if (e is StateError) {
          msg = e.message;
        } else if (e is PlatformException) {
          msg = e.message ?? e.code;
        } else {
          msg = AppException.readable(e);
        }
        setState(() => _error = msg);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deletePasskey(Passkey key) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(AppLocalizations.tr('Remove passkey?')),
        content: Text(AppLocalizations.tr(
            'This passkey will no longer unlock or sign in to SafiPay.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppLocalizations.tr('Cancel')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(AppLocalizations.tr('Remove')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await WebPasskeyService.deletePasskey(key.id);
      await _load();
    } catch (e) {
      if (mounted) setState(() => _error = AppException.readable(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _cleanFriendlyName(String? raw) {
    final name = (raw ?? AppLocalizations.tr('Passkey')).trim();
    return name.replaceAll(RegExp(r'\s*\[[A-Za-z0-9]+\]$'), '');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(leading: const SafiBackButton(), title: Text(AppLocalizations.tr('Passkeys (WebAuthn)'))),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 100),
          children: [
            SafiClayContainer(
              radius: 24,
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          gradient: AppColors.primaryGradient,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Icon(Icons.key_rounded,
                            color: AppColors.onPrimary, size: 24),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppLocalizations.tr('Passkey Security'),
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${_keys.length} / ${WebPasskeyService.maxPasskeysPerAccount} ${AppLocalizations.tr('Passkeys Active')}',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      SafiStatusBadge(
                        label: AppLocalizations.tr('Max 3 Passkeys'),
                        textColor: AppColors.primaryDark,
                        bgColor: AppColors.secondarySurface,
                      ),
                      SafiStatusBadge(
                        label: AppLocalizations.tr('1 Active Per Device'),
                        textColor: AppColors.primaryDark,
                        bgColor: AppColors.secondarySurface,
                      ),
                      if (_deviceLabel.isNotEmpty)
                        SafiStatusBadge(
                          label: _deviceLabel,
                          textColor: AppColors.textSecondary,
                          bgColor: AppColors.background,
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SafiClayButton(
                    label: AppLocalizations.tr('Add passkey'),
                    icon: Icons.add_circle_outline_rounded,
                    isLoading: _busy,
                    onPressed: _canAddPasskey ? _addPasskey : null,
                  ),
                  if (_hasPasskeyOnThisDevice) ...[
                    const SizedBox(height: 10),
                    Text(
                      AppLocalizations.tr(
                          'This device already has an active passkey. Only 1 passkey per device is allowed.'),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ] else if (_keys.length >=
                      WebPasskeyService.maxPasskeysPerAccount) ...[
                    const SizedBox(height: 10),
                    Text(
                      AppLocalizations.tr(
                          'Maximum 3 passkeys allowed per account. Remove an existing passkey first.'),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.warning,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              SafiErrorBanner(message: _error!),
            ],
            const SizedBox(height: 20),
            const _SectionHeader('REGISTERED PASSKEYS'),
            if (_loading)
              SafiClayContainer(
                radius: 22,
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
              )
            else if (_keys.isEmpty)
              SafiClayContainer(
                radius: 22,
                padding: const EdgeInsets.all(22),
                child: Text(
                  AppLocalizations.tr(
                      'No passkeys registered yet. Add a passkey for instant, phishing-resistant sign-in.'),
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                    height: 1.5,
                  ),
                ),
              )
            else
              SafiClayContainer(
                radius: 22,
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  children: [
                    for (var i = 0; i < _keys.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      Builder(builder: (context) {
                        final key = _keys[i];
                        final isThisDevice = _deviceTag.isNotEmpty &&
                            (key.friendlyName ?? '').contains('[$_deviceTag]');
                        return ListTile(
                          leading: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AppColors.secondarySurface,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.verified_user_rounded,
                              color: AppColors.primaryDark,
                              size: 20,
                            ),
                          ),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _cleanFriendlyName(key.friendlyName),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              if (isThisDevice)
                                SafiStatusBadge(
                                  label: AppLocalizations.tr('THIS DEVICE'),
                                  textColor: AppColors.success,
                                  bgColor: AppColors.successSoft,
                                ),
                            ],
                          ),
                          subtitle: Text(
                            '${AppLocalizations.tr('Added')} ${AppFormatters.dateOnly(key.createdAt.toIso8601String())}',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          trailing: IconButton(
                            tooltip: AppLocalizations.tr('Remove passkey'),
                            icon: Icon(Icons.delete_outline_rounded,
                                color: AppColors.error),
                            onPressed: _busy ? null : () => _deletePasskey(key),
                          ),
                        );
                      }),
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

/// Screen 68: Language Settings (Claymorphic with Circular SVG Country Flags)
class LanguageSettingsScreen extends ConsumerStatefulWidget {
  const LanguageSettingsScreen({super.key});

  @override
  ConsumerState<LanguageSettingsScreen> createState() =>
      _LanguageSettingsScreenState();
}

class _LanguageSettingsScreenState
    extends ConsumerState<LanguageSettingsScreen> {
  static const _languages = <Map<String, dynamic>>[
    {
      'code': 'en',
      'iso': 'US',
      'title': 'English',
      'subtitle': 'Active application interface language',
      'live': true,
    },
    {
      'code': 'fa',
      'iso': 'AF',
      'title': 'Dari / Persian (دری / فارسی)',
      'subtitle': 'Coming soon',
      'live': false,
    },
    {
      'code': 'ps',
      'iso': 'AF',
      'title': 'Pashto (پښتو)',
      'subtitle': 'Coming soon',
      'live': false,
    },
    {
      'code': 'ar',
      'iso': 'SA',
      'title': 'Arabic (العربية)',
      'subtitle': 'Coming soon',
      'live': false,
    },
    {
      'code': 'de',
      'iso': 'DE',
      'title': 'German (Deutsch)',
      'subtitle': 'Coming soon',
      'live': false,
    },
    {
      'code': 'fr',
      'iso': 'FR',
      'title': 'French (Français)',
      'subtitle': 'Coming soon',
      'live': false,
    },
    {
      'code': 'tr',
      'iso': 'TR',
      'title': 'Turkish (Türkçe)',
      'subtitle': 'Coming soon',
      'live': false,
    },
    {
      'code': 'ru',
      'iso': 'RU',
      'title': 'Russian (Русский)',
      'subtitle': 'Coming soon',
      'live': false,
    },
  ];

  Future<void> _selectLanguage(
    String code,
    String title,
    bool isLive,
  ) async {
    if (!isLive) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(
              '$title is coming soon. Only English is currently active.',
            ),
          ),
        );
      return;
    }
    await ref.read(localeProvider.notifier).setLocale(code);
    try {
      await SupabaseService().updateProfile({'preferred_language': code});
    } catch (_) {}
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: context.safiColors.success,
        content: Text(
          AppLocalizations.localizeSystemMessage('Language set to $title'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    final selectedCode = ref.watch(localeProvider);
    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(leading: const SafiBackButton(), title: Text(context.tr('Language'))),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
          children: [
            SafiClayContainer(
              radius: 24,
              padding: const EdgeInsets.all(16),
              color: c.secondarySurface,
              child: Row(
                children: [
                  CircularCountryFlag(
                    isoCode: selectedCode == 'en' ? 'US' : 'AF',
                    size: 32,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      AppLocalizations.languageDisplayName,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: c.primaryContrast,
                        fontWeight: FontWeight.w700,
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
                    if (i > 0) Divider(height: 1, color: c.divider),
                    Builder(
                      builder: (_) {
                        final lang = _languages[i];
                        final code = lang['code'] as String;
                        final iso = lang['iso'] as String;
                        final title = lang['title'] as String;
                        final isLive = lang['live'] as bool;
                        final selected = isLive && selectedCode == code;
                        return Opacity(
                          opacity: isLive ? 1.0 : 0.62,
                          child: ListTile(
                            onTap: () => _selectLanguage(code, title, isLive),
                            leading: CircularCountryFlag(isoCode: iso, size: 34),
                            title: Text(
                              context.tr(title),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                color: c.textPrimary,
                              ),
                            ),
                            subtitle: Text(
                              context.tr(lang['subtitle'] as String),
                              style: TextStyle(
                                fontSize: 11.5,
                                color: c.textSecondary,
                              ),
                            ),
                            trailing: isLive
                                ? (selected
                                    ? Icon(
                                        Icons.check_circle_rounded,
                                        color: c.primary,
                                      )
                                    : Icon(
                                        Icons.radio_button_unchecked_rounded,
                                        color: c.textMuted,
                                      ))
                                : Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: c.secondarySurface,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: c.border,
                                        width: 0.8,
                                      ),
                                    ),
                                    child: Text(
                                      'Soon',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: c.textSecondary,
                                      ),
                                    ),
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

/// Screen 69: Essential security and transaction notices stay enabled.
class NotificationSettingsScreen extends StatelessWidget {
  const NotificationSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const rowStyle = TextStyle(fontWeight: FontWeight.w700, fontSize: 14);
    const detailStyle = TextStyle(fontSize: 12);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(leading: const SafiBackButton(), title: Text(AppLocalizations.tr('Notification Settings'))),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
          children: [
            Text(
              AppLocalizations.tr('SafiPay sends important security, identity, account and money movement updates. Push alerts require permission on your phone; email alerts go to your account email.'),
              style: TextStyle(color: AppColors.textSecondary, height: 1.4),
            ),
            const SizedBox(height: 18),
            const _SectionHeader('DELIVERY CHANNELS'),
            SafiClayContainer(
              radius: 24,
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  ListTile(
                    leading: Icon(Icons.notifications_active_outlined,
                        color: AppColors.primary),
                    title: Text(AppLocalizations.tr('Push Notifications'), style: rowStyle),
                    subtitle: Text(
                        AppLocalizations.tr('To registered phones when device permission is on'),
                        style: detailStyle),
                    trailing: Text(AppLocalizations.tr('Required')),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: Icon(Icons.mark_email_unread_outlined,
                        color: AppColors.primary),
                    title: Text(AppLocalizations.tr('Email Receipts & Security Alerts'),
                        style: rowStyle),
                    subtitle: Text(AppLocalizations.tr('Sent from SafiPay to your account email'),
                        style: detailStyle),
                    trailing: Text(AppLocalizations.tr('Required')),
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
                  ListTile(
                      title:
                          Text(AppLocalizations.tr('Transactions & card payments'), style: rowStyle),
                      trailing: Text(AppLocalizations.tr('On'))),
                  Divider(height: 1),
                  ListTile(
                      title: Text(AppLocalizations.tr('Deposits, withdrawals & transfers'),
                          style: rowStyle),
                      trailing: Text(AppLocalizations.tr('On'))),
                  Divider(height: 1),
                  ListTile(
                      title: Text(AppLocalizations.tr('Identity verification & documents'),
                          style: rowStyle),
                      trailing: Text(AppLocalizations.tr('On'))),
                  Divider(height: 1),
                  ListTile(
                      title: Text(AppLocalizations.tr('Account restrictions & security'),
                          style: rowStyle),
                      trailing: Text(AppLocalizations.tr('On'))),
                  Divider(height: 1),
                  ListTile(
                      title: Text(AppLocalizations.tr('Support messages & ticket updates'),
                          style: rowStyle),
                      trailing: Text(AppLocalizations.tr('On'))),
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
          SnackBar(
              content: Text(AppLocalizations.localizeSystemMessage(
                  'Failed to update privacy settings: $e'))),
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
        SnackBar(
          backgroundColor: AppColors.success,
          content: Text(
            AppLocalizations.tr('Personal data archive request recorded for compliance processing.'),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(AppLocalizations.localizeSystemMessage(
                'Request failed: ${AppException.readable(e)}'))),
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
      appBar: AppBar(leading: const SafiBackButton(), 
        title: Text(AppLocalizations.tr('Privacy Settings')),
        actions: [
          if (_saving)
            Padding(
              padding: EdgeInsetsDirectional.only(end: 16),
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
            ? Center(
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
                          title: Text(AppLocalizations.tr('Discoverable by @SafiTag'),
                              style: TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 14)),
                          subtitle: Text(
                              AppLocalizations.tr('Allow contacts to find you via your handle'),
                              style: TextStyle(fontSize: 12)),
                          activeThumbColor: AppColors.primary,
                          value: s.searchableByTag,
                          onChanged: (v) =>
                              _update(s.copyWith(searchableByTag: v)),
                        ),
                        const Divider(height: 1),
                        SwitchListTile(
                          title: Text(AppLocalizations.tr('Discoverable by Email'),
                              style: TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 14)),
                          activeThumbColor: AppColors.primary,
                          value: s.searchableByEmail,
                          onChanged: (v) =>
                              _update(s.copyWith(searchableByEmail: v)),
                        ),
                        const Divider(height: 1),
                        SwitchListTile(
                          title: Text(AppLocalizations.tr('Discoverable by Phone Number'),
                              style: TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 14)),
                          activeThumbColor: AppColors.primary,
                          value: s.searchableByPhone,
                          onChanged: (v) =>
                              _update(s.copyWith(searchableByPhone: v)),
                        ),
                        const Divider(height: 1),
                        SwitchListTile(
                          title: Text(AppLocalizations.tr('Show Profile Photo in Transfers'),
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
                          title: Text(
                              AppLocalizations.tr('Mask Dollar Amounts in Notifications'),
                              style: TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 14)),
                          subtitle: Text(
                              AppLocalizations.tr('Hide exact USD figures on lock-screen previews'),
                              style: TextStyle(fontSize: 12)),
                          activeThumbColor: AppColors.primary,
                          value: s.hideAmountsInNotifications,
                          onChanged: (v) => _update(
                              s.copyWith(hideAmountsInNotifications: v)),
                        ),
                        const Divider(height: 1),
                        SwitchListTile(
                          title: Text(AppLocalizations.tr('Diagnostic Crash Telemetry'),
                              style: TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 14)),
                          subtitle: Text(
                              AppLocalizations.tr('Share anonymized stability diagnostics'),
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
                        Text(
                          AppLocalizations.tr('Download Your SafiPay Archive'),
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
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        SafiClayButton(
                          label: AppLocalizations.tr('Request Personal Data Export'),
                          icon: Icons.download_for_offline_outlined,
                          isSecondary: true,
                          isLoading: _exporting,
                          onPressed: _requestExport,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  SafiClayContainer(
                    radius: 24,
                    color: AppColors.errorSoft,
                    padding: const EdgeInsets.all(18),
                    onTap: () => context.push('/profile/delete-account'),
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: AppColors.error.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Icon(Icons.delete_forever_rounded, color: AppColors.error),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppLocalizations.tr('Delete Account'),
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  color: AppColors.error,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                AppLocalizations.tr(
                                  'Permanently close your SafiPay account and request deletion of your personal information.',
                                ),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right_rounded, color: AppColors.error),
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
        decoration: BoxDecoration(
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
                  style: TextStyle(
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
      appBar: AppBar(leading: const SafiBackButton(), title: Text(AppLocalizations.tr('Legal & Compliance'))),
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
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppLocalizations.tr('SAFI INTERNATIONAL CAPITAL LTD'),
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
                  Text(
                    AppLocalizations.tr('SafiPay operates under strict KYC/AML identity verification, encrypted vault storage, and regulated virtual card issuing program rules.'),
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
                    title: AppLocalizations.tr('Terms & Conditions'),
                    subtitle: AppLocalizations.tr('Platform usage, wallet custody & eligibility'),
                    onTap: () => _openDocument(
                      context,
                      title: AppLocalizations.tr('Terms & Conditions'),
                      body:
                          '1. Operator & Eligibility\nSafiPay is operated by SAFI INTERNATIONAL CAPITAL LTD. You must be at least 18 years old, complete identity verification (KYC), and reside in an eligible jurisdiction.\n\n'
                          '2. Account & Security\nYou are responsible for safeguarding your password, 6-digit security PIN, and registered passkeys (maximum 3 passkeys, 1 active passkey per device). Never share OTP codes or 3DS approvals.\n\n'
                          '3. Virtual Visa Cards & Wallets\nVirtual Visa cards are issued for lawful global commerce. You agree to maintain qualifying card activity (\$${settings.inactivityMinVolumeUsd.toStringAsFixed(0)} per ${settings.inactivityMaxDays} days) and avoid prohibited merchant categories or repeated declined attempts.\n\n'
                          '4. Compliance & Suspension\nSafiPay reserves the right to restrict or review transactions that trigger AML, sanctions, fraud, or chargeback rules.',
                    ),
                  ),
                  const Divider(height: 1),
                  _SettingsTile(
                    icon: Icons.privacy_tip_outlined,
                    title: AppLocalizations.tr('Privacy & Vault Policy'),
                    subtitle: AppLocalizations.tr('Cloudflare R2 encrypted storage & GDPR rights'),
                    onTap: () => _openDocument(
                      context,
                      title: AppLocalizations.tr('Privacy & Data Protection'),
                      body:
                          '1. Encrypted Document Storage\nIdentity documents, live selfies, and residential address proofs are encrypted in transit via TLS 1.3 and stored in an access-controlled Cloudflare R2 Private Vault.\n\n'
                          '2. Sensitive Card Data\nFull card PAN and CVV numbers are never persisted in SafiPay databases and are retrieved transiently only after biometric, passkey, or PIN authentication.\n\n'
                          '3. Device & Fraud Telemetry\nWe record IP address, country, and device metadata solely to protect your account against unauthorized sign-ins and comply with financial regulations.',
                    ),
                  ),
                  const Divider(height: 1),
                  _SettingsTile(
                    icon: Icons.credit_card_outlined,
                    title: AppLocalizations.tr('Virtual Cardholder Agreement'),
                    subtitle:
                        '60-day / \$200 activity & decline rate protection',
                    onTap: () => _openDocument(
                      context,
                      title: AppLocalizations.tr('Virtual Visa Cardholder Terms'),
                      body:
                          '1. Minimum Activity Requirement\nIssued Virtual Visa Cards require at least \$${settings.inactivityMinVolumeUsd.toStringAsFixed(2)} in qualifying cumulative activity over ${settings.inactivityMaxDays} consecutive days.\n\n'
                          '2. Automated Notifications & Closure\nAutomated reminders are sent on Day 45 and Day 55. Cards below threshold on Day 60 are automatically closed after unloading any remaining balance back to your SafiPay USD wallet.\n\n'
                          '3. Card Funding & 3D Secure\nCard top-ups, direct on-chain deposits (Polygon, BNB Chain, Base, Solana, Tron, Stellar), and 3DS challenges are settled in USD.',
                    ),
                  ),
                  const Divider(height: 1),
                  _SettingsTile(
                    icon: Icons.gavel_rounded,
                    title: AppLocalizations.tr('Risk & Compliance Disclosures'),
                    subtitle: AppLocalizations.tr('Supported rails, digital assets & dispute rules'),
                    onTap: () => _openDocument(
                      context,
                      title: AppLocalizations.tr('Risk Disclosures'),
                      body:
                          '1. On-Chain Transfers\nUSDT and USDC deposits must strictly match the selected blockchain network. Funds sent on unsupported networks or below minimum deposit thresholds cannot be recovered.\n\n'
                          '2. Fees & Settlement\nCard/Wallet top-ups (Apple Pay, Google Pay, PayPal, Bank Card) carry a 6.00% combined fee (3% processing + 3% platform). Crypto deposits carry ${settings.cryptoTopupFeePercent.toStringAsFixed(2)}% and Visa Direct carries ${settings.visaDirectFeePercent.toStringAsFixed(2)}%.\n\n'
                          '3. Locked Identity Fields\nVerified legal name and residential address are locked post-KYC and can only be updated via formal Admin review.',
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
            style: TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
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
  final List<TextEditingController> _reauthOtpCtrls =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _reauthOtpNodes = List.generate(6, (_) => FocusNode());

  bool _reauthSent = false;
  bool _loading = false;
  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  String? _error;
  SafiOtpStatus _reauthOtpStatus = SafiOtpStatus.neutral;

  String get _reauthCode =>
      _reauthOtpCtrls.map((c) => c.text.trim()).join();

  int get _strengthScore {
    final p = _newPassCtrl.text;
    var score = 0;
    if (p.length >= 8) score++;
    if (RegExp(r'[A-Z]').hasMatch(p) && RegExp(r'[a-z]').hasMatch(p)) score++;
    if (RegExp(r'[0-9]').hasMatch(p)) score++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(p)) score++;
    return score;
  }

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
        SnackBar(
          content: Text(AppLocalizations.tr('6-digit reauthentication code sent to your email.')),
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

      final nonce = _reauthCode;
      await client.auth.updateUser(
        UserAttributes(
          password: _newPassCtrl.text,
          nonce: nonce.isNotEmpty ? nonce : null,
        ),
      );

      if (!mounted) return;
      if (nonce.isNotEmpty) {
        setState(() => _reauthOtpStatus = SafiOtpStatus.valid);
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.tr('Password updated successfully!')),
          backgroundColor: AppColors.success,
        ),
      );
      context.pop();
    } catch (e) {
      setState(() {
        if (_reauthCode.isNotEmpty) {
          _reauthOtpStatus = SafiOtpStatus.invalid;
        }
        _error = AppException.readable(e);
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _currentPassCtrl.dispose();
    _newPassCtrl.dispose();
    _confirmPassCtrl.dispose();
    for (final c in _reauthOtpCtrls) {
      c.dispose();
    }
    for (final n in _reauthOtpNodes) {
      n.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = _newPassCtrl.text;
    final hasLen = p.length >= 8;
    final hasCase = RegExp(r'[A-Z]').hasMatch(p) && RegExp(r'[a-z]').hasMatch(p);
    final hasDigit = RegExp(r'[0-9]').hasMatch(p);
    final hasSymbol = RegExp(r'[^A-Za-z0-9]').hasMatch(p);
    final score = _strengthScore;
    final strengthColor = score <= 1
        ? AppColors.error
        : (score <= 3 ? AppColors.warning : AppColors.success);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(leading: const SafiBackButton(), title: Text(AppLocalizations.tr('Change Password'))),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 120),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SafiClayContainer(
                  radius: 24,
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          gradient: AppColors.primaryGradient,
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Icon(Icons.shield_rounded,
                            color: AppColors.onPrimary, size: 24),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppLocalizations.tr('Account Password Protection'),
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              AppLocalizations.tr(
                                  'Requires current password & 6-digit OTP'),
                              style: TextStyle(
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
                const SizedBox(height: 16),
                if (_error != null) ...[
                  SafiErrorBanner(message: _error!),
                  const SizedBox(height: 16),
                ],
                SafiClayContainer(
                  radius: 24,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        controller: _currentPassCtrl,
                        obscureText: _obscureCurrent,
                        validator: (v) => AppValidators.requiredField(v,
                            label: AppLocalizations.tr('Current password')),
                        decoration: InputDecoration(
                          labelText: AppLocalizations.tr('Current Password'),
                          prefixIcon:
                              const Icon(Icons.lock_outline_rounded, size: 20),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscureCurrent
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              size: 19,
                            ),
                            onPressed: () => setState(
                                () => _obscureCurrent = !_obscureCurrent),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _newPassCtrl,
                        obscureText: _obscureNew,
                        onChanged: (_) => setState(() {}),
                        validator: AppValidators.password,
                        decoration: InputDecoration(
                          labelText: AppLocalizations.tr('New Password'),
                          prefixIcon:
                              const Icon(Icons.lock_reset_rounded, size: 20),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscureNew
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              size: 19,
                            ),
                            onPressed: () =>
                                setState(() => _obscureNew = !_obscureNew),
                          ),
                        ),
                      ),
                      if (p.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(
                            value: (score / 4).clamp(0.15, 1.0),
                            minHeight: 6,
                            backgroundColor: AppColors.border.withValues(alpha: 0.4),
                            color: strengthColor,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            _PasswordRulePill(
                                label: '8+ chars', met: hasLen),
                            _PasswordRulePill(
                                label: 'A-Z & a-z', met: hasCase),
                            _PasswordRulePill(
                                label: '0-9', met: hasDigit),
                            _PasswordRulePill(
                                label: '@#\$!', met: hasSymbol),
                          ],
                        ),
                      ],
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _confirmPassCtrl,
                        obscureText: _obscureConfirm,
                        decoration: InputDecoration(
                          labelText: AppLocalizations.tr('Confirm New Password'),
                          prefixIcon:
                              const Icon(Icons.lock_outline_rounded, size: 20),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscureConfirm
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              size: 19,
                            ),
                            onPressed: () => setState(
                                () => _obscureConfirm = !_obscureConfirm),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            AppLocalizations.tr('6-Digit Reauth Code (if required)'),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          TextButton(
                            onPressed: _loading ? null : _sendReauthCode,
                            child: Text(AppLocalizations.tr(
                                _reauthSent ? 'Resend Code' : 'Send Code')),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SafiOtpCodeInput(
                        controllers: _reauthOtpCtrls,
                        focusNodes: _reauthOtpNodes,
                        status: _reauthOtpStatus,
                        enabled: !_loading,
                        onChanged: (_) {
                          if (_reauthOtpStatus != SafiOtpStatus.neutral ||
                              _error != null) {
                            setState(() {
                              _reauthOtpStatus = SafiOtpStatus.neutral;
                              _error = null;
                            });
                          }
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                SafiClayButton(
                  label: AppLocalizations.tr('Update Password'),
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

class _PasswordRulePill extends StatelessWidget {
  final String label;
  final bool met;
  const _PasswordRulePill({required this.label, required this.met});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: met ? AppColors.successSoft : AppColors.background,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: met ? AppColors.success.withValues(alpha: 0.4) : AppColors.border,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            met ? Icons.check_circle_rounded : Icons.circle_outlined,
            size: 13,
            color: met ? AppColors.success : AppColors.textMuted,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: met ? AppColors.success : AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Login Activity & Logged-In Devices Screen (User + Admin Synced Audit + Other-Device Logout)
class LoginActivityScreen extends ConsumerStatefulWidget {
  const LoginActivityScreen({super.key});

  @override
  ConsumerState<LoginActivityScreen> createState() =>
      _LoginActivityScreenState();
}

class _LoginActivityScreenState extends ConsumerState<LoginActivityScreen> {
  int _selectedTab = 0; // 0 = Active Devices, 1 = Logged Out & History
  bool _isRevokingOthers = false;

  Future<void> _logoutCurrentDevice(BuildContext context, WidgetRef ref) async {
    AppSecurity.lockSession();
    await SupabaseService().recordSecurityEvent(eventType: 'MANUAL_LOGOUT');
    await SupabaseService().signOutCurrentDevice();
    refreshAllFinancialData(ref);
    if (context.mounted) context.go('/welcome');
  }

  Future<void> _logoutOtherDevices(BuildContext context, WidgetRef ref) async {
    if (_isRevokingOthers) return;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(AppLocalizations.tr('Log Out Other Devices?')),
        content: Text(
          AppLocalizations.tr('This will immediately sign out all other phones and browsers. Your current device will remain signed in.'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppLocalizations.tr('Cancel')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(AppLocalizations.tr('Log Out Other Devices')),
          ),
        ],
      ),
    );
    if (yes != true) return;
    setState(() => _isRevokingOthers = true);
    try {
      await SupabaseService().signOutOtherDevices();
      ref.invalidate(securityAuditLogsProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.success,
            content: Text(
              AppLocalizations.tr('All other devices have been logged out. This device remains active.'),
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text(AppException.readable(e)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isRevokingOthers = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final devAsync = ref.watch(deviceNetworkInfoProvider);
    final logsAsync = ref.watch(securityAuditLogsProvider);
    final currentDev = devAsync.valueOrNull;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(leading: const SafiBackButton(), title: Text(AppLocalizations.tr('Login Activity'))),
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
                loading: () => SafiClayContainer(
                  child: Row(
                    children: [
                      CircularProgressIndicator(color: AppColors.primary),
                      SizedBox(width: 14),
                      Flexible(child: Text(AppLocalizations.tr('Scanning active device & IP location...'))),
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
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: AppColors.secondarySurface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: AppColors.primary.withValues(alpha: 0.18),
                              ),
                            ),
                            child: Icon(
                              dev.deviceCategory == 'desktop'
                                  ? Icons.laptop_mac_rounded
                                  : (dev.deviceCategory == 'tablet'
                                      ? Icons.tablet_mac_rounded
                                      : Icons.smartphone_rounded),
                              color: AppColors.primaryDark,
                              size: 22,
                            ),
                          ),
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
                                const SizedBox(height: 3),
                                Row(
                                  children: [
                                    if (dev.countryCode.isNotEmpty) ...[
                                      CircularCountryFlag(
                                        isoCode: dev.countryCode,
                                        size: 15,
                                      ),
                                      const SizedBox(width: 6),
                                    ],
                                    Expanded(
                                      child: Text(
                                        '${dev.locationSummary} • IP ${dev.ipAddress}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: AppColors.primary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          SafiStatusBadge(
                            label: AppLocalizations.tr('ACTIVE NOW'),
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
                              label: AppLocalizations.tr('Log Out Device'),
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
              logsAsync.when(
                loading: () => Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: CircularProgressIndicator(color: AppColors.primary),
                  ),
                ),
                error: (e, _) => SafiClayContainer(
                  child: Text('Unable to load login timeline: $e'),
                ),
                data: (logs) {
                  const logoutEvents = {
                    'MANUAL_LOGOUT',
                    'LOGOUT_OTHER_DEVICES',
                    'LOGOUT_ALL_DEVICES',
                  };
                  const sessionEvents = {
                    'PASSWORD_LOGIN',
                    'EMAIL_OTP_LOGIN',
                    'PASSKEY_LOGIN',
                    'LOGIN',
                    'SESSION_ACTIVE',
                    'BIOMETRIC_UNLOCK',
                    'PIN_UNLOCK',
                    'PASSKEY_UNLOCK',
                  };

                  DateTime? parseTs(String raw) => DateTime.tryParse(raw);

                  DateTime? latestRevokeOthersAt;
                  for (final log in logs) {
                    final ev = log.eventType.toUpperCase();
                    if (ev == 'LOGOUT_OTHER_DEVICES' ||
                        ev == 'LOGOUT_ALL_DEVICES') {
                      final ts = parseTs(log.createdAt);
                      if (ts != null &&
                          (latestRevokeOthersAt == null ||
                              ts.isAfter(latestRevokeOthersAt))) {
                        latestRevokeOthersAt = ts;
                      }
                    }
                  }

                  final activeDevices = <SecurityAuditLogModel>[];
                  final historyLogs = <SecurityAuditLogModel>[];
                  final seenDeviceKeys = <String>{};

                  for (final log in logs) {
                    final ev = log.eventType.toUpperCase();
                    final devKey = (log.deviceId?.isNotEmpty == true
                            ? log.deviceId!
                            : (log.deviceName ?? log.deviceModel ?? log.id))
                        .toLowerCase();
                    final isCurrentDevice = currentDev != null &&
                        ((currentDev.deviceId.isNotEmpty &&
                                log.deviceId == currentDev.deviceId) ||
                            (log.deviceName == currentDev.displayDevice));

                    if (!seenDeviceKeys.contains(devKey) &&
                        (sessionEvents.contains(ev) ||
                            logoutEvents.contains(ev))) {
                      seenDeviceKeys.add(devKey);
                      final ts = parseTs(log.lastSeenAt ?? log.createdAt);
                      final revokedByOtherLogout = !isCurrentDevice &&
                          latestRevokeOthersAt != null &&
                          ts != null &&
                          ts.isBefore(latestRevokeOthersAt);

                      if (sessionEvents.contains(ev) && !revokedByOtherLogout) {
                        activeDevices.add(log);
                      } else {
                        historyLogs.add(log);
                      }
                    } else {
                      historyLogs.add(log);
                    }
                  }

                  final displayed =
                      _selectedTab == 0 ? activeDevices : historyLogs;

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Two-tab segmented switcher: Active Devices vs Logged Out & History
                      SafiClayContainer(
                        radius: 20,
                        padding: const EdgeInsets.all(5),
                        child: Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                onTap: () => setState(() => _selectedTab = 0),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 11, horizontal: 10),
                                  decoration: BoxDecoration(
                                    gradient: _selectedTab == 0
                                        ? AppColors.primaryGradient
                                        : null,
                                    borderRadius: BorderRadius.circular(15),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.devices_rounded,
                                        size: 16,
                                        color: _selectedTab == 0
                                            ? AppColors.onPrimary
                                            : AppColors.textSecondary,
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          '${AppLocalizations.tr('Active Devices')} (${activeDevices.length})',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                            color: _selectedTab == 0
                                                ? AppColors.onPrimary
                                                : AppColors.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: GestureDetector(
                                onTap: () => setState(() => _selectedTab = 1),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 11, horizontal: 10),
                                  decoration: BoxDecoration(
                                    gradient: _selectedTab == 1
                                        ? AppColors.primaryGradient
                                        : null,
                                    borderRadius: BorderRadius.circular(15),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.history_rounded,
                                        size: 16,
                                        color: _selectedTab == 1
                                            ? AppColors.onPrimary
                                            : AppColors.textSecondary,
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          '${AppLocalizations.tr('Logged Out & History')} (${historyLogs.length})',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                            color: _selectedTab == 1
                                                ? AppColors.onPrimary
                                                : AppColors.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (displayed.isEmpty)
                        SafiClayContainer(
                          radius: 22,
                          padding: const EdgeInsets.all(20),
                          child: Row(
                            children: [
                              Icon(
                                _selectedTab == 0
                                    ? Icons.verified_user_rounded
                                    : Icons.history_toggle_off_rounded,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  _selectedTab == 0
                                      ? AppLocalizations.tr('Only your current device is actively signed in.')
                                      : AppLocalizations.tr('No logged-out devices or past security events recorded yet.'),
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.textSecondary,
                                    height: 1.45,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        ...displayed.map((log) {
                          final loc = [
                            if (log.city?.isNotEmpty == true) log.city,
                            if (log.countryName?.isNotEmpty == true)
                              log.countryName,
                          ].join(', ');
                          final deviceIcon = log.isDesktop
                              ? Icons.laptop_mac_rounded
                              : (log.isTablet
                                  ? Icons.tablet_mac_rounded
                                  : Icons.smartphone_rounded);
                          final activityTime =
                              log.lastSeenAt?.isNotEmpty == true
                                  ? log.lastSeenAt!
                                  : log.createdAt;
                          final ev = log.eventType.toUpperCase();
                          final isLogout = logoutEvents.contains(ev);
                          final isCurrent = currentDev != null &&
                              ((currentDev.deviceId.isNotEmpty &&
                                      log.deviceId == currentDev.deviceId) ||
                                  (log.deviceName == currentDev.displayDevice));
                          final badgeLabel = _selectedTab == 0
                              ? (isCurrent
                                  ? AppLocalizations.tr('THIS DEVICE')
                                  : AppLocalizations.tr('ACTIVE'))
                              : (isLogout
                                  ? AppLocalizations.tr('LOGGED OUT')
                                  : AppLocalizations.tr('HISTORY'));
                          final badgeFg = _selectedTab == 0
                              ? AppColors.success
                              : (isLogout
                                  ? AppColors.error
                                  : AppColors.primaryDark);
                          final badgeBg = _selectedTab == 0
                              ? AppColors.successSoft
                              : (isLogout
                                  ? AppColors.errorSoft
                                  : AppColors.secondarySurface);

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: SafiClayContainer(
                              radius: 22,
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                children: [
                                  Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      color: AppColors.secondarySurface,
                                      borderRadius: BorderRadius.circular(13),
                                      border: Border.all(
                                        color: AppColors.primary
                                            .withValues(alpha: 0.16),
                                      ),
                                    ),
                                    child: Icon(
                                      deviceIcon,
                                      color: AppColors.primaryDark,
                                      size: 21,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                '${log.deviceModel ?? log.deviceName ?? 'Mobile Device'}${log.osVersion != null ? ' • ${log.osVersion}' : ''}',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 13.5,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            SafiStatusBadge(
                                              label: badgeLabel,
                                              textColor: badgeFg,
                                              bgColor: badgeBg,
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            if (log.countryCode != null &&
                                                log.countryCode!
                                                    .isNotEmpty) ...[
                                              CircularCountryFlag(
                                                isoCode: log.countryCode!,
                                                size: 15,
                                              ),
                                              const SizedBox(width: 6),
                                            ],
                                            Expanded(
                                              child: Text(
                                                '${loc.isNotEmpty ? loc : 'Verified Location'}${log.ipAddress != null ? ' • IP ${log.ipAddress}' : ''}',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: AppColors.primaryDark,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${log.eventType.replaceAll('_', ' ')} • ${AppFormatters.shortDate(activityTime)}',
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
                            ),
                          );
                        }),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              SafiClayContainer(
                radius: 22,
                color: AppColors.errorSoft,
                padding: const EdgeInsets.symmetric(vertical: 16),
                onTap: () => _logoutOtherDevices(context, ref),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (_isRevokingOthers)
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.error,
                        ),
                      )
                    else
                      Icon(Icons.phonelink_erase_rounded,
                          color: AppColors.error, size: 20),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        AppLocalizations.tr('Log Out Other Devices'),
                        style: TextStyle(
                          color: AppColors.error,
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                        ),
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
  final List<TextEditingController> _otpCtrls =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _otpNodes = List.generate(6, (_) => FocusNode());
  bool _codeSent = false;
  bool _loading = false;
  String? _error;
  SafiOtpStatus _otpStatus = SafiOtpStatus.neutral;

  String get _otpCode => _otpCtrls.map((c) => c.text.trim()).join();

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
    if (_otpCode.length != 6) {
      setState(() {
        _otpStatus = SafiOtpStatus.invalid;
        _error = 'Enter the 6-digit verification code sent to your new email.';
      });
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
            token: _otpCode,
            type: OtpType.emailChange,
          );
      await SupabaseService().updateProfile({'email': newEmail});
      await SupabaseService().recordSecurityEvent(eventType: 'EMAIL_CHANGED');
      ref.invalidate(userProfileProvider);

      if (!mounted) return;
      setState(() => _otpStatus = SafiOtpStatus.valid);
      await Future.delayed(const Duration(milliseconds: 420));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.tr('Email address updated and verified!')),
          backgroundColor: AppColors.success,
        ),
      );
      context.pop();
    } catch (e) {
      setState(() {
        _otpStatus = SafiOtpStatus.invalid;
        _error = AppException.readable(e);
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _newEmailCtrl.dispose();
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
    final currentEmail = SupabaseService().currentUser?.email ?? '';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(leading: const SafiBackButton(), title: Text(AppLocalizations.tr('Change Email Address'))),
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
                        gradient: AppColors.primaryGradient,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: AppShadows.clayPrimaryButton,
                      ),
                      child: Icon(
                        Icons.mark_email_read_outlined,
                        color: AppColors.onPrimary,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppLocalizations.tr('Secure Email Migration'),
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
                            style: TextStyle(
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
                      Text(
                        AppLocalizations.tr('CURRENT VERIFIED EMAIL'),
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
                            Icon(Icons.verified_rounded,
                                size: 17, color: AppColors.success),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                currentEmail,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                  color: AppColors.primaryDark,
                                ),
                              ),
                            ),
                            Icon(Icons.lock_outline_rounded,
                                size: 15, color: AppColors.textMuted),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                    ],
                    Text(
                      AppLocalizations.tr('NEW EMAIL ADDRESS'),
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
                        color: AppColors.secondarySurface,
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
                      Text(
                        '6-DIGIT VERIFICATION CODE',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textMuted,
                          letterSpacing: 0.7,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SafiOtpCodeInput(
                        controllers: _otpCtrls,
                        focusNodes: _otpNodes,
                        status: _otpStatus,
                        enabled: !_loading,
                        onChanged: (_) {
                          if (_otpStatus != SafiOtpStatus.neutral ||
                              _error != null) {
                            setState(() {
                              _otpStatus = SafiOtpStatus.neutral;
                              _error = null;
                            });
                          }
                        },
                        onCompleted: (_) {
                          if (!_loading) _verifyNewEmailCode();
                        },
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
                                      _otpStatus = SafiOtpStatus.neutral;
                                      for (final c in _otpCtrls) {
                                        c.clear();
                                      }
                                    }),
                            child: Text(AppLocalizations.tr('Change Email')),
                          ),
                          TextButton(
                            onPressed: _loading ? null : _requestEmailChange,
                            child: Text(AppLocalizations.tr('Resend Code')),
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
