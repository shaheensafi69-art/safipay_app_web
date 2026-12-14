// ==============================================================================
// SAFIPAY MOBILE APPLICATION: MAIN ENTRY POINT
// Target: Flutter for iOS & Android
// Visual Identity: Premium Light Emerald Banking (English Only)
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'app/constants/app_config.dart';
import 'app/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Light-mode status bar and navigation bar styling
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: AppColors.surface,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  // Load environment variables (.env)
  try {
    await dotenv.load(fileName: '.env');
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
