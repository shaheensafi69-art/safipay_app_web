import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safipay_app/app/app.dart';
import 'package:safipay_app/app/localization/app_localizations.dart';
import 'package:safipay_app/app/router/app_router.dart';

void main() {
  testWidgets('Signed-out visitors can open welcome but cannot open a wallet',
      (tester) async {
    await tester.pumpWidget(const ProviderScope(child: SafiPayApp()));
    Future<void> render() async {
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await render();
    final router = AppRouter.router;
    expect(router.routerDelegate.currentConfiguration.uri.path, '/welcome');
    expect(find.byType(MaterialApp), findsOneWidget);
    expect(AppLocalizations.t('appName'), 'SafiPay');
    expect(AppLocalizations.t('missing'), 'missing');
    router.go('/home');
    await render();
    expect(router.routerDelegate.currentConfiguration.uri.path, '/auth/login');
    router.go('/auth/forgot-password');
    await render();
    expect(router.routerDelegate.currentConfiguration.uri.path,
        '/auth/forgot-password');
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
