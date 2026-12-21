import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safipay_app/app/theme/app_theme.dart';
import 'package:safipay_app/core/api/supabase_service.dart';
import 'package:safipay_app/features/transfers/presentation/transfer_screens.dart';
import 'package:safipay_app/shared/models/models.dart';
import 'package:safipay_app/shared/services/app_providers.dart';

class _Recipients extends Fake implements SupabaseService {
  final pending = <String, Completer<Map<String, dynamic>?>>{};
  @override
  Future<Map<String, dynamic>?> lookupRecipient(String identifier) {
    final lookup = Completer<Map<String, dynamic>?>();
    pending[identifier] = lookup;
    return lookup.future;
  }
}

void main() {
  test('Only a leading tag prefix is removed from identifiers', () {
    expect(SupabaseService.normalizeRecipient('  @ahmad '), 'ahmad');
    expect(SupabaseService.normalizeRecipient('a.b+test@example.test'),
        'a.b+test@example.test');
  });
  test('Each review gets a distinct UUID', () {
    final keys = List.generate(100, (_) => createTransferKey());
    expect(keys.toSet(), hasLength(100));
    expect(
        keys,
        everyElement(matches(RegExp(
            r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'))));
  });
  testWidgets('A late search cannot replace the verified recipient',
      (tester) async {
    final service = _Recipients();
    await tester.pumpWidget(ProviderScope(
        overrides: [
          supabaseServiceProvider.overrideWithValue(service),
          recipientsProvider.overrideWith((ref) async => const []),
          cryptoWithdrawalsProvider.overrideWith((ref) async => const []),
          platformSettingsProvider
              .overrideWith((ref) async => const PlatformSettingsModel()),
        ],
        child: MaterialApp(
            theme: AppTheme.lightTheme(useGoogleFonts: false),
            home: const SendToSafiUserScreen())));
    await tester.pump();
    final field = find.byWidgetPredicate((w) =>
        w is TextField && w.decoration?.hintText == 'SafiTag, Email or Phone');
    Future<void> lookup(String query) async {
      await tester.enterText(field, query);
      await tester.pump();
      await tester.ensureVisible(find.text('Find'));
      await tester.tap(find.text('Find'));
      await tester.pump();
    }

    await lookup('first');
    await lookup('second');
    service.pending['second']!
        .complete({'full_name': 'Second User', 'safipay_tag': 'second'});
    await tester.pump();
    service.pending['first']!
        .complete({'full_name': 'First User', 'safipay_tag': 'first'});
    await tester.pump();
    expect(find.text('Second User'), findsOneWidget);
    expect(find.text('First User'), findsNothing);
    await tester.enterText(field, 'third');
    await tester.pump();
    expect(find.text('Second User'), findsNothing);
    await lookup('fourth');
    await tester.pumpWidget(const SizedBox());
    service.pending['fourth']!.complete(null);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
