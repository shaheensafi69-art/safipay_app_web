// ==============================================================================
// SAFIPAY UNIFIED DESKTOP APP SHELL & RESPONSIVE LAYOUT SYSTEM
// File: lib/shared/widgets/desktop_app_shell.dart
// Ensures EVERY authenticated screen on Desktop (>= 900px) displays the
// persistent Emerald Claymorphic Sidebar, Top Utility Bar, and structured widths.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/localization/app_localizations.dart';
import '../../app/theme/app_theme.dart';
import '../../core/security/app_security.dart';
import '../services/app_providers.dart';

bool isDesktopAppViewport(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= 900;

class _SidebarNavItem {
  final String keyId;
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final String route;

  const _SidebarNavItem({
    required this.keyId,
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.route,
  });
}

class DesktopAppShell extends ConsumerWidget {
  final String currentPath;
  final Widget child;

  const DesktopAppShell({
    super.key,
    required this.currentPath,
    required this.child,
  });

  static const _primaryTabs = <_SidebarNavItem>[
    _SidebarNavItem(
      keyId: 'home',
      label: 'Home',
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
      route: '/home',
    ),
    _SidebarNavItem(
      keyId: 'cards',
      label: 'Cards',
      icon: Icons.credit_card_outlined,
      activeIcon: Icons.credit_card_rounded,
      route: '/cards',
    ),
    _SidebarNavItem(
      keyId: 'contacts',
      label: 'Contacts',
      icon: Icons.people_outline_rounded,
      activeIcon: Icons.people_rounded,
      route: '/contacts',
    ),
    _SidebarNavItem(
      keyId: 'activity',
      label: 'Activity',
      icon: Icons.receipt_long_outlined,
      activeIcon: Icons.receipt_long_rounded,
      route: '/activity',
    ),
    _SidebarNavItem(
      keyId: 'profile',
      label: 'Profile',
      icon: Icons.person_outline_rounded,
      activeIcon: Icons.person_rounded,
      route: '/profile',
    ),
  ];

  static const _bankingModules = <_SidebarNavItem>[
    _SidebarNavItem(
      keyId: 'wallet',
      label: 'Wallet Vault',
      icon: Icons.account_balance_wallet_outlined,
      activeIcon: Icons.account_balance_wallet_rounded,
      route: '/wallet',
    ),
    _SidebarNavItem(
      keyId: 'funding',
      label: 'Add Funds',
      icon: Icons.south_west_rounded,
      activeIcon: Icons.south_west_rounded,
      route: '/funding',
    ),
    _SidebarNavItem(
      keyId: 'transfers',
      label: 'Send & Pay',
      icon: Icons.north_east_rounded,
      activeIcon: Icons.north_east_rounded,
      route: '/transfers',
    ),
    _SidebarNavItem(
      keyId: 'receive',
      label: 'Receive & QR',
      icon: Icons.qr_code_2_rounded,
      activeIcon: Icons.qr_code_2_rounded,
      route: '/receive',
    ),
    _SidebarNavItem(
      keyId: 'kyc',
      label: 'KYC Verification',
      icon: Icons.verified_user_outlined,
      activeIcon: Icons.verified_user_rounded,
      route: '/kyc/introduction',
    ),
    _SidebarNavItem(
      keyId: 'support',
      label: 'Support Desk',
      icon: Icons.support_agent_outlined,
      activeIcon: Icons.support_agent_rounded,
      route: '/support',
    ),
  ];

  String _resolveActiveKey() {
    final p = currentPath;
    if (p.startsWith('/wallet')) return 'wallet';
    if (p.startsWith('/funding')) return 'funding';
    if (p.startsWith('/transfers') ||
        p.startsWith('/pay') ||
        p.startsWith('/visa-direct')) {
      return 'transfers';
    }
    if (p.startsWith('/receive')) return 'receive';
    if (p.startsWith('/kyc')) return 'kyc';
    if (p.startsWith('/support')) return 'support';
    if (p.startsWith('/cards')) return 'cards';
    if (p.startsWith('/contacts')) return 'contacts';
    if (p.startsWith('/transactions') ||
        p.startsWith('/activity') ||
        p.startsWith('/notifications')) {
      return 'activity';
    }
    if (p.startsWith('/profile') || p.startsWith('/security')) return 'profile';
    return 'home';
  }

  String _resolvePageTitle() {
    final p = currentPath;
    if (p == '/home') return 'Overview Dashboard';
    if (p == '/cards') return 'Virtual Visa Cards';
    if (p.startsWith('/cards/order')) return 'Order Virtual Visa';
    if (p.startsWith('/cards/')) return 'Card Management';
    if (p == '/contacts') return 'Family & Friends';
    if (p == '/activity' || p.startsWith('/transactions')) {
      return 'Activity & Ledger';
    }
    if (p.startsWith('/notifications')) return 'Notifications';
    if (p == '/profile') return 'Profile & Settings';
    if (p.startsWith('/profile/personal-information')) {
      return 'Personal Information';
    }
    if (p.startsWith('/profile/security')) return 'Security Center';
    if (p.startsWith('/profile/')) return 'Account Settings';
    if (p.startsWith('/security')) return 'PIN & Biometric Security';
    if (p.startsWith('/wallet')) return 'Crypto & USD Vault';
    if (p.startsWith('/funding')) return 'Deposit & Add Funds';
    if (p.startsWith('/transfers') || p.startsWith('/pay')) {
      return 'Send Money & Crypto';
    }
    if (p.startsWith('/receive')) return 'Receive & Request Money';
    if (p.startsWith('/visa-direct')) return 'Visa Direct';
    if (p.startsWith('/kyc')) return 'Identity Verification (KYC)';
    if (p.startsWith('/support')) return 'Help & Live Support';
    return 'SafiPay Banking';
  }

  void _navigateTo(BuildContext context, _SidebarNavItem item) {
    if (currentPath == item.route) return;
    context.go(item.route);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!isDesktopAppViewport(context)) {
      return child;
    }

    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 1180;
    final railWidth = compact ? 76.0 : 256.0;
    final activeKey = _resolveActiveKey();
    final profile = ref.watch(userProfileProvider).valueOrNull;
    final unreadNotifs = (ref.watch(notificationsProvider).valueOrNull ?? [])
        .where((n) => !n.isRead)
        .length;

    final displayName = (profile?.fullName.trim().isNotEmpty == true)
        ? profile!.fullName.trim()
        : 'SafiPay Member';
    final displayTag = (profile?.safipayTag.trim().isNotEmpty == true)
        ? '@${profile!.safipayTag.trim()}'
        : (profile?.email ?? 'Verified Portal');
    final initialChar =
        displayName.isNotEmpty ? displayName[0].toUpperCase() : 'S';

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            width: railWidth,
            decoration: BoxDecoration(
              color: AppColors.surface,
              border: BorderDirectional(
                end: BorderSide(color: AppColors.border),
              ),
            ),
            child: SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                        compact ? 12 : 20, 20, compact ? 12 : 20, 24),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => context.go('/home'),
                      child: Row(
                        mainAxisAlignment: compact
                            ? MainAxisAlignment.center
                            : MainAxisAlignment.start,
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: AppColors.secondarySurface,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Image.asset('assets/images/bgr_logo.png',
                                fit: BoxFit.contain),
                          ),
                          if (!compact) ...[
                            const SizedBox(width: 12),
                            Expanded(child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(context.t('appName'),
                                    style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.primaryDark,
                                        letterSpacing: -0.5)),
                                Text(context.t('tagline'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 11,
                                        color: AppColors.textSecondary)),
                              ],
                            )),
                          ],
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding:
                          EdgeInsets.symmetric(horizontal: compact ? 10 : 14),
                      children: [
                        _NavigationCaption(label: AppLocalizations.tr('OVERVIEW'), compact: compact),
                        ..._primaryTabs.map((item) => _SidebarButton(
                              item: item,
                              selected: activeKey == item.keyId,
                              onTap: () => _navigateTo(context, item),
                              collapsed: compact,
                            )),
                        const SizedBox(height: 20),
                        _NavigationCaption(
                            label: AppLocalizations.tr('YOUR MONEY'), compact: compact),
                        ..._bankingModules.map((item) => _SidebarButton(
                              item: item,
                              selected: activeKey == item.keyId,
                              onTap: () => _navigateTo(context, item),
                              compact: true,
                              collapsed: compact,
                            )),
                      ],
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                        compact ? 10 : 18, 12, compact ? 10 : 18, 18),
                    child: compact
                        ? Tooltip(
                            message: AppLocalizations.tr('Secure account'),
                            child: _SecureBadge(compact: true))
                        : const _SecureBadge(compact: false),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Column(
              children: [
                Container(
                  height: 72,
                  padding: EdgeInsets.symmetric(horizontal: compact ? 18 : 32),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    border: Border(bottom: BorderSide(color: AppColors.border)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(context.tr(_resolvePageTitle()),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                    letterSpacing: -0.25)),
                            if (!compact)
                              Text(context.t('tagline'),
                                  style: TextStyle(
                                      fontSize: 11,
                                      color: AppColors.textMuted)),
                          ],
                        ),
                      ),
                      if (width >= 1030) ...[
                        _HeaderAction(
                            icon: Icons.add_rounded,
                            label: compact ? null : context.t('addFunds'),
                            filled: false,
                            onTap: () => context.go('/funding')),
                        const SizedBox(width: 8),
                        _HeaderAction(
                            icon: Icons.arrow_upward_rounded,
                            label: compact ? null : context.t('send'),
                            filled: true,
                            onTap: () => context.go('/transfers')),
                        const SizedBox(width: 12),
                      ],
                      _HeaderIconButton(
                        icon: context.isDarkMode
                            ? Icons.light_mode_rounded
                            : Icons.dark_mode_rounded,
                        tooltip: context.tr('Appearance & Theme'),
                        onTap: () => ref
                            .read(themeModeProvider.notifier)
                            .setThemeMode(context.isDarkMode
                                ? ThemeMode.light
                                : ThemeMode.dark),
                      ),
                      PopupMenuButton<String>(
                        tooltip: context.tr('Language'),
                        onSelected: (code) {
                          if (code == 'en') {
                            ref.read(localeProvider.notifier).setLocale('en');
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                              value: 'en', child: Text('English (Active)')),
                          PopupMenuItem(
                              enabled: false,
                              value: 'fa',
                              child: Text('دری / فارسی — Soon')),
                          PopupMenuItem(
                              enabled: false,
                              value: 'ps',
                              child: Text('پښتو — Soon')),
                          PopupMenuItem(
                              enabled: false,
                              value: 'ar',
                              child: Text('العربية — Soon')),
                          PopupMenuItem(
                              enabled: false,
                              value: 'de',
                              child: Text('Deutsch — Soon')),
                          PopupMenuItem(
                              enabled: false,
                              value: 'fr',
                              child: Text('Français — Soon')),
                          PopupMenuItem(
                              enabled: false,
                              value: 'tr',
                              child: Text('Türkçe — Soon')),
                          PopupMenuItem(
                              enabled: false,
                              value: 'ru',
                              child: Text('Русский — Soon')),
                        ],
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Icon(
                            Icons.language_rounded,
                            size: 20,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      _HeaderIconButton(
                        icon: Icons.notifications_none_rounded,
                        badge: unreadNotifs > 0,
                        tooltip: context.tr('Notifications'),
                        onTap: () => context.go('/notifications'),
                      ),
                      _HeaderIconButton(
                        icon: Icons.lock_outline_rounded,
                        tooltip: AppLocalizations.tr('Lock SafiPay'),
                        onTap: () {
                          AppSecurity.lockSession();
                          context.go('/auth/login?unlock=true');
                        },
                      ),
                      const SizedBox(width: 12),
                      InkWell(
                        borderRadius: BorderRadius.circular(28),
                        onTap: () => context.go('/profile'),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircleAvatar(
                                radius: 18,
                                backgroundColor: AppColors.secondarySurface,
                                child: Text(initialChar,
                                    style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.primaryDark))),
                            if (width >= 1120) ...[
                              const SizedBox(width: 9),
                              ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 130),
                                child: Text(displayTag,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textPrimary)),
                              ),
                              const SizedBox(width: 5),
                              Icon(Icons.keyboard_arrow_down_rounded,
                                  size: 18, color: AppColors.textMuted),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ColoredBox(
                    color: AppColors.background,
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1400),
                        child: SizedBox(width: double.infinity, child: child),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NavigationCaption extends StatelessWidget {
  const _NavigationCaption({required this.label, required this.compact});
  final String label;
  final bool compact;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(compact ? 0 : 12, 0, 0, 9),
        child: compact
            ? Divider(height: 1, color: AppColors.divider)
            : Text(label,
                style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textMuted,
                    letterSpacing: 1.05)),
      );
}

