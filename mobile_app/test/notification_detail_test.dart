import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safipay_app/core/security/account_notice_status.dart';
import 'package:safipay_app/features/notifications/presentation/notifications_screen.dart';
import 'package:safipay_app/shared/models/models.dart';

void main() {
  test(
      'restricted accounts can access profile settings and notification details',
      () {
    final status = AccountNoticeStatus.instance;
    status.update(frozen: true);
    expect(status.permits('/profile'), isTrue);
    expect(status.permits('/profile/personal-information'), isTrue);
    expect(status.permits('/profile/security'), isTrue);
    expect(status.permits('/notifications/example'), isTrue);
    expect(status.permits('/cards'), isFalse);
    status.update(frozen: false);
  });

  testWidgets('notification opens a full page with its message',
      (tester) async {
    const notice = NotificationItemModel(
      id: 'test',
      category: 'SECURITY',
      title: 'Account temporarily frozen',
      description: 'Please review your account.',
      route: '/home',
      createdAt: '2026-12-16T00:00:00Z',
    );
    await tester.pumpWidget(const MaterialApp(
      home: NotificationDetailScreen(id: 'test', initial: notice),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Account temporarily frozen'), findsOneWidget);
    expect(find.text('Please review your account.'), findsOneWidget);
    expect(find.text('Review restriction & appeal'), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
  });
}
