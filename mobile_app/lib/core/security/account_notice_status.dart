import 'package:flutter/foundation.dart';

/// Account notices are shared by the router and the home dashboard.
class AccountNoticeStatus extends ChangeNotifier {
  AccountNoticeStatus._();
  static final instance = AccountNoticeStatus._();

  bool frozen = false;
  bool pending = false;
  String? reason;

  void update({bool? frozen, bool? pending, String? reason}) {
    final nextFrozen = frozen ?? this.frozen;
    final nextPending = pending ?? this.pending;
    if (this.frozen == nextFrozen &&
        this.pending == nextPending &&
        this.reason == reason) {
      return;
    }
    this.frozen = nextFrozen;
    this.pending = nextPending;
    this.reason = reason;
    notifyListeners();
  }

  bool permits(String path) =>
      !frozen ||
      path == '/home' ||
      path == '/transactions' ||
      path == '/notifications' ||
      path.startsWith('/notifications/') ||
      path == '/profile' ||
      path.startsWith('/profile/') ||
      path.startsWith('/security/') ||
      path == '/account/appeal' ||
      path == '/account/requests' ||
      path == '/support' ||
      path.startsWith('/support/') ||
      path.startsWith('/auth/');
}
