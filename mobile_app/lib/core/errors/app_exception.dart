// ==============================================================================
// SAFIPAY ERROR HANDLING & EXCEPTIONS
// File: lib/core/errors/app_exception.dart
// ==============================================================================

class AppException implements Exception {
  final String message;
  final String? code;

  const AppException(this.message, {this.code});

  @override
  String toString() => message;

  static String readable(Object error) {
    final text = error.toString();
    if (text.startsWith('Exception: ')) {
      return text.replaceFirst('Exception: ', '');
    }
    if (text.contains('AuthException(')) {
      final match = RegExp(r'message:\s*([^,\)]+)').firstMatch(text);
      if (match != null) return match.group(1) ?? text;
    }
    return text;
  }
}
