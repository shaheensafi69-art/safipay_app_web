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
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'app/constants/app_config.dart';
import 'app/theme/app_theme.dart';

const String _webPublicEnv = '''
SUPABASE_URL=https://ooggxsdzislttjgktqxq.supabase.co
SUPABASE_PUBLISHABLE_KEY=sb_publishable_K9o4dwcnqjfaeoIxplnVIg_x-IbKyVx
SUPABASE_ANON_KEY=eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im9vZ2d4c2R6aXNsdHRqZ2t0cXhxIiwicm9sZSI6ImFub24iLCJpYXQiOjE3Nzg0NDExNTMsImV4cCI6MjA5NDAxNzE1M30.7jBG09gmNET4eU6q9j-rrbyYV3iIL16Bq0DNWyG5mb0
SAFIPAY_API_BASE_URL=https://adminpanelmanage.safipay.net
KTAP_API_BASE_URL=https://virtual.ktap.io/api/partner/v1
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
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        systemNavigationBarColor: AppColors.surface,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
    );
  }

  // Load environment variables (Web uses strictly non-secret public configuration in memory)
  try {
    if (kIsWeb) {
      dotenv.testLoad(fileInput: _webPublicEnv);
    } else {
      await dotenv.load(fileName: '.env');
    }
  } catch (_) {}

  // Initialize Supabase Client
  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    publishableKey: AppConfig.supabasePublishableKey.isNotEmpty
        ? AppConfig.supabasePublishableKey
        : AppConfig.supabaseAnonKey,
  );

  runApp(
    const ProviderScope(
      child: SafiPayApp(),
    ),
  );
}
