import 'package:safipay_app/shared/widgets/qr_scanner_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safipay_app/core/routing/deep_link_parser.dart';
import 'package:safipay_app/core/utils/payment_amount.dart';
import 'package:safipay_app/core/validators/app_validators.dart';
import 'package:safipay_app/shared/widgets/safipay_components.dart';

void main() {
  test('Crypto QR preserves six decimals and rejects extra precision', () {
    const prefix = 'tron:TQn9Y2khEsLJW1ChVWFMSMeRDow5KcbLSE?amount=';
    expect(SafiScannedQrResult.parse('${prefix}10.000001').amount, '10.000001');
    expect(SafiScannedQrResult.parse('${prefix}10.0000001').amount, isNull);
  });
  test('Forms and links agree on USD amounts across keyboards', () {
    for (final raw in ['12.50', '۱۲٫۵۰', '١٢٫٥٠', ' 012.5 ']) {
      expect(parsePaymentAmount(raw), 12.5);
      expect(SafiDeepLink.sanitizeAmount(raw), '12.50');
      expect(AppValidators.positiveAmount(raw), isNull);
    }
    for (final raw in [
      'NaN',
      'Infinity',
      '1e4',
      '12,50',
      '1,000',
      '-1',
      '0',
      '0.001',
      '1.235',
      '1 2',
      '۹٫٫۵',
      '9007199254740993'
    ]) {
      expect(AppValidators.positiveAmount(raw), isNotNull, reason: raw);
      expect(SafiDeepLink.sanitizeAmount(raw), isNull, reason: raw);
    }
    expect(SafiDeepLink.sanitizeAmount('1000000.01'), isNull);
    expect(parsePaymentAmount('۰٫۰۰۰۰۰۱', decimals: 6), 0.000001);
    expect(parsePaymentAmount('1.0000001', decimals: 6), isNull);
  });
  testWidgets('Payment button wraps and supports keyboard, touch and loading',
      (tester) async {
    var taps = 0;
    const label = 'Review and confirm payment of USD 1234.56';
    Widget page(bool loading) => MaterialApp(
        home: Scaffold(
            body: Center(
                child: MediaQuery(
                    data: const MediaQueryData(
                        textScaler: TextScaler.linear(1.6)),
                    child: SizedBox(
                        width: 240,
                        child: SafiClayButton(
                            label: label,
                            icon: Icons.payment,
                            isLoading: loading,
                            onPressed: () => taps++))))));
    await tester.pumpWidget(page(false));
    expect(tester.getSize(find.text(label)).height, greaterThan(40));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(taps, 1);
    await tester.tap(find.text(label));
    expect(taps, 2);
    await tester.pumpWidget(page(true));
    await tester.tap(find.byType(SafiClayButton));
    expect(taps, 2);
    expect(tester.takeException(), isNull);
  });
}
