// ==============================================================================
// SAFIPAY LOCALIZATION (ENGLISH PRIMARY, EXTENSIBLE ARCHITECTURE)
// File: lib/app/localization/app_localizations.dart
// ==============================================================================

class AppLocalizations {
  AppLocalizations._();

  static const String currentLocale = 'en';

  static const Map<String, String> en = {
    'appName': 'SafiPay',
    'tagline': 'Your Money. Your World.',
    'welcomeSubtitle': 'A simpler way to manage your digital payments and virtual Visa cards.',
    'getStarted': 'Get Started',
    'alreadyHaveAccount': 'I Already Have an Account',
    'home': 'Home',
    'cards': 'Cards',
    'profile': 'Profile',
    'totalBalance': 'Total Balance',
    'addFunds': 'Add Funds',
    'send': 'Send',
    'receive': 'Receive',
    'recentActivity': 'Recent Activity',
    'verifyIdentity': 'Verify Your Identity',
    'mandatoryNotice': '60-Day Minimum Activity Policy',
  };

  static String t(String key) => en[key] ?? key;
}
