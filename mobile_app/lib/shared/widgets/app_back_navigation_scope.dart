import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/localization/app_localizations.dart';

/// Reusable top-bar back button that ALWAYS works even when a route was opened
/// with `context.go(...)` inside a nested `ShellRoute`.
class SafiBackButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final Color? color;

  const SafiBackButton({super.key, this.onPressed, this.color});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: AppLocalizations.tr('Back'),
      icon: Icon(Icons.arrow_back_rounded, color: color),
      onPressed: onPressed ?? () => AppBackNavigationScope.goBack(context),
    );
  }
}

/// Keeps route history when screens navigate with `go()`, and guarantees
/// pressing Back exits only the current screen instead of closing the app.
class AppBackNavigationScope extends StatefulWidget {
  final Widget child;

  const AppBackNavigationScope({super.key, required this.child});

  /// Nested `ShellRoute` navigator keys registered by `AppRouter`.
  static List<GlobalKey<NavigatorState>> nestedNavigatorKeys = const [];

  /// Routes that are allowed to trigger the 3-press Android exit guard.
  static const Set<String> exitRootRoutes = {
    '/home',
    '/welcome',
    '/auth/login',
    '/splash',
  };

  /// Logical parent fallback when no history entry exists for a route.
  static String parentRouteFor(String rawPath) {
    final path = rawPath.isEmpty ? '/home' : rawPath;
    if (path == '/home') return '/home';

    // Digital Commerce
    if (path.startsWith('/topup-package')) return '/topup';
    if (path.startsWith('/topup-operator')) return '/topup';
    if (path == '/topup') return '/home';
    if (path.startsWith('/esim-plans')) return '/esim';
    if (path.startsWith('/my-esims')) return '/esim';
    if (path == '/esim') return '/home';
    if (path.startsWith('/digital-orders')) return '/gift-cards';
    if (path.startsWith('/digital-product')) return '/gift-cards';
    if (path.startsWith('/digital-checkout')) return '/home';
    if (path == '/gift-cards' || path == '/digital-cards') return '/home';

    // Funding & Wallet
    if (path.startsWith('/funding/')) return '/funding';
    if (path == '/funding' || path == '/wallet') return '/home';

    // Cards & Visa Direct
    if (path.startsWith('/cards/')) return '/cards';
    if (path.startsWith('/visa-direct/')) return '/cards';
    if (path == '/cards') return '/home';

    // Transfers & Activity
    if (path.startsWith('/transfers/')) return '/transfers';
    if (path == '/transfers' || path == '/receive' || path == '/pay') {
      return '/home';
    }
    if (path == '/transactions' || path == '/activity' || path == '/contacts') {
      return '/home';
    }

    // Notifications
    if (path.startsWith('/notifications/')) return '/notifications';
    if (path == '/notifications') return '/home';

    // Profile & Security
    if (path.startsWith('/profile/security/')) return '/profile/security';
    if (path.startsWith('/profile/')) return '/profile';
    if (path == '/profile') return '/home';

    // Support
    if (path.startsWith('/support/')) return '/support';
    if (path == '/support') return '/profile';

    // KYC & Security Setup
    if (path.startsWith('/kyc/')) return '/profile';
    if (path.startsWith('/security/')) return '/home';
    if (path.startsWith('/account/')) return '/home';

    // Auth sub-routes
    if (path == '/auth/register' || path == '/auth/forgot-password') {
      return '/auth/login';
    }
    if (path.startsWith('/auth/verify')) return '/auth/register';
    if (path == '/onboarding') return '/welcome';

    return '/home';
  }

  /// Checks root and nested shell navigators for a poppable route/dialog.
  static bool canAnyNavigatorPop(GoRouter router) {
    final rootState = router.routerDelegate.navigatorKey.currentState;
    if (rootState != null && rootState.canPop()) return true;
    for (final key in nestedNavigatorKeys) {
      final state = key.currentState;
      if (state != null && state.canPop()) return true;
    }
    return router.canPop();
  }

