// ==============================================================================
// SAFIPAY CURRENCY & DATE FORMATTERS
// File: lib/core/utils/formatters.dart
// ==============================================================================

import 'package:intl/intl.dart';
import '../../app/localization/app_localizations.dart';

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

  static const List<String> _faMonths = [
    'جنوری',
    'فبروری',
    'مارچ',
    'اپریل',
    'می',
    'جون',
    'جولای',
    'اگست',
    'سپتمبر',
    'اکتبر',
    'نومبر',
    'دسامبر',
  ];

  static const List<String> _psMonths = [
    'جنوري',
    'فبروري',
    'مارچ',
    'اپریل',
    'مې',
    'جون',
    'جولای',
    'اګست',
    'سپتمبر',
    'اکتوبر',
    'نومبر',
    'دسمبر',
  ];

  static String _localizedMonthDayYear(DateTime dt) {
    final code = AppLocalizations.currentLocale;
    if (code == 'fa_af') {
      return '${dt.day} ${_faMonths[dt.month - 1]} ${dt.year}';
    }
    if (code == 'ps') {
      return '${dt.day} ${_psMonths[dt.month - 1]} ${dt.year}';
    }
    return DateFormat('MMM d, yyyy').format(dt);
  }

  static String shortDate(String? iso) {
    if (iso == null || iso.isEmpty) return AppLocalizations.tr('Just now');
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return iso;
    final hhmm = DateFormat('HH:mm').format(dt);
    return '${_localizedMonthDayYear(dt)} • $hhmm';
  }

  static String dateOnly(String? iso) {
    if (iso == null || iso.isEmpty) return '-';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return iso;
    return _localizedMonthDayYear(dt);
  }

  static String timeOnly(String? iso) {
    if (iso == null || iso.isEmpty) return '';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return '';
    return DateFormat('HH:mm').format(dt);
  }

  static String dayBucketLabel(String? iso) {
    if (iso == null || iso.isEmpty) return AppLocalizations.tr('Today');
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return AppLocalizations.tr('Recent');
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(dt.year, dt.month, dt.day);
    final diff = today.difference(target).inDays;
    if (diff == 0) return AppLocalizations.tr('Today');
    if (diff == 1) return AppLocalizations.tr('Yesterday');
    return _localizedMonthDayYear(dt);
  }

  static String maskPan(String last4) => '•••• •••• •••• $last4';
}
