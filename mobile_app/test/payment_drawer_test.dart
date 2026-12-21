import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safipay_app/features/funding/presentation/payment_drawer.dart';
import 'package:safipay_app/shared/services/app_providers.dart';
import 'package:safipay_app/shared/models/models.dart';

void main() {
  test('Commission preserves cents and rounds the total once', () {
    expect(fundingNet(10000), 9400);
    expect(fundingNet(1025), 963);
    expect(fundingNet(1050), 987);
  });
  for (final crypto in [true, false]) {
    testWidgets('Compact funding drawer crypto=$crypto', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
          overrides: [
            virtualCardsProvider.overrideWith((ref) async => [
                  VirtualCardModel.fromJson({
                    'id': '1',
                    'ktap_card_id': 'x',
                    'status': 'ACTIVE',
                    'last_four': '4321'
                  })
                ])
          ],
          child: MaterialApp(
              home: Scaffold(body: PaymentDrawer(crypto: crypto)))));
      await tester.pumpAndSettle();
      if (crypto) {
        expect(find.textContaining('with Card'), findsOneWidget);
        expect(find.byType(TextField), findsOneWidget);
        expect(find.text('USDC'), findsOneWidget);
        expect(find.text('USDT'), findsOneWidget);
      } else {
        expect(find.textContaining('4321'), findsOneWidget);
        await tester.enterText(find.byType(TextField), '۱۰۰');
        await tester.pump();
        expect(find.text(r'$94.00'), findsOneWidget);
        expect(find.textContaining(r'$6.00'), findsOneWidget);
        await tester.enterText(find.byType(TextField), '9.999');
        await tester.pump();
        expect(find.text(r'$0.00'), findsOneWidget);
      }
    });
  }

  testWidgets('PaymentDrawer with initialRail=PaymentRail.paypal shows Pay with PayPal', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          virtualCardsProvider.overrideWith((ref) async => [
                VirtualCardModel.fromJson({
                  'id': '1',
                  'ktap_card_id': 'x',
                  'status': 'ACTIVE',
                  'last_four': '4321',
                })
              ]),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: PaymentDrawer(
              crypto: false,
              initialRail: PaymentRail.paypal,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Pay with PayPal'), findsOneWidget);
  });
}
