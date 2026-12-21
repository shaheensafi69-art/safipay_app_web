import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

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
class SafiBackButtonDispatcher extends RootBackButtonDispatcher {
  static const _mainTabs = {
    '/home',
    '/cards',
    '/contacts',
    '/activity',
    '/profile'
  };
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

    // 1. If there is a pushed route, dialog, or full-screen page on top, pop it first.
    final rootCanPop =
        router.routerDelegate.navigatorKey.currentState?.canPop() ?? false;
    if (router.canPop() || rootCanPop) {
      sequence.reset();
      return super.didPopRoute();
    }

    // 2. If on a non-main-tab sub-route reached via go(), return to previous route.
    final atMainTab =
        _mainTabs.contains(router.routeInformationProvider.value.uri.path);
    if (!atMainTab && AppBackNavigationScope.popHistory(router)) {
      sequence.reset();
      return true;
    }

    // 3. On Android, NEVER exit the entire app on a single back press anywhere.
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
              'Press back $remaining more ${remaining == 1 ? 'time' : 'times'} to exit'),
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
