// ==============================================================================
// SAFIPAY CURRENCY & DATE FORMATTERS
// File: lib/core/utils/formatters.dart
// ==============================================================================

import 'package:intl/intl.dart';

class AppFormatters {
  AppFormatters._();

  static final NumberFormat _usdFormat = NumberFormat.currency(
    symbol: '\$',
    decimalDigits: 2,
  );

  static String usd(num amount) => _usdFormat.format(amount);

  static String assetAmount(num amount, String symbol) {
    if (symbol == 'USD') return usd(amount);
    return '${amount.toStringAsFixed(2)} $symbol';
  }

  static String shortDate(String? iso) {
    if (iso == null || iso.isEmpty) return 'Just now';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return iso;
    return DateFormat('MMM d, yyyy • HH:mm').format(dt);
  }

  static String dateOnly(String? iso) {
    if (iso == null || iso.isEmpty) return '-';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return iso;
    return DateFormat('MMM d, yyyy').format(dt);
  }

  static String maskPan(String last4) => '•••• •••• •••• $last4';
}
