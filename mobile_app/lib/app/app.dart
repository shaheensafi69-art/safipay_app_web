// ==============================================================================
// SAFIPAY ROOT APPLICATION WIDGET (ENGLISH-ONLY LIGHT EMERALD BANKING)
// File: lib/app/app.dart
// ==============================================================================

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';

class SafiPayApp extends StatelessWidget {
  const SafiPayApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'SafiPay — Digital Wallet & Virtual Visa Cards',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme(),
      locale: const Locale('en', 'US'),
      supportedLocales: const [
        Locale('en', 'US'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        if (!kIsWeb || child == null) return child ?? const SizedBox.shrink();
        final width = MediaQuery.sizeOf(context).width;
        if (width < 1280) return child;
        return ColoredBox(
          color: const Color(0xFFEDF4F1),
          child: Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 1280),
              decoration: BoxDecoration(
                color: AppColors.background,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primaryDark.withValues(alpha: 0.08),
                    blurRadius: 48,
                    spreadRadius: 4,
                  ),
                ],
              ),
              child: child,
            ),
          ),
        );
      },
      routerConfig: AppRouter.router,
    );
  }
}
