import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../app/localization/app_localizations.dart';
import '../../shared/widgets/app_back_navigation_scope.dart';

class RapidBackExit {
  final Duration interval;
  DateTime? _lastPress;
  int _count = 0;

  RapidBackExit({this.interval = const Duration(milliseconds: 900)});

  int get count => _count;

  bool registerPress(DateTime now) {
    final last = _lastPress;
    if (last == null || now.isBefore(last) || now.difference(last) > interval) {
      _count = 0;
    }
    _lastPress = now;
    _count++;
    if (_count >= 3) {
      reset();
      return true;
    }
    return false;
  }

  void reset() {
    _lastPress = null;
    _count = 0;
  }
}

/// Handles platform back before nested navigators can finish the activity.
/// Guarantees that pressing Back on ANY sub-screen or non-home tab returns to
/// the previous screen / parent route and NEVER exits the app.
class SafiBackButtonDispatcher extends RootBackButtonDispatcher {
  final GoRouter router;
  final GlobalKey<ScaffoldMessengerState> messengerKey;
  final RapidBackExit sequence = RapidBackExit();

  SafiBackButtonDispatcher(this.router, this.messengerKey) {
    router.routeInformationProvider.addListener(sequence.reset);
  }

  @override
  Future<bool> didPopRoute() async {
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS)) {
      unawaited(HapticFeedback.lightImpact());
    }

    // 1. Pop any active dialog, modal bottom sheet, or pushed route first
    //    across root AND nested shell navigators.
    if (AppBackNavigationScope.tryPopAnyNavigator(router)) {
      sequence.reset();
      return true;
    }

    // 2. If on ANY non-root screen (including /cards, /contacts, /activity,
    //    /profile, /topup, /esim, /gift-cards, /digital-orders, /my-esims, etc.),
    //    navigate back to history or logical parent — NEVER exit the app!
    if (AppBackNavigationScope.handleSystemBack(router)) {
      sequence.reset();
      return true;
    }

    // 3. Only on root entry routes (/home, /welcome, /auth/login) on Android,
    //    require 3 quick presses before exiting the app.
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      final exit = sequence.registerPress(DateTime.now());
      final messenger = messengerKey.currentState;
      messenger?.clearSnackBars();
      if (exit) {
        await SystemNavigator.pop();
      } else {
        final remaining = 3 - sequence.count;
        messenger?.showSnackBar(SnackBar(
          duration: const Duration(milliseconds: 900),
          content: Text(
            AppLocalizations.tr(
                'Press back $remaining more ${remaining == 1 ? 'time' : 'times'} to exit'),
          ),
        ));
      }
      return true;
    }

    sequence.reset();
    return super.didPopRoute();
  }

  void dispose() {
    router.routeInformationProvider.removeListener(sequence.reset);
  }
}