  /// Pops the top-most poppable navigator (dialog, modal sheet, pushed page).
  static bool tryPopAnyNavigator(GoRouter router) {
    final rootState = router.routerDelegate.navigatorKey.currentState;
    if (rootState != null && rootState.canPop()) {
      rootState.pop();
      return true;
    }
    for (final key in nestedNavigatorKeys) {
      final state = key.currentState;
      if (state != null && state.canPop()) {
        state.pop();
        return true;
      }
    }
    if (router.canPop()) {
      router.pop();
      return true;
    }
    return false;
  }

  /// Navigates back to the previous recorded route when `go()` was used.
  static bool popHistory(GoRouter router) {
    if (!identical(_AppBackNavigationScopeState._observedRouter, router)) {
      return false;
    }
    final current = router.routeInformationProvider.value.uri.toString();
    final history = _AppBackNavigationScopeState._history;
    // Remove duplicate tail entries matching current route.
    while (history.length > 1 && history.last == current) {
      history.removeLast();
    }
    if (history.isEmpty || (history.length == 1 && history.last == current)) {
      return false;
    }
    final previous = history.last;
    if (previous == current) return false;
    _AppBackNavigationScopeState._ignoreNextLocation = previous;
    router.go(previous);
    return true;
  }

  /// Handles Android/system Back on any non-root screen:
  /// first tries recorded history, then falls back to the logical parent route.
  /// Returns `true` if navigation happened (meaning the app MUST NOT exit).
  static bool handleSystemBack(GoRouter router) {
    final path = router.routeInformationProvider.value.uri.path;
    if (exitRootRoutes.contains(path)) return false;

    if (popHistory(router)) return true;

    final parent = parentRouteFor(path);
    if (parent != path) {
      _AppBackNavigationScopeState._ignoreNextLocation = parent;
      router.go(parent);
      return true;
    }
    return false;
  }

  /// Action for every top-bar back button across the entire app.
  static void goBack(BuildContext context) {
    final localNav = Navigator.maybeOf(context);
    if (localNav != null && localNav.canPop()) {
      localNav.pop();
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router == null) return;
    if (tryPopAnyNavigator(router)) return;
    if (popHistory(router)) return;
    final path = router.routeInformationProvider.value.uri.path;
    final parent = parentRouteFor(path);
    if (parent != path) {
      router.go(parent);
    }
  }

  @override
  State<AppBackNavigationScope> createState() => _AppBackNavigationScopeState();
}

class _AppBackNavigationScopeState extends State<AppBackNavigationScope> {
  static final List<String> _history = [];
  static GoRouter? _observedRouter;
  static String? _ignoreNextLocation;

  late GoRouter _router;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _router = GoRouter.of(context);
    if (!identical(_observedRouter, _router)) {
      _observedRouter?.routeInformationProvider.removeListener(_recordLocation);
      _observedRouter = _router;
      _router.routeInformationProvider.addListener(_recordLocation);
      _recordLocation();
    }
  }

  static void _recordLocation() {
    final router = _observedRouter;
    if (router == null) return;
    final location = router.routeInformationProvider.value.uri.toString();
    if (_ignoreNextLocation == location) {
      _ignoreNextLocation = null;
      return;
    }
    final earlierVisit = _history.lastIndexOf(location);
    if (earlierVisit >= 0 && earlierVisit < _history.length - 1) {
      _history.removeRange(earlierVisit + 1, _history.length);
      return;
    }
    if (_history.isEmpty || _history.last != location) {
      _history.add(location);
      if (_history.length > 80) _history.removeAt(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final path = _router.routeInformationProvider.value.uri.path;
    final isExitRoot = AppBackNavigationScope.exitRootRoutes.contains(path);

    return PopScope<Object?>(
      canPop: !isExitRoot && AppBackNavigationScope.canAnyNavigatorPop(_router),
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (AppBackNavigationScope.tryPopAnyNavigator(_router)) return;
        AppBackNavigationScope.handleSystemBack(_router);
      },
      child: widget.child,
    );
  }
}
