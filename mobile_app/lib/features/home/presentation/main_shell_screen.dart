// ==============================================================================
// SAFIPAY MAIN SHELL: REFINED FLOATING GLASSMORPHIC 5-TAB NAVIGATION BAR
// File: lib/features/home/presentation/main_shell_screen.dart
// Tabs: Home | Cards | Contacts | Activity | Profile
// ==============================================================================

import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/localization/app_localizations.dart';
import '../../../app/theme/app_theme.dart';
import '../../../shared/widgets/desktop_app_shell.dart';

class MainShellScreen extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const MainShellScreen({super.key, required this.navigationShell});

  static const _tabs = <_DockTab>[
    _DockTab(
      labelKey: 'home',
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
    ),
    _DockTab(
      labelKey: 'cards',
      icon: Icons.credit_card_outlined,
      activeIcon: Icons.credit_card_rounded,
    ),
    _DockTab(
      labelKey: 'contacts',
      icon: Icons.people_outline_rounded,
      activeIcon: Icons.people_rounded,
    ),
    _DockTab(
      labelKey: 'activity',
      icon: Icons.receipt_long_outlined,
      activeIcon: Icons.receipt_long_rounded,
    ),
    _DockTab(
      labelKey: 'profile',
      icon: Icons.person_outline_rounded,
      activeIcon: Icons.person_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    if (isDesktopAppViewport(context)) {
      return navigationShell;
    }

    final c = context.safiColors;
    final isDark = c.isDark;

    return Scaffold(
      extendBody: true,
      backgroundColor: c.background,
      body: navigationShell,
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                height: 66,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF0E141C).withValues(alpha: 0.94)
                      : Colors.white.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(
                    color: isDark
                        ? AppColors.darkAccentPrimary.withValues(alpha: 0.24)
                        : AppColors.border.withValues(alpha: 0.9),
                    width: 1.1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: isDark
                          ? Colors.black.withValues(alpha: 0.52)
                          : AppColors.primaryDark.withValues(alpha: 0.10),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                      spreadRadius: -4,
                    ),
                    if (isDark)
                      BoxShadow(
                        color: AppColors.darkAccentPrimary.withValues(alpha: 0.06),
                        blurRadius: 14,
                        offset: const Offset(0, 0),
                      ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: List.generate(_tabs.length, (index) {
                    final tab = _tabs[index];
                    final selected = navigationShell.currentIndex == index;
                    return Expanded(
                      child: _FloatingDockItem(
                        tab: tab,
                        selected: selected,
                        onTap: () {
                          navigationShell.goBranch(
                            index,
                            initialLocation:
                                index == navigationShell.currentIndex,
                          );
                        },
                      ),
                    );
                  }),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DockTab {
  final String labelKey;
  final IconData icon;
  final IconData activeIcon;

  const _DockTab({
    required this.labelKey,
    required this.icon,
    required this.activeIcon,
  });
}

class _FloatingDockItem extends StatefulWidget {
  final _DockTab tab;
  final bool selected;
  final VoidCallback onTap;

  const _FloatingDockItem({
    required this.tab,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_FloatingDockItem> createState() => _FloatingDockItemState();
}

class _FloatingDockItemState extends State<_FloatingDockItem> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final c = context.safiColors;
    final selected = widget.selected;
    final activeColor = c.isDark ? AppColors.darkAccentBright : AppColors.primary;
    final inactiveColor = c.textMuted;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.92 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
              decoration: BoxDecoration(
                color: selected
                    ? activeColor.withValues(alpha: c.isDark ? 0.16 : 0.12)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                selected ? widget.tab.activeIcon : widget.tab.icon,
                size: 21,
                color: selected ? activeColor : inactiveColor,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              context.t(widget.tab.labelKey),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? activeColor : c.textSecondary,
                height: 1.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
