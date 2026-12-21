import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:safipay_app/shared/widgets/app_back_navigation_scope.dart';
import 'package:safipay_app/core/routing/safi_back_button_dispatcher.dart';

void main() {
  test('only three quick presses exit', () {
    final sequence = RapidBackExit();
    final now = DateTime(2026);
    expect(sequence.registerPress(now), isFalse);
    expect(sequence.registerPress(now.add(const Duration(milliseconds: 300))),
        isFalse);
    expect(
        sequence.registerPress(now.add(const Duration(seconds: 2))), isFalse);
    expect(sequence.count, 1);
    expect(sequence.registerPress(now.add(const Duration(milliseconds: 2200))),
        isFalse);
    expect(sequence.registerPress(now.add(const Duration(milliseconds: 2400))),
        isTrue);
    expect(sequence.count, 0);
  });

  testWidgets(
      kIsWeb
          ? 'Web home never triggers native exit or haptics'
          : 'Android home intercepts back and vibrates before exiting',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call);
      return null;
    });
    final router = GoRouter(initialLocation: '/home', routes: [
      GoRoute(
          path: '/home',
          builder: (_, __) => const AppBackNavigationScope(
                child: Scaffold(body: Text('Home')),
              )),
    ]);
    final messengerKey = GlobalKey<ScaffoldMessengerState>();
    final dispatcher = SafiBackButtonDispatcher(router, messengerKey);
    await tester.pumpWidget(MaterialApp.router(
      scaffoldMessengerKey: messengerKey,
      routeInformationProvider: router.routeInformationProvider,
      routeInformationParser: router.routeInformationParser,
      routerDelegate: router.routerDelegate,
      backButtonDispatcher: dispatcher,
    ));
    await tester.pumpAndSettle();
    await (kIsWeb ? dispatcher.didPopRoute() : tester.binding.handlePopRoute());
    await tester.pump();
    expect(calls.where((c) => c.method == 'SystemNavigator.pop'), isEmpty);
    await (kIsWeb ? dispatcher.didPopRoute() : tester.binding.handlePopRoute());
    await tester.pump();
    expect(calls.where((c) => c.method == 'SystemNavigator.pop'), isEmpty);
    await (kIsWeb ? dispatcher.didPopRoute() : tester.binding.handlePopRoute());
    await tester.pump();
    expect(calls.where((c) => c.method == 'SystemNavigator.pop'),
        hasLength(kIsWeb ? 0 : 1));
    expect(calls.where((c) => c.method == 'HapticFeedback.vibrate'),
        hasLength(kIsWeb ? 0 : 3));
    await tester.pumpWidget(const SizedBox.shrink());
    dispatcher.dispose();
    router.dispose();
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
    debugDefaultTargetPlatformOverride = null;
  });
  testWidgets(
      kIsWeb
          ? 'Nested browser routes do not trigger native exit'
          : 'nested home shell intercepts Android system back', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call);
      return null;
    });
    final router = GoRouter(initialLocation: '/home', routes: [
      ShellRoute(
        builder: (_, __, child) => child,
        routes: [
          StatefulShellRoute.indexedStack(
            builder: (_, __, shell) => AppBackNavigationScope(
              child: Scaffold(body: shell),
            ),
            branches: [
              StatefulShellBranch(routes: [
                GoRoute(path: '/home', builder: (_, __) => const Text('Home')),
              ]),
            ],
          ),
        ],
      ),
    ]);
    final messengerKey = GlobalKey<ScaffoldMessengerState>();
    final dispatcher = SafiBackButtonDispatcher(router, messengerKey);
    await tester.pumpWidget(MaterialApp.router(
      scaffoldMessengerKey: messengerKey,
      routeInformationProvider: router.routeInformationProvider,
      routeInformationParser: router.routeInformationParser,
      routerDelegate: router.routerDelegate,
      backButtonDispatcher: dispatcher,
    ));
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await (kIsWeb
          ? dispatcher.didPopRoute()
          : tester.binding.handlePopRoute());
      await tester.pump();
      expect(calls.where((c) => c.method == 'SystemNavigator.pop'),
          hasLength(!kIsWeb && i == 2 ? 1 : 0));
    }
    await tester.pumpWidget(const SizedBox.shrink());
    dispatcher.dispose();
    router.dispose();
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
    debugDefaultTargetPlatformOverride = null;
  });
  testWidgets(
      kIsWeb
          ? 'All five browser tabs avoid native exit'
          : 'all five main tabs require three Android back presses',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call);
      return null;
    });
    const paths = ['/home', '/cards', '/contacts', '/activity', '/profile'];
    final router = GoRouter(initialLocation: '/home', routes: [
      ShellRoute(
        builder: (_, __, child) => child,
        routes: [
          StatefulShellRoute.indexedStack(
            builder: (_, __, shell) =>
                AppBackNavigationScope(child: Scaffold(body: shell)),
            branches: [
              for (final path in paths)
                StatefulShellBranch(routes: [
                  GoRoute(path: path, builder: (_, __) => Text(path)),
                ]),
            ],
          ),
        ],
      ),
    ]);
    final messengerKey = GlobalKey<ScaffoldMessengerState>();
    final dispatcher = SafiBackButtonDispatcher(router, messengerKey);
    await tester.pumpWidget(MaterialApp.router(
      scaffoldMessengerKey: messengerKey,
      routeInformationProvider: router.routeInformationProvider,
      routeInformationParser: router.routeInformationParser,
      routerDelegate: router.routerDelegate,
      backButtonDispatcher: dispatcher,
    ));
    await tester.pumpAndSettle();
    for (final path in paths) {
      router.go(path);
      await tester.pumpAndSettle();
      final before =
          calls.where((c) => c.method == 'SystemNavigator.pop').length;
      for (var i = 0; i < 3; i++) {
        await (kIsWeb
            ? dispatcher.didPopRoute()
            : tester.binding.handlePopRoute());
        await tester.pump();
        expect(calls.where((c) => c.method == 'SystemNavigator.pop'),
            hasLength(before + (!kIsWeb && i == 2 ? 1 : 0)),
            reason: path);
      }
    }
    await tester.pumpWidget(const SizedBox.shrink());
    dispatcher.dispose();
    router.dispose();
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
    debugDefaultTargetPlatformOverride = null;
  });
}