class _SecureBadge extends StatelessWidget {
  const _SecureBadge({required this.compact});
  final bool compact;

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.all(compact ? 10 : 13),
        decoration: BoxDecoration(
            color: AppColors.secondarySurface,
            borderRadius: BorderRadius.circular(16)),
        child: Row(
          mainAxisAlignment:
              compact ? MainAxisAlignment.center : MainAxisAlignment.start,
          children: [
            Icon(Icons.verified_user_outlined,
                size: 18, color: AppColors.primary),
            if (!compact) ...[
              const SizedBox(width: 9),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(AppLocalizations.tr('Your account'),
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary)),
                    Text(AppLocalizations.tr('Protected & secure'),
                        style: TextStyle(
                            fontSize: 10, color: AppColors.textSecondary)),
                  ])),
              Icon(Icons.check_circle_rounded,
                  size: 16, color: AppColors.success),
            ],
          ],
        ),
      );
}

class _HeaderAction extends StatelessWidget {
  const _HeaderAction(
      {required this.icon,
      required this.label,
      required this.filled,
      required this.onTap});
  final IconData icon;
  final String? label;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (label == null) {
      return IconButton(
        tooltip: AppLocalizations.tr(filled ? 'Send money' : 'Add funds'),
        onPressed: onTap,
        style: IconButton.styleFrom(
          minimumSize: const Size(40, 40),
          backgroundColor: filled ? AppColors.primary : AppColors.surface,
          foregroundColor: filled ? AppColors.onPrimary : AppColors.primaryDark,
          side: filled
              ? BorderSide.none
              : BorderSide(color: AppColors.border),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        icon: Icon(icon, size: 18),
      );
    }
    final style = filled
        ? ElevatedButton.styleFrom(
            minimumSize: const Size(42, 40),
            padding: EdgeInsets.symmetric(horizontal: label == null ? 11 : 14),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          )
        : OutlinedButton.styleFrom(
            minimumSize: const Size(42, 40),
            padding: EdgeInsets.symmetric(horizontal: label == null ? 11 : 14),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          );
    return filled
        ? ElevatedButton.icon(
            onPressed: onTap,
            style: style,
            icon: Icon(icon, size: 17),
            label: Text(label!, style: const TextStyle(fontSize: 12)))
        : OutlinedButton.icon(
            onPressed: onTap,
            style: style,
            icon: Icon(icon, size: 17),
            label: Text(label!, style: const TextStyle(fontSize: 12)));
  }
}

