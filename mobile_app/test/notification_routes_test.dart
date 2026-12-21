import 'package:flutter_test/flutter_test.dart';
import 'package:safipay_app/core/routing/notification_routes.dart';

void main() {
  test('restriction alerts open the appeal page', () {
    expect(NotificationRoutes.destination('/home', type: 'ACCOUNT_FROZEN'),
        '/account/appeal');
    expect(
        NotificationRoutes.destination('/home',
            title: 'Account temporarily frozen'),
        '/account/appeal');
  });
  test('unknown and external routes remain in notification details', () {
    expect(NotificationRoutes.destination('https://example.com'), isNull);
    expect(NotificationRoutes.destination('/missing'), isNull);
    expect(NotificationRoutes.destination('/transactions'), '/transactions');
  });
}
