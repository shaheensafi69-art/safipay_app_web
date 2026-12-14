// ==============================================================================
// SAFIPAY UNIFIED DESKTOP APP SHELL & RESPONSIVE LAYOUT SYSTEM
// File: lib/shared/widgets/desktop_app_shell.dart
// Ensures EVERY authenticated screen on Desktop (>= 900px) displays the
// persistent Emerald Claymorphic Sidebar, Top Utility Bar, and structured widths.
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_theme.dart';
import '../services/app_providers.dart';

bool isDesktopAppViewport(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= 900;

class _SidebarNavItem {
  final String keyId;
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final String route;
  final int? branchIndex;

  const _SidebarNavItem({
    required this.keyId,
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.route,
    this.branchIndex,
  });
}

class DesktopAppShell extends ConsumerWidget {
  final String currentPath;
  final int? activeBranchIndex;
  final ValueChanged<int>? onBranchSelect;
  final Widget child;

  const DesktopAppShell({
    super.key,
    required this.currentPath,
    this.activeBranchIndex,
    this.onBranchSelect,
    required this.child,
  });

  static const _primaryTabs = <_SidebarNavItem>[
    _SidebarNavItem(
      keyId: 'home',
      label: 'Home',
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
      route: '/home',
      branchIndex: 0,
    ),
    _SidebarNavItem(
      keyId: 'cards',
      label: 'Cards',
      icon: Icons.credit_card_outlined,
      activeIcon: Icons.credit_card_rounded,
      route: '/cards',
      branchIndex: 1,
    ),
    _SidebarNavItem(
      keyId: 'contacts',
      label: 'Contacts',
      icon: Icons.people_outline_rounded,
      activeIcon: Icons.people_rounded,
      route: '/contacts',
      branchIndex: 2,
    ),
    _SidebarNavItem(
      keyId: 'activity',
      label: 'Activity',
      icon: Icons.receipt_long_outlined,
      activeIcon: Icons.receipt_long_rounded,
      route: '/activity',
      branchIndex: 3,
    ),
    _SidebarNavItem(
      keyId: 'profile',
      label: 'Profile',
      icon: Icons.person_outline_rounded,
      activeIcon: Icons.person_rounded,
      route: '/profile',
      branchIndex: 4,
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
    if (activeBranchIndex != null &&
        activeBranchIndex! >= 0 &&
        activeBranchIndex! < _primaryTabs.length) {
      return _primaryTabs[activeBranchIndex!].keyId;
    }
    final p = currentPath;
    if (p.startsWith('/wallet')) return 'wallet';
    if (p.startsWith('/funding')) return 'funding';
    if (p.startsWith('/transfers') || p.startsWith('/pay') || p.startsWith('/visa-direct')) {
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

  bool get _isRootTab {
    const roots = {'/home', '/cards', '/contacts', '/activity', '/profile'};
    return roots.contains(currentPath);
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
    if (item.branchIndex != null && onBranchSelect != null) {
      onBranchSelect!(item.branchIndex!);
      return;
    }
    if (currentPath == item.route) return;
    context.go(item.route);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!isDesktopAppViewport(context)) {
      return child;
    }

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
          // ------------------------------------------------------------------
          // PERSISTENT EMERALD CLAYMORPHIC SIDEBAR
          // ------------------------------------------------------------------
          Container(
            width: 264,
            height: double.infinity,
            decoration: BoxDecoration(
              color: AppColors.surface,
              border: Border(
                right: BorderSide(color: AppColors.border.withValues(alpha: 0.9)),
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primaryDark.withValues(alpha: 0.05),
                  blurRadius: 24,
                  offset: const Offset(6, 0),
                ),
              ],
            ),
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 22, 16, 18),
                  sliver: SliverFillRemaining(
                    hasScrollBody: false,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Brand header
                        InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => context.go('/home'),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 4,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: AppColors.secondarySurface,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Image.asset(
                                    'assets/images/bgr_logo.png',
                                    fit: BoxFit.contain,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'SafiPay',
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w900,
                                          color: AppColors.primaryDark,
                                          letterSpacing: -0.3,
                                        ),
                                      ),
                                      Text(
                                        'Digital Wallet & Visa',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 22),

                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 10),
                          child: Text(
                            'NAVIGATION',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textMuted,
                              letterSpacing: 1.1,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        ..._primaryTabs.map(
                          (item) => _SidebarButton(
                            item: item,
                            selected: activeKey == item.keyId,
                            onTap: () => _navigateTo(context, item),
                          ),
                        ),

                        const SizedBox(height: 16),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 10),
                          child: Text(
                            'BANKING MODULES',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textMuted,
                              letterSpacing: 1.1,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        ..._bankingModules.map(
                          (item) => _SidebarButton(
                            item: item,
                            selected: activeKey == item.keyId,
                            onTap: () => _navigateTo(context, item),
                            compact: true,
                          ),
                        ),

                        const Spacer(),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.secondarySurface,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'SAFI INTERNATIONAL CAPITAL LTD',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primaryDark,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Tatum MPC Vault & Virtual Visa Banking',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ------------------------------------------------------------------
          // RIGHT CONTENT WORKSPACE (TOP BAR + CENTERED MAX-WIDTH 1120 VIEWPORT)
          // ------------------------------------------------------------------
          Expanded(
            child: Column(
              children: [
                Container(
                  height: 64,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  decoration: BoxDecoration(
                    color: AppColors.surface.withValues(alpha: 0.94),
                    border: Border(
                      bottom: BorderSide(
                        color: AppColors.border.withValues(alpha: 0.85),
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      if (!_isRootTab) ...[
                        InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () {
                            if (context.canPop()) {
                              context.pop();
                            } else {
                              context.go('/home');
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.background,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.arrow_back_rounded,
                                  size: 16,
                                  color: AppColors.primaryDark,
                                ),
                                SizedBox(width: 5),
                                Text(
                                  'Back',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primaryDark,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Text(
                          _resolvePageTitle(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 38),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () => context.go('/funding'),
                        icon: const Icon(Icons.add_rounded, size: 16),
                        label: const Text(
                          'Add Funds',
                          style: TextStyle(fontSize: 12.5),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(0, 38),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () => context.go('/transfers'),
                        icon: const Icon(Icons.north_east_rounded, size: 15),
                        label: const Text(
                          'Send',
                          style: TextStyle(fontSize: 12.5),
                        ),
                      ),
                      const SizedBox(width: 10),
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => context.go('/notifications'),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              const Icon(
                                Icons.notifications_none_rounded,
                                size: 20,
                                color: AppColors.primaryDark,
                              ),
                              if (unreadNotifs > 0)
                                Positioned(
                                  top: 7,
                                  right: 8,
                                  child: Container(
                                    width: 8,
                                    height: 8,
                                    decoration: const BoxDecoration(
                                      color: AppColors.error,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => context.go('/profile'),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.secondarySurface,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircleAvatar(
                                radius: 13,
                                backgroundColor: AppColors.primaryDark,
                                child: Text(
                                  initialChar,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 140),
                                child: Text(
                                  displayTag,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primaryDark,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1120),
                      child: child,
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

class _SidebarButton extends StatelessWidget {
  final _SidebarNavItem item;
  final bool selected;
  final VoidCallback onTap;
  final bool compact;

  const _SidebarButton({
    required this.item,
    required this.selected,
    required this.onTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: compact ? 4 : 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: EdgeInsets.symmetric(
            horizontal: 13,
            vertical: compact ? 10 : 12,
          ),
          decoration: BoxDecoration(
            gradient: selected
                ? const LinearGradient(
                    colors: [Color(0xFF2EA08A), Color(0xFF173C37)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            color: selected ? null : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.22),
                      blurRadius: 12,
                      offset: const Offset(0, 5),
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: [
              Icon(
                selected ? item.activeIcon : item.icon,
                size: compact ? 18 : 20,
                color: selected ? Colors.white : AppColors.textSecondary,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: compact ? 13 : 13.5,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected ? Colors.white : AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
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
