// ==============================================================================
// SAFIPAY INPUT VALIDATORS
// File: lib/core/validators/app_validators.dart
// ==============================================================================

import 'package:safipay_app/app/localization/app_localizations.dart';
import 'package:safipay_app/core/utils/payment_amount.dart';
class AppValidators {
  AppValidators._();

  static String? requiredField(String? value, {String label = 'This field'}) {
    if (value == null || value.trim().isEmpty) {
      return AppLocalizations.localizeSystemMessage('$label is required');
    }
    return null;
  }

  static String? email(String? value) {
    if (value == null || value.trim().isEmpty) {
      return AppLocalizations.tr('Email address is required');
    }
    final regex = RegExp(r'^[\w\.-]+@([\w-]+\.)+[\w-]{2,}$');
    if (!regex.hasMatch(value.trim())) {
      return AppLocalizations.tr('Enter a valid email address');
    }
    return null;
  }

  static String? password(String? value) {
    if (value == null || value.isEmpty) {
      return AppLocalizations.tr('Password is required');
    }
    if (value.length < 8) {
      return AppLocalizations.tr('Password must be at least 8 characters');
    }
    if (!RegExp(r'[a-z]').hasMatch(value)) {
      return AppLocalizations.tr('Include at least one lowercase letter');
    }
    if (!RegExp(r'[A-Z]').hasMatch(value)) {
      return AppLocalizations.tr('Include at least one uppercase letter');
    }
    if (!RegExp(r'[0-9]').hasMatch(value)) {
      return AppLocalizations.tr('Include at least one digit');
    }
    if (!RegExp(r'[^A-Za-z0-9]').hasMatch(value)) {
      return AppLocalizations.tr('Include at least one special symbol (e.g. !@#\$%)');
    }
    return null;
  }

  static String? phone(String? value) {
    if (value == null || value.trim().isEmpty) {
      return AppLocalizations.tr('Phone number is required');
    }
    final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 7) {
      return AppLocalizations.tr('Enter a valid phone number');
    }
    return null;
  }

  static String? positiveAmount(String? value, {double min = 0.01, int decimals = 2}) {
    final parsed = parsePaymentAmount(value, decimals: decimals);
    if (parsed == null || parsed < min) {
      return AppLocalizations.localizeSystemMessage(
        'Enter an amount of at least \$${min.toStringAsFixed(2)}',
      );
    }
    return null;
  }

  static String? cardNumber16(String? value) {
    final digits = (value ?? '').replaceAll(RegExp(r'\s+'), '');
    if (digits.length != 16 || !RegExp(r'^\d{16}$').hasMatch(digits)) {
      return AppLocalizations.tr('Enter a valid 16-digit Visa card number');
    }
    return null;
  }

  /// KTAP Latin cardholder name rule:
  /// - Max 26 chars after accent normalization (äöüÄÖÜ preserved)
  /// - Only Latin letters, digits, äöüÄÖÜ, spaces, and / - ^ . ' )
  /// - Rejects ß, Ø, Æ, (, Arabic/Persian/Cyrillic/non-Latin scripts
  static String? ktapCardholderName(String? value) {
    final normalized = normalizeKtapName(value ?? '');
    if (normalized.isEmpty) {
      return 'Cardholder name is required in Latin characters';
    }
    if (RegExp(r'[ßøØæÆ(]').hasMatch(value ?? '')) {
      return 'Name contains unsupported characters (ß, Ø, Æ, or left parenthesis)';
    }
    if (!RegExp(r"^[A-Za-z0-9äöüÄÖÜ /\-\^.\')]+$").hasMatch(normalized)) {
      return 'Cardholder name accepts Latin letters only (Persian/Arabic/non-Latin scripts are rejected)';
    }
    if (normalized.length > 26) {
      return 'Cardholder name must be at most 26 characters (${normalized.length}/26)';
    }
    return null;
  }

  static String normalizeKtapName(String raw) {
    const foldMap = {
      'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'å': 'a',
      'Á': 'A', 'À': 'A', 'Â': 'A', 'Ã': 'A', 'Å': 'A',
      'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
      'É': 'E', 'È': 'E', 'Ê': 'E', 'Ë': 'E',
      'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i',
      'Í': 'I', 'Ì': 'I', 'Î': 'I', 'Ï': 'I',
      'ó': 'o', 'ò': 'o', 'ô': 'o', 'õ': 'o',
      'Ó': 'O', 'Ò': 'O', 'Ô': 'O', 'Õ': 'O',
      'ú': 'u', 'ù': 'u', 'û': 'u',
      'Ú': 'U', 'Ù': 'U', 'Û': 'U',
      'ñ': 'n', 'Ñ': 'N', 'ç': 'c', 'Ç': 'C',
    };
    final trimmed = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    final buf = StringBuffer();
    for (final rune in trimmed.runes) {
      final ch = String.fromCharCode(rune);
      buf.write(foldMap[ch] ?? ch);
    }
    return buf.toString();
  }

  /// KTAP subscriber digits rule: 4 to 15 digits, NO +, country code, spaces, or dashes
  static String? ktapSubscriberPhone(String? value) {
    final v = (value ?? '').trim();
    if (!RegExp(r'^\d{4,15}$').hasMatch(v)) {
      return 'Enter 4–15 subscriber digits only (no + or country code)';
    }
    return null;
  }
}
