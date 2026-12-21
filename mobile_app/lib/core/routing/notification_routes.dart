/// Routes accepted from notification payloads. Unknown destinations stay in the
/// notification detail view so stale server links cannot open an empty screen.
class NotificationRoutes {
  static const _routes = {
    '/home',
    '/transactions',
    '/notifications',
    '/account/appeal',
    '/account/requests',
    '/support',
    '/profile/personal-information',
    '/profile/security/login-activity',
    '/cards',
    '/profile',
  };

  static String? destination(String? raw, {String? title, String? type}) {
    if (type?.toUpperCase() == 'ACCOUNT_FROZEN') return '/account/appeal';
    final heading = (title ?? '').toLowerCase();
    if (heading.contains('account') &&
        (heading.contains('frozen') || heading.contains('restrict'))) {
      return '/account/appeal';
    }
    final path = raw?.trim();
    return _routes.contains(path) ? path : null;
  }
}
