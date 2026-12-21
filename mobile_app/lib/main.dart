// ==============================================================================
// SAFIPAY MOBILE APPLICATION: MAIN ENTRY POINT
// Target: Flutter for iOS & Android
// Visual Identity: Premium Light Emerald Banking (English Only)
// ==============================================================================

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'app/constants/app_config.dart';
import 'app/theme/app_theme.dart';
import 'core/notifications/push_notification_service.dart';
import 'firebase_options.dart';

const String _webPublicEnv = '''
SUPABASE_URL=https://ooggxsdzislttjgktqxq.supabase.co
SUPABASE_PUBLISHABLE_KEY=sb_publishable_K9o4dwcnqjfaeoIxplnVIg_x-IbKyVx
KYC_UPLOAD_API_URL=https://safipay-kyc-r2-upload.shaheensafi09.workers.dev/v1
SAFIPAY_API_BASE_URL=https://adminpanelmanage.safipay.net
STRIPE_PUBLISHABLE_KEY=pk_live_51TVYvgHSGmJUtsTTaP8jCiE3bR6KDKQaVT5Wm0R7CQkQAu1t7W9vkIOaEAZ5tKKJuB4hfA8TlMNDvDhP7RBFfsSe00SXyYj3NU
KTAP_API_BASE_URL=https://virtual.ktap.io/api/partner/v1
KTAP_API_KEY=SERVER_MANAGED
DEFAULT_CARD_ISSUANCE_FEE_USD=8.00
DEFAULT_MIN_INITIAL_LOAD_USD=10.00
DEFAULT_TOPUP_FEE_PERCENT=3.25
DEFAULT_VISA_DIRECT_FEE_PERCENT=3.50
DEFAULT_FX_MARKUP_PERCENT=0.75
INACTIVITY_DAYS_LIMIT=60
INACTIVITY_MIN_VOLUME_USD=200.00
''';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Light-mode status bar and navigation bar styling
  if (!kIsWeb) {
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        systemNavigationBarColor: AppColors.surface,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
    );
  }

  // Use only public client configuration. Server credentials must never enter a mobile/web bundle.
  try {
    dotenv.testLoad(fileInput: _webPublicEnv);
  } catch (_) {}

  // Initialize Stripe SDK for native Card, Google Pay, and Apple Pay sheets.
  if (!kIsWeb && AppConfig.stripePublishableKey.isNotEmpty) {
    try {
      Stripe.publishableKey = AppConfig.stripePublishableKey;
      Stripe.merchantIdentifier = 'merchant.net.safipay.app';
      await Stripe.instance.applySettings();
    } catch (error) {
      debugPrint('Stripe initialization warning: $error');
    }
  }

  // Initialize Supabase Client
  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    publishableKey: AppConfig.supabasePublishableKey.isNotEmpty
        ? AppConfig.supabasePublishableKey
        : AppConfig.supabaseAnonKey,
  );

  // Initialize Firebase & Push Notifications for Android, iOS, and Web.
  if (kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS) {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      await PushNotificationService.instance.initialize();
    } catch (error, stack) {
      debugPrint(
          'Push notifications are not configured on this device: $error');
      debugPrintStack(stackTrace: stack);
    }
  }

  runApp(
    const ProviderScope(
      child: SafiPayApp(),
    ),
  );
}
