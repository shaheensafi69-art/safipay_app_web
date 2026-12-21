// Local-only App Store screenshot runner. Uses the production widgets with sample data.
// Run with flutter run -t tool/store_capture.dart on an iOS simulator.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:safipay_app/app/theme/app_theme.dart';
import 'package:safipay_app/features/home/presentation/home_screen.dart';
import 'package:safipay_app/features/wallet/presentation/wallet_overview_screen.dart';
import 'package:safipay_app/features/cards/presentation/cards_overview_screen.dart';
import 'package:safipay_app/features/transactions/presentation/transactions_screen.dart';
import 'package:safipay_app/features/verification/presentation/kyc_intro_screen.dart';
import 'package:safipay_app/shared/models/models.dart';
import 'package:safipay_app/shared/services/app_providers.dart';

void main() {
  final pages = <String, Widget>{
    '/home': const HomeScreen(),
    '/wallet': const WalletOverviewScreen(),
    '/cards': const CardsOverviewScreen(),
    '/activity': const TransactionsScreen(),
    '/kyc': const KycIntroScreen(),
  };
  final router = GoRouter(
    initialLocation: '/home',
    routes: [
      for (final entry in pages.entries)
        GoRoute(path: entry.key, builder: (_, __) => entry.value),
    ],
  );
  var index = 0;
  Timer.periodic(const Duration(seconds: 15), (_) {
    index = (index + 1) % pages.length;
    router.go(pages.keys.elementAt(index));
    debugPrint('STORE_CAPTURE ${pages.keys.elementAt(index)}');
  });
  runApp(ProviderScope(overrides: [
    userProfileProvider.overrideWith((ref) async => const UserProfile(
      id: 'sample', safipayTag: 'alexmorgan', fullName: 'Alex Morgan',
      firstName: 'Alex', email: 'alex@example.com', kycStatus: 'APPROVED',
      emailVerified: true, phoneVerified: true,
    )),
    walletSummaryProvider.overrideWith((ref) async => const WalletSummary(
      usdAvailable: 6240, usdtAvailable: 1500, usdcAvailable: 750,
    )),
    virtualCardsProvider.overrideWith((ref) async => const [
      VirtualCardModel(id: 'sample', ktapCardId: 'sample', last4: '4829',
        expiryMonth: '12', expiryYear: '29', label: 'Platinum Virtual Visa',
        status: 'ACTIVE', cardHolderName: 'ALEX MORGAN',
        cumulative60dVolume: 340, lastActivityAt: '2026-12-18T10:00:00Z',
        issuedAt: '2026-12-01T10:00:00Z'),
    ]),
    transactionsProvider.overrideWith((ref) async => const [
      TransactionModel(id: '1', referenceId: 'SP001', title: 'Card purchase',
        category: 'CARD_PURCHASE', amountUsd: 42.50, isCredit: false,
        status: 'COMPLETED', createdAt: '2026-12-18T10:00:00Z'),
      TransactionModel(id: '2', referenceId: 'SP002', title: 'Wallet deposit',
        category: 'DEPOSIT', amountUsd: 250, isCredit: true,
        status: 'COMPLETED', createdAt: '2026-12-17T10:00:00Z'),
      TransactionModel(id: '3', referenceId: 'SP003', title: 'Transfer sent',
        category: 'TRANSFER', amountUsd: 80, isCredit: false,
        status: 'COMPLETED', createdAt: '2026-12-16T10:00:00Z'),
    ]),
    notificationsProvider.overrideWith((ref) async => []),
    restrictionTransactionKeysProvider.overrideWith((ref) => Stream.value(<String>{})),
    depositsProvider.overrideWith((ref) async => []),
  ], child: MaterialApp.router(
    debugShowCheckedModeBanner: false, theme: AppTheme.lightTheme(),
    routerConfig: router,
  )));
}
