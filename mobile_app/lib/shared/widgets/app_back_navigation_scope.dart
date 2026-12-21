import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../app/localization/app_localizations.dart';

/// Keeps route history when screens navigate with go().
class AppBackNavigationScope extends StatefulWidget {
  final Widget child;

  const AppBackNavigationScope({super.key, required this.child});

  /// Navigates back to the previous recorded route when `go()` was used.
  static bool popHistory(GoRouter router) {
    if (!identical(_AppBackNavigationScopeState._observedRouter, router)) {
      return false;
    }
    if (_AppBackNavigationScopeState._history.length <= 1) {
      return false;
    }
    _AppBackNavigationScopeState._history.removeLast();
    final previous = _AppBackNavigationScopeState._history.last;
    _AppBackNavigationScopeState._ignoreNextLocation = previous;
    router.go(previous);
    return true;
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

  Future<void> _handleBack() async {
    if (_history.length > 1) {
      _history.removeLast();
      final previous = _history.last;
      _ignoreNextLocation = previous;
      _router.go(previous);
      return;
    }

    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.logout_rounded),
        title: Text(AppLocalizations.tr('Exit SafiPay?')),
        content:
            Text(AppLocalizations.tr('Are you sure you want to close the app?')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(AppLocalizations.tr('Stay')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(AppLocalizations.tr('Exit')),
          ),
        ],
      ),
    );
    if (shouldExit == true) await SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      canPop: _router.routeInformationProvider.value.uri.path != '/home' &&
          _router.canPop(),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: widget.child,
    );
  }
}
