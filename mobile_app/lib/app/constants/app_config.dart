// ==============================================================================
// SAFIPAY APP CONFIGURATION & ENVIRONMENT CONSTANTS
// File: lib/app/constants/app_config.dart
// ==============================================================================

import 'package:flutter_dotenv/flutter_dotenv.dart';

class AppConfig {
  AppConfig._();

  static const String appName = 'SafiPay';
  static const String companyName = 'SAFI INTERNATIONAL CAPITAL LTD';
  static const String tagline = 'Your Money. Your World.';

  static String get supabaseUrl =>
      dotenv.env['SUPABASE_URL'] ?? 'https://ooggxsdzislttjgktqxq.supabase.co';

  static String get supabaseAnonKey => dotenv.env['SUPABASE_ANON_KEY'] ?? '';

  static String get supabasePublishableKey =>
      dotenv.env['SUPABASE_PUBLISHABLE_KEY'] ??
      'sb_publishable_K9o4dwcnqjfaeoIxplnVIg_x-IbKyVx';

  // SafiPay Digital Commerce Database (Public Client Keys Only)
  static String get commerceSupabaseUrl =>
      dotenv.env['COMMERCE_SUPABASE_URL'] ??
      'https://oosbsewjmxguzdsvszkx.supabase.co';

  static String get commerceSupabasePublishableKey =>
      dotenv.env['COMMERCE_SUPABASE_PUBLISHABLE_KEY'] ??
      'sb_publishable_DG5bcGvzqMvaHkOLaTQmTw_X8VphgOi';

  // Upload grants and binary uploads are handled by the Cloudflare Worker;
  // Supabase remains the auth/database provider and never stores KYC files.
  static String get kycUploadApiUrl =>
      dotenv.env['KYC_UPLOAD_API_URL'] ??
      'https://safipay-kyc-r2-upload.shaheensafi09.workers.dev/v1';

  // Cloudflare R2 Private Vault
  static String get r2AccountId => dotenv.env['R2_ACCOUNT_ID'] ?? '';
  static String get r2BucketName =>
      dotenv.env['R2_BUCKET_NAME'] ?? 'safipay-kyc-vault';
  static String get r2S3Endpoint =>
      dotenv.env['R2_S3_ENDPOINT'] ??
      (r2AccountId.isNotEmpty
          ? 'https://$r2AccountId.r2.cloudflarestorage.com'
          : '');
  static String get r2AccessKeyId => dotenv.env['R2_ACCESS_KEY_ID'] ?? '';
  static String get r2SecretAccessKey =>
      dotenv.env['R2_SECRET_ACCESS_KEY'] ?? '';

  // Ktap B2B Card Issuing (All authenticated KTAP calls go through SafiPay backend)
  static String get backendApiBaseUrl =>
      dotenv.env['SAFIPAY_API_BASE_URL'] ??
      'https://adminpanelmanage.safipay.net';

  static String get ktapBaseUrl =>
      dotenv.env['KTAP_API_BASE_URL'] ??
      dotenv.env['KTAP_BASE_URL'] ??
      'https://virtual.ktap.io/api/partner/v1';

  static String get ktapApiKey =>
      dotenv.env['KTAP_API_KEY'] ?? 'SERVER_MANAGED';

  static String get stripePublishableKey =>
      dotenv.env['STRIPE_PUBLISHABLE_KEY'] ?? '';

  // Telegram Support Bot (reads active multi-admin IDs from DB + .env)
  static String get telegramBotToken => dotenv.env['TELEGRAM_BOT_TOKEN'] ?? '';

  static List<String> get telegramAdminChatIds {
    final raw = dotenv.env['TELEGRAM_ADMIN_CHAT_IDS'] ?? '5195615040';
    return raw
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  static bool get isKtapSimulationMode =>
      ktapApiKey.startsWith('PENDING_') ||
      ktapApiKey.startsWith('REPLACE_') ||
      ktapApiKey.trim().isEmpty;

  // Fallback Business Parameters (Authoritative values come from Supabase platform_settings)
  static double get defaultCardIssuanceFee =>
      double.tryParse(dotenv.env['DEFAULT_CARD_ISSUANCE_FEE_USD'] ?? '8.00') ??
      8.00;

  static double get defaultMinInitialLoad =>
      double.tryParse(dotenv.env['DEFAULT_MIN_INITIAL_LOAD_USD'] ?? '10.00') ??
      10.00;

  static double get defaultTopupFeePercent =>
      double.tryParse(dotenv.env['DEFAULT_TOPUP_FEE_PERCENT'] ?? '3.25') ??
      3.25;

  static double get defaultVisaDirectFeePercent =>
      double.tryParse(
          dotenv.env['DEFAULT_VISA_DIRECT_FEE_PERCENT'] ?? '3.50') ??
      3.50;

  static int get inactivityDaysLimit =>
      int.tryParse(dotenv.env['INACTIVITY_DAYS_LIMIT'] ?? '60') ?? 60;

  static double get inactivityMinVolume =>
      double.tryParse(dotenv.env['INACTIVITY_MIN_VOLUME_USD'] ?? '200.00') ??
      200.00;
}
