// ==============================================================================
// SAFIPAY INPUT VALIDATORS
// File: lib/core/validators/app_validators.dart
// ==============================================================================

class AppValidators {
  AppValidators._();

  static String? requiredField(String? value, {String label = 'This field'}) {
    if (value == null || value.trim().isEmpty) {
      return '$label is required';
    }
    return null;
  }

  static String? email(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Email address is required';
    }
    final regex = RegExp(r'^[\w\.-]+@([\w-]+\.)+[\w-]{2,}$');
    if (!regex.hasMatch(value.trim())) {
      return 'Enter a valid email address';
    }
    return null;
  }

  static String? password(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password is required';
    }
    if (value.length < 8) {
      return 'Password must be at least 8 characters';
    }
    if (!RegExp(r'[a-z]').hasMatch(value)) {
      return 'Include at least one lowercase letter';
    }
    if (!RegExp(r'[A-Z]').hasMatch(value)) {
      return 'Include at least one uppercase letter';
    }
    if (!RegExp(r'[0-9]').hasMatch(value)) {
      return 'Include at least one digit';
    }
    if (!RegExp(r'[^A-Za-z0-9]').hasMatch(value)) {
      return 'Include at least one special symbol (e.g. !@#\$%)';
    }
    return null;
  }

  static String? phone(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Phone number is required';
    }
    final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 7) {
      return 'Enter a valid phone number';
    }
    return null;
  }

  static String? positiveAmount(String? value, {double min = 0.01}) {
    final parsed = double.tryParse(value?.trim() ?? '');
    if (parsed == null || parsed < min) {
      return 'Enter an amount of at least \$${min.toStringAsFixed(2)}';
    }
    return null;
  }

  static String? cardNumber16(String? value) {
    final digits = (value ?? '').replaceAll(RegExp(r'\s+'), '');
    if (digits.length != 16 || !RegExp(r'^\d{16}$').hasMatch(digits)) {
      return 'Enter a valid 16-digit Visa card number';
    }
    return null;
  }
}
