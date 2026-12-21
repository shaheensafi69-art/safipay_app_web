import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safipay_app/core/security/account_notice_status.dart';
import 'package:safipay_app/features/account_notices/account_notices.dart';

void main() {
  testWidgets('dashboard notice appears only for active restrictions', (tester) async {
    final status = AccountNoticeStatus.instance;
    status.update(frozen: false, pending: false);
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: HomeAccountNotice())));
    expect(find.text('Account restricted'), findsNothing);
    status.update(frozen: true, reason: 'Review required');
    await tester.pump();
    expect(find.text('Account restricted'), findsOneWidget);
    expect(find.text('View details & appeal'), findsOneWidget);
    expect(status.permits('/account/appeal'), isTrue);
    expect(status.permits('/cards'), isFalse);
    status.update(frozen: false, pending: false);
    await tester.pump();
    expect(find.text('Account restricted'), findsNothing);
  });
}
