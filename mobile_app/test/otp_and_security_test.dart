import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safipay_app/app/theme/app_theme.dart';
import 'package:safipay_app/core/security/app_security.dart';
import 'package:safipay_app/shared/widgets/safi_otp_input.dart';

void main() {
  group('SafiOtpCodeInput', () {
    testWidgets('pasting formatted 6-digit code fills all cells from index 0',
        (tester) async {
      final ctrls = List.generate(6, (_) => TextEditingController());
      final nodes = List.generate(6, (_) => FocusNode());
      String? completed;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SafiOtpCodeInput(
              controllers: ctrls,
              focusNodes: nodes,
              onCompleted: (code) => completed = code,
            ),
          ),
        ),
      );

      // Even if pasted into the 3rd cell with dashes/spaces, all 6 cells fill.
      await tester.enterText(find.byType(TextField).at(2), '482-910 ');
      await tester.pump();

      expect(ctrls.map((c) => c.text).join(), '482910');
      expect(completed, '482910');

      for (final c in ctrls) {
        c.dispose();
      }
      for (final n in nodes) {
        n.dispose();
      }
    });

    testWidgets('shows green valid and red invalid visual feedback',
        (tester) async {
      final ctrls = List.generate(6, (_) => TextEditingController());
      final nodes = List.generate(6, (_) => FocusNode());

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SafiOtpCodeInput(
              controllers: ctrls,
              focusNodes: nodes,
              status: SafiOtpStatus.valid,
            ),
          ),
        ),
      );

      final validField = tester.widget<TextField>(find.byType(TextField).first);
      expect(validField.style?.color, AppColors.success);
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SafiOtpCodeInput(
              controllers: ctrls,
              focusNodes: nodes,
              status: SafiOtpStatus.invalid,
            ),
          ),
        ),
      );
      await tester.pump();

      final invalidField =
          tester.widget<TextField>(find.byType(TextField).first);
      expect(invalidField.style?.color, AppColors.error);
      expect(find.byIcon(Icons.error_rounded), findsOneWidget);

      for (final c in ctrls) {
        c.dispose();
      }
      for (final n in nodes) {
        n.dispose();
      }
    });
  });

  group('AppSecurity PIN hashing', () {
    test('hashPinV2 produces deterministic v2 salted iterated hash', () {
      final h1 = AppSecurity.hashPinV2('194827', 'user-123');
      final h2 = AppSecurity.hashPinV2('194827', 'user-123');
      final hDiffUser = AppSecurity.hashPinV2('194827', 'user-456');

      expect(h1, startsWith('v2:'));
      expect(h1, equals(h2));
      expect(h1, isNot(equals(hDiffUser)));
      expect(h1, isNot(equals(AppSecurity.hashPin('194827', 'user-123'))));
    });
  });
}