class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton(
      {required this.icon,
      required this.tooltip,
      required this.onTap,
      this.badge = false});
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool badge;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border)),
            child: Stack(alignment: Alignment.center, children: [
              Icon(icon, size: 20, color: AppColors.textSecondary),
              if (badge)
                PositionedDirectional(
                    end: 9,
                    top: 8,
                    child: CircleAvatar(
                        radius: 3, backgroundColor: AppColors.error)),
            ]),
          ),
        ),
      );
}

class _SidebarButton extends StatelessWidget {
  final _SidebarNavItem item;
  final bool selected;
  final VoidCallback onTap;
  final bool compact;
  final bool collapsed;

  const _SidebarButton({
    required this.item,
    required this.selected,
    required this.onTap,
    this.compact = false,
    this.collapsed = false,
  });

  @override
  Widget build(BuildContext context) {
    final control = InkWell(
      borderRadius: BorderRadius.circular(13),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        margin: EdgeInsets.only(bottom: compact ? 3 : 5),
        padding: EdgeInsets.symmetric(
            horizontal: collapsed ? 0 : 12,
            vertical: collapsed ? 12 : (compact ? 10 : 11)),
        decoration: BoxDecoration(
          color: selected ? AppColors.secondarySurface : Colors.transparent,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
              color: selected
                  ? AppColors.primary.withValues(alpha: 0.35)
                  : Colors.transparent),
        ),
        child: Row(
          mainAxisAlignment:
              collapsed ? MainAxisAlignment.center : MainAxisAlignment.start,
          children: [
            Icon(selected ? item.activeIcon : item.icon,
                size: compact ? 19 : 20,
                color: selected ? AppColors.primary : AppColors.textSecondary),
            if (!collapsed) ...[
              const SizedBox(width: 11),
              Expanded(
                child: Text(context.tr(item.label),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: compact ? 12.5 : 13,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                        color: selected
                            ? AppColors.primaryDark
                            : AppColors.textPrimary)),
              ),
              if (selected)
                Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                        color: AppColors.primary, shape: BoxShape.circle)),
            ],
          ],
        ),
      ),
    );
    return collapsed
        ? Tooltip(message: context.tr(item.label), child: control)
        : control;
  }
}

