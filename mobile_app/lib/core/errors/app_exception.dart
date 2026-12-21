// ==============================================================================
// SAFIPAY ERROR HANDLING & EXCEPTIONS (LOCALIZED)
// File: lib/core/errors/app_exception.dart
// ==============================================================================

import '../../app/localization/app_localizations.dart';

class AppException implements Exception {
  final String message;
  final String? code;

  const AppException(this.message, {this.code});

  @override
  String toString() => AppLocalizations.localizeSystemMessage(message);

  static String readable(Object error) {
    var text = error.toString();
    if (text.startsWith('Exception: ')) {
      text = text.replaceFirst('Exception: ', '');
    } else if (text.contains('AuthException(')) {
      final match = RegExp(r'message:\s*([^,\)]+)').firstMatch(text);
      if (match != null) text = match.group(1) ?? text;
    }
    return AppLocalizations.localizeSystemMessage(text);
  }
}