/// Reusable 2-column Desktop layout that keeps exact mobile single-column UI
/// below 900px while arranging primary/secondary panels cleanly side-by-side on Desktop.
class DesktopResponsiveColumns extends StatelessWidget {
  final Widget primary;
  final Widget secondary;
  final int primaryFlex;
  final int secondaryFlex;
  final double columnGap;
  final double mobileGap;

  const DesktopResponsiveColumns({
    super.key,
    required this.primary,
    required this.secondary,
    this.primaryFlex = 7,
    this.secondaryFlex = 5,
    this.columnGap = 24,
    this.mobileGap = 18,
  });

  @override
  Widget build(BuildContext context) {
    if (!isDesktopAppViewport(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          primary,
          SizedBox(height: mobileGap),
          secondary,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: primaryFlex, child: primary),
        SizedBox(width: columnGap),
        Expanded(flex: secondaryFlex, child: secondary),
      ],
    );
  }
}

/// Reusable multi-column grid for cards/tiles on Desktop (>= 900px) that renders
/// as a standard vertical list on mobile (< 900px).
class DesktopResponsiveGrid extends StatelessWidget {
  final List<Widget> children;
  final int columns;
  final double gap;

  const DesktopResponsiveGrid({
    super.key,
    required this.children,
    this.columns = 2,
    this.gap = 16,
  });

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    if (!isDesktopAppViewport(context) || columns <= 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) SizedBox(height: gap),
            children[i],
          ],
        ],
      );
    }

    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += columns) {
      final rowItems = <Widget>[];
      for (var c = 0; c < columns; c++) {
        if (c > 0) rowItems.add(SizedBox(width: gap));
        final idx = i + c;
        if (idx < children.length) {
          rowItems.add(Expanded(child: children[idx]));
        } else {
          rowItems.add(const Expanded(child: SizedBox.shrink()));
        }
      }
      if (rows.isNotEmpty) rows.add(SizedBox(height: gap));
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: rowItems,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }
}
