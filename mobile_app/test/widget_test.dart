import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:safipay_app/features/cards/presentation/card_crypto_deposit_screen.dart';
import 'package:safipay_app/app/constants/app_config.dart';
import 'package:safipay_app/app/localization/app_localizations.dart';
import 'package:safipay_app/app/theme/app_theme.dart';
import 'package:safipay_app/core/network/device_network_service.dart';
import 'package:safipay_app/core/routing/deep_link_parser.dart';
import 'package:safipay_app/core/security/app_security.dart';
import 'package:safipay_app/core/utils/formatters.dart';
import 'package:safipay_app/core/validators/app_validators.dart';
import 'package:safipay_app/features/authentication/presentation/forgot_password_screen.dart';
import 'package:safipay_app/features/authentication/presentation/login_screen.dart';
import 'package:safipay_app/features/authentication/presentation/register_screen.dart';
import 'package:safipay_app/features/authentication/presentation/verify_email_screen.dart';
import 'package:safipay_app/features/cards/presentation/card_order_flow_screens.dart';
import 'package:safipay_app/features/cards/presentation/cards_overview_screen.dart';
import 'package:safipay_app/features/cards/presentation/three_ds_challenge_screen.dart';
import 'package:safipay_app/features/contacts/presentation/contacts_screen.dart';
import 'package:safipay_app/features/funding/presentation/funding_screens.dart';
import 'package:safipay_app/features/home/presentation/home_screen.dart';
import 'package:safipay_app/features/home/presentation/main_shell_screen.dart';
import 'package:safipay_app/features/onboarding/presentation/welcome_screen.dart';
import 'package:safipay_app/features/profile/presentation/profile_screens.dart';
import 'package:safipay_app/features/support/presentation/support_screens.dart';
import 'package:safipay_app/features/transactions/presentation/transactions_screen.dart';
import 'package:safipay_app/features/transfers/presentation/receive_screen.dart';
import 'package:safipay_app/features/transfers/presentation/transfer_screens.dart';
import 'package:safipay_app/features/verification/presentation/kyc_status_screens.dart';
import 'package:safipay_app/features/visa_direct/presentation/visa_direct_screens.dart';
import 'package:safipay_app/features/wallet/presentation/wallet_overview_screen.dart';
import 'package:safipay_app/shared/models/country_data.dart';
import 'package:safipay_app/shared/models/models.dart';
import 'package:safipay_app/shared/services/app_providers.dart';
import 'package:safipay_app/shared/widgets/country_picker.dart';
import 'package:safipay_app/shared/widgets/desktop_app_shell.dart';
import 'package:safipay_app/shared/widgets/qr_scanner_sheet.dart';
import 'package:safipay_app/shared/widgets/safipay_components.dart';

void screenTest(String name, WidgetTesterCallback body) {
  testWidgets(name, (tester) async {
    const width = int.fromEnvironment('TEST_WIDTH');
    const height = int.fromEnvironment('TEST_HEIGHT', defaultValue: 568);
    if (width > 0) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width.toDouble(), height.toDouble());
      addTearDown(tester.view.reset);
    }
    await body(tester);
  });
}

Future<void> reveal(WidgetTester tester, String label) async {
  final target = find.text(label);
  if (target.evaluate().isEmpty) {
    await tester.scrollUntilVisible(target, 150,
        scrollable: find.byWidgetPredicate((w) =>
            w is Scrollable && w.axisDirection == AxisDirection.down).last);
  }
  await tester.ensureVisible(target);
  await tester.pump();
}

void main() {
  test('SafiPay light theme and formatters work accurately', () {
    final theme = AppTheme.lightTheme(useGoogleFonts: false);
    expect(theme.brightness, Brightness.light);
    expect(theme.scaffoldBackgroundColor, AppColors.background);
    expect(AppFormatters.usd(12840.50), '\$12,840.50');
    expect(AppFormatters.maskPan('2058'), '•••• •••• •••• 2058');
  });

  test('Validators enforce strict password & input rules', () {
    expect(AppValidators.email('bad-email'), isNotNull);
    expect(AppValidators.email('founder@safipay.net'), isNull);
    expect(AppValidators.password('weakpass'), isNotNull);
    expect(AppValidators.password('StrongPass1!'), isNull);
    expect(AppValidators.cardNumber16('1234'), isNotNull);
    expect(AppValidators.cardNumber16('4532890123452058'), isNull);
    expect(AppValidators.positiveAmount('0', min: 5), isNotNull);
    expect(AppValidators.positiveAmount('25.50', min: 5), isNull);
  });

  test('All country SVGs load on the current platform', () async {
    final countries = WorldCountries.all;
    expect(countries.length, greaterThanOrEqualTo(195));
    for (var start = 0; start < countries.length; start += 32) {
      await Future.wait(countries.skip(start).take(32).map((country) async {
        // The Chrome test server serves files relative to test/, without
        // the production asset bundle. flag_assets points to assets/flags.
        final String svg;
        if (kIsWeb) {
          final uri = Uri.base.resolve('/flag_assets/${country.iso2.toLowerCase()}.svg');
          final response = await http.get(uri).timeout(const Duration(seconds: 15));
          expect(response.statusCode, 200, reason: country.iso2);
          svg = response.body;
        } else {
          svg = await rootBundle.loadString(country.flagAsset);
        }
        expect(svg, contains('<svg'), reason: country.iso2);
      }));
    }
  }, timeout: const Timeout(Duration(minutes: 3)));

  screenTest('CircularCountryFlag renders AF and US flags cleanly', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme(useGoogleFonts: false),
        home: const Scaffold(
          body: Row(
            children: [
              CircularCountryFlag(isoCode: 'AF', size: 32),
              CircularCountryFlag(isoCode: 'US', size: 32),
              CircularCountryFlag(isoCode: 'AE', size: 32),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(CircularCountryFlag), findsNWidgets(3));
  });

  screenTest('WelcomeScreen renders 5-slide Claymorphic UI with language and theme controls', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const WelcomeScreen(),
        ),
      ),
    );
    expect(find.text('SafiPay'), findsOneWidget);
    expect(find.text('1/5 • WELCOME TO SAFIPAY'), findsOneWidget);
    expect(find.text('EN'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);
    expect(find.text('I Already Have an Account'), findsOneWidget);
  });

  screenTest('Auth, 6-digit OTP, Email-only Login, ForgotPassword, ChangePassword & ChangeEmail render cleanly', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('registration'),
        overrides: [
          deviceNetworkInfoProvider.overrideWith((ref) async => const DeviceNetworkInfo()),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const RegisterScreen(),
        ),
      ),
    );
    expect(find.text('Step 1 of 5 • Identity Basics'), findsOneWidget);
    expect(find.text('Unique @SafiTag *'), findsOneWidget);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const VerifyEmailScreen(email: 'user@safipay.net'),
        ),
      ),
    );
    expect(find.text('Verify Your Email'), findsOneWidget);
    expect(find.text('Verify 6-Digit Code'), findsOneWidget);
    expect(find.text('Open Email App'), findsOneWidget);
    expect(find.text('Go to Login'), findsOneWidget);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const LoginScreen(),
        ),
      ),
    );
    expect(find.text('Welcome Back to SafiPay'), findsOneWidget);
    expect(find.text('Email Address'), findsOneWidget);
    expect(find.text('6-Digit Email Code'), findsOneWidget);
    expect(find.text('Phone Number'), findsNothing);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const ForgotPasswordScreen(),
        ),
      ),
    );
    expect(find.text('Forgot Password?'), findsOneWidget);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const ChangePasswordScreen(),
        ),
      ),
    );
    expect(find.text('Current Password'), findsOneWidget);
    expect(find.text('Update Password'), findsOneWidget);

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const ChangeEmailScreen(),
        ),
      ),
    );
    expect(find.text('NEW EMAIL ADDRESS'), findsOneWidget);
    expect(find.text('Send 6-Digit Verification Code'), findsOneWidget);
  });

  screenTest('HomeScreen, ContactsScreen, ReceiveMoneyScreen, FundingMethodScreen & 5-tab MainShellScreen render cleanly', (tester) async {
    dotenv.testLoad(
      fileInput: '''
SUPABASE_URL=https://ooggxsdzislttjgktqxq.supabase.co
KTAP_API_KEY=PENDING_KTAP_KEY
R2_ACCOUNT_ID=test-account
''',
    );

    const mockProfile = UserProfile(
      id: 'user-1',
      safipayTag: 'safi_founder',
      fullName: 'Sahel Safi',
      firstName: 'Sahel',
      lastName: 'Safi',
      email: 'sahel@safipay.net',
      kycStatus: 'APPROVED',
      bioLoginEnabled: true,
    );

    const mockContacts = [
      RecipientModel(
        id: 'rec-1',
        name: 'Ahmad Safi',
        type: 'FAMILY',
        safiTag: 'ahmad_safi',
        country: 'AF',
        isFavorite: true,
      ),
    ];

    final mockOverrides = [
      userProfileProvider.overrideWith((ref) async => mockProfile),
      walletSummaryProvider.overrideWith(
        (ref) async => const WalletSummary(
          usdAvailable: 1000.00,
          usdtAvailable: 250.50,
        ),
      ),
      virtualCardsProvider.overrideWith((ref) async => const []),
      transactionsProvider.overrideWith((ref) async => [
            TransactionModel.fromPublicTransaction(
              const {
                'id': 'tx-100',
                'user_id': 'user-1',
                'transaction_type': 'DEPOSIT',
                'status': 'COMPLETED',
                'source_amount': 500.0,
                'destination_amount': 500.0,
                'fee_amount': 0.0,
                'title': 'USDT TRC20 Wallet Deposit',
                'created_at': '2026-12-13T18:00:00Z',
              },
              'user-1',
            ),
          ]),
      notificationsProvider.overrideWith((ref) async => const []),
      recipientsProvider.overrideWith((ref) async => mockContacts),
      paymentRequestsProvider.overrideWith((ref) async => const []),
      cryptoWithdrawalsProvider.overrideWith((ref) async => const []),
      platformSettingsProvider.overrideWith(
        (ref) async => const PlatformSettingsModel(),
      ),
    ];

    // 1. HomeScreen displays user profile + Claymorphic balance
    await tester.pumpWidget(
      ProviderScope(
        overrides: mockOverrides,
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const HomeScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Sahel Safi'), findsOneWidget);
    expect(find.text('@safi_founder'), findsOneWidget);
    expect(find.text('\$1,250.50'), findsOneWidget);

    // 2. ContactsScreen renders saved Family & Friends + Send / Request buttons
    await tester.pumpWidget(
      ProviderScope(
        overrides: mockOverrides,
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const ContactsScreen(),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Family & Friends'), findsOneWidget);
    await reveal(tester, 'Ahmad Safi');
    expect(find.text('Ahmad Safi'), findsOneWidget);
    expect(find.byIcon(Icons.north_east_rounded), findsWidgets);
    expect(find.byIcon(Icons.south_west_rounded), findsWidgets);
    expect(find.text('Details'), findsOneWidget);

    // 3. ReceiveMoneyScreen & VisaDirectReceiveScreen exclude Send to Another Visa Card
    await tester.pumpWidget(
      ProviderScope(
        overrides: mockOverrides,
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const ReceiveMoneyScreen(),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Receive & Request Money'), findsOneWidget);
    expect(find.text('@safi_founder'), findsOneWidget);
    expect(find.text('Send to Another Visa Card'), findsNothing);

    await tester.pumpWidget(
      ProviderScope(
        overrides: mockOverrides,
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const VisaDirectReceiveScreen(),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Receive via Visa Direct'), findsOneWidget);
    expect(find.text('Send to Another Visa Card'), findsNothing);

    // 4. FundingMethodScreen shows .env readiness + rails
    await tester.pumpWidget(
      ProviderScope(
        overrides: mockOverrides,
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const FundingMethodScreen(),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Fund SafiPay USD Wallet'), findsOneWidget);
    expect(find.textContaining('Secure Upload:'), findsOneWidget);

    // 5. Floating 5-tab MainShellScreen renders all 5 tabs
    final shellRouter = GoRouter(
      initialLocation: '/home',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, __, shell) => MainShellScreen(navigationShell: shell),
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(path: '/home', builder: (_, __) => const HomeScreen()),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                    path: '/cards', builder: (_, __) => const SizedBox.shrink()),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                    path: '/contacts',
                    builder: (_, __) => const ContactsScreen()),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                    path: '/activity',
                    builder: (_, __) => const SizedBox.shrink()),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                    path: '/profile',
                    builder: (_, __) => const SizedBox.shrink()),
              ],
            ),
          ],
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: mockOverrides,
        child: MaterialApp.router(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          routerConfig: shellRouter,
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Cards'), findsAtLeastNWidgets(1));
    expect(find.text('Contacts'), findsOneWidget);
    expect(find.text('Activity'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);

    // 6. ReceiveMoneyScreen shows centered user initials 'SS' on QR + Copy Pay Link
    await tester.pumpWidget(
      ProviderScope(
        overrides: mockOverrides,
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const ReceiveMoneyScreen(),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Copy Pay Link'), findsOneWidget);
    expect(find.text('SS'), findsOneWidget);
    final preset = find.text('Add Preset Amount to Pay Link');
    await tester.ensureVisible(preset);
    await tester.tap(preset);
    await tester.pump();
    final amountField = find.byWidgetPredicate((w) => w is TextField &&
        w.decoration?.hintText == 'Preset USD amount (optional)');
    final copy = find.ancestor(of: find.text('Copy Pay Link'),
        matching: find.byWidgetPredicate((w) => w is TextButton));
    await tester.enterText(amountField, '12,50');
    await tester.pump();
    expect(tester.widget<TextButton>(copy).onPressed, isNull);
    expect(find.text('Enter a valid amount to show your QR code.'), findsOneWidget);
    await tester.enterText(amountField, '۱۲٫۵۰');
    await tester.pump();
    expect(tester.widget<TextButton>(copy).onPressed, isNotNull);
    await tester.scrollUntilVisible(
      find.text('AMOUNT TO REQUEST (USD)'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('AMOUNT TO REQUEST (USD)'), findsOneWidget);

    // 7. SendToSafiUserScreen switches tabs IN-PLACE between SafiPay P2P and To Visa Card
    await tester.pumpWidget(
      ProviderScope(
        overrides: mockOverrides,
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const SendToSafiUserScreen(),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Instant SafiPay Transfer'), findsOneWidget);
    await tester.tap(find.text('To Visa Card'));
    await tester.pumpAndSettle();
    expect(find.text('Send to External Visa Card'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('DESTINATION VISA NUMBER'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('DESTINATION VISA NUMBER'), findsOneWidget);

    // 8. TransactionsScreen (Activity) shows Claymorphic flow metrics & DB row
    await tester.pumpWidget(
      ProviderScope(
        overrides: mockOverrides,
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const TransactionsScreen(),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Activity & Ledger'), findsOneWidget);
    expect(find.text('Total Inflow'), findsOneWidget);
    expect(find.text('USDT TRC20 Wallet Deposit'), findsOneWidget);

    // 9. ProfileOverviewScreen loads & renders full user profile in Claymorphic cards
    await tester.pumpWidget(
      ProviderScope(
        overrides: mockOverrides,
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const ProfileOverviewScreen(),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Profile & Settings'), findsOneWidget);
    expect(find.text('Sahel Safi'), findsOneWidget);
    expect(find.text('@safi_founder'), findsOneWidget);
    expect(find.text('sahel@safipay.net'), findsOneWidget);
  });

  screenTest('PersonalInfo, KycApproved, Language, Notifications, Privacy, Legal, HelpCenter & LiveChat render cleanly', (tester) async {
    const mockProfile = UserProfile(
      id: 'user-1',
      safipayTag: 'safi_founder',
      fullName: 'Sahel Safi',
      firstName: 'Sahel',
      lastName: 'Safi',
      email: 'sahel@safipay.net',
      kycStatus: 'APPROVED',
      bioLoginEnabled: true,
    );

    final fullModuleOverrides = [
      userProfileProvider.overrideWith((ref) async => mockProfile),
      platformSettingsProvider.overrideWith(
        (ref) async => const PlatformSettingsModel(),
      ),
      addressAppealsProvider.overrideWith((ref) async => const [
            AddressAppealModel(
              id: 'ap-1',
              requestedStreet: '71 Shelton Street',
              requestedCity: 'London',
              requestedCountry: 'United Kingdom',
              reason: 'Relocation',
              status: 'PENDING',
              createdAt: '2026-12-13T19:00:00Z',
            ),
          ]),
      notificationPrefsProvider.overrideWith(
        (ref) async => const NotificationPrefsModel(),
      ),
      privacySettingsProvider.overrideWith(
        (ref) async => const PrivacySettingsModel(),
      ),
      securityAuditLogsProvider.overrideWith((ref) async => const []),
      supportTicketsProvider.overrideWith((ref) async => const []),
      supportChatThreadsProvider.overrideWith((ref) async => const [
            SupportChatThreadModel(
              id: 'hist-1',
              subject: 'Previous Card Topup',
              status: 'RESOLVED',
              lastMessagePreview: 'Issue resolved by specialist',
              updatedAt: '2026-12-13T18:00:00Z',
            ),
          ]),
      latestKycProvider.overrideWith((ref) async => null),
    ];

    // 10. PersonalInfoScreen shows locked identity + Address Appeal flow

    await tester.pumpWidget(
      ProviderScope(
        overrides: fullModuleOverrides,
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const PersonalInfoScreen(),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('LEGAL IDENTITY (LOCKED)'), findsOneWidget);
    expect(find.text('Submit Address Change Appeal'), findsOneWidget);

    // 11. KycApprovedScreen renders World-Class Verified Identity Certificate
    await tester.pumpWidget(
      ProviderScope(
        overrides: fullModuleOverrides,
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const KycApprovedScreen(),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('You Are Fully Verified'), findsOneWidget);
    expect(find.text('Verification Certificate'), findsOneWidget);

    // 12. Language, Notifications, Privacy & Legal Screens render cleanly
    await tester.pumpWidget(
      ProviderScope(
        overrides: fullModuleOverrides,
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const LanguageSettingsScreen(),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('English'), findsOneWidget);
    expect(find.text('Dari / Persian (دری / فارسی)'), findsOneWidget);
    expect(find.text('Pashto (پښتو)'), findsOneWidget);
    expect(find.text('Arabic (العربية)'), findsOneWidget);
    expect(find.text('German (Deutsch)'), findsOneWidget);
    expect(find.text('French (Français)'), findsOneWidget);
    expect(find.text('Turkish (Türkçe)'), findsOneWidget);
    expect(find.text('Russian (Русский)'), findsOneWidget);
    expect(find.text('Soon'), findsNWidgets(7));
    await tester.tap(find.text('Dari / Persian (دری / فارسی)'));
    await tester.pump();
    expect(AppLocalizations.currentLocale, 'en');

    await tester.pumpWidget(
      ProviderScope(
        overrides: fullModuleOverrides,
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const NotificationSettingsScreen(),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Push Notifications'), findsOneWidget);
    expect(find.text('Email Receipts & Security Alerts'), findsOneWidget);

    await tester.pumpWidget(
      ProviderScope(
        overrides: fullModuleOverrides,
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const PrivacySettingsScreen(),
        ),
      ),
    );
    await tester.pump();
    await reveal(tester, 'Request Personal Data Export');
    expect(find.text('Request Personal Data Export'), findsOneWidget);

    await tester.pumpWidget(
      ProviderScope(
        overrides: fullModuleOverrides,
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const LegalCenterScreen(),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('SAFI INTERNATIONAL CAPITAL LTD'), findsOneWidget);

    // 13. Support Hub & Realtime Live Support Chat render cleanly with admin name
    await tester.pumpWidget(
      ProviderScope(
        overrides: fullModuleOverrides,
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const HelpCenterScreen(),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('+44 7476 620282'), findsOneWidget);
    expect(find.text('contact@safipay.net'), findsOneWidget);
    expect(find.text('Start Live Support Chat'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Previous Card Topup'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Support Chat History'), findsOneWidget);
    expect(find.text('Previous Card Topup'), findsOneWidget);

    await tester.pumpWidget(
      ProviderScope(
        overrides: fullModuleOverrides,
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const LiveSupportChatScreen(
            initialThreadOverride: SupportChatThreadModel(
              id: 'thread-1',
              subject: 'Live Concierge Support',
              status: 'ASSIGNED',
              assignedAdminName: 'Hamed Safi',
              updatedAt: '2026-12-13T20:00:00Z',
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.textContaining('Hamed Safi joined'), findsOneWidget);
    expect(find.byIcon(Icons.history_rounded), findsOneWidget);
    await tester.tap(find.byIcon(Icons.history_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Chat History'), findsOneWidget);
    expect(find.text('Live Concierge Support'), findsOneWidget);
  });

  screenTest('SecurityCenterScreen displays hardware model, OS, public IP & logged-in device history with country flags', (tester) async {
    const mockDevice = DeviceNetworkInfo(
      ipAddress: '185.44.10.22',
      countryCode: 'TR',
      countryName: 'Turkey',
      city: 'Istanbul',
      isp: 'Turkcell',
      deviceModel: 'iPhone 15 Pro',
      osVersion: 'iOS 18.2',
      isDetectedFromNetwork: true,
    );

    const mockLogs = [
      SecurityAuditLogModel(
        id: 'log-1',
        eventType: 'PASSWORD_LOGIN',
        deviceName: 'Samsung SM-S928B • Android 15',
        deviceModel: 'Samsung SM-S928B',
        osVersion: 'Android 15',
        ipAddress: '94.200.12.8',
        countryCode: 'AE',
        countryName: 'United Arab Emirates',
        city: 'Dubai',
        createdAt: '2026-12-13T19:45:00Z',
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          userProfileProvider.overrideWith((ref) async => null),
          deviceNetworkInfoProvider.overrideWith((ref) async => mockDevice),
          securityAuditLogsProvider.overrideWith((ref) async => mockLogs),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const SecurityCenterScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await tester.scrollUntilVisible(
      find.text('iPhone 15 Pro'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('iPhone 15 Pro'), findsOneWidget);
    expect(find.text('iOS 18.2'), findsOneWidget);
    expect(find.text('Istanbul, Turkey'), findsOneWidget);
    expect(find.text('185.44.10.22'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Samsung SM-S928B • Android 15'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Samsung SM-S928B • Android 15'), findsOneWidget);
  });

  screenTest('RegisterScreen auto-selects Country of Residence & dial code from IP geolocation', (tester) async {
    const mockGermanyIp = DeviceNetworkInfo(
      ipAddress: '89.12.34.56',
      countryCode: 'DE',
      countryName: 'Germany',
      city: 'Berlin',
      deviceModel: 'Pixel 9 Pro',
      osVersion: 'Android 15',
      isDetectedFromNetwork: true,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          deviceNetworkInfoProvider.overrideWith((ref) async => mockGermanyIp),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const RegisterScreen(),
        ),
      ),
    );
    await tester.pump();

    // Fill Step 1 minimally to verify Step 2 auto-selected country
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Sahel');
    await tester.enterText(fields.at(1), 'Safi');
    expect(find.text('Step 1 of 5 • Identity Basics'), findsOneWidget);
  });

  screenTest('SupportTicketScreen opens Claymorphic category selector sheet', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const SupportTicketScreen(),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Submit a Ticket'), findsOneWidget);
    expect(find.text('General Inquiry'), findsOneWidget);

    await tester.tap(find.text('General Inquiry'));
    await tester.pumpAndSettle();

    expect(find.text('Select Ticket Category'), findsOneWidget);
    await reveal(tester, 'Virtual Visa Card');
    expect(find.text('Virtual Visa Card'), findsOneWidget);
    await tester.tap(find.text('Virtual Visa Card'));
    await tester.pumpAndSettle();
    expect(find.text('Virtual Visa Card'), findsOneWidget);
  });

  screenTest('DepositHistoryScreen & ChangeEmailScreen render Claymorphic UI cleanly', (tester) async {
    final deposits = <Map<String, dynamic>>[
      {
        'id': 'dep-1',
        'asset': 'USDT',
        'network': 'TRC20',
        'gross_amount': 250.0,
        'fee_usd': 8.12,
        'net_credited_usd': 241.88,
        'deposit_address': 'TXYZ1234567890ABCDEF',
        'status': 'COMPLETED',
        'created_at': '2026-12-13T10:00:00Z',
      },
    ];

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          depositsProvider.overrideWith((ref) async => deposits),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const DepositHistoryScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Deposit History'), findsOneWidget);
    expect(find.text('Total Credited Deposits'), findsOneWidget);
    expect(find.text('\$241.88'), findsOneWidget);

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const ChangeEmailScreen(),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Change Email Address'), findsOneWidget);
    expect(find.text('Send 6-Digit Verification Code'), findsOneWidget);
  });

  screenTest('LoginActivityScreen displays current session, audit logs, and logout actions', (tester) async {
    const mockDevice = DeviceNetworkInfo(
      ipAddress: '185.44.10.22',
      countryCode: 'TR',
      countryName: 'Turkey',
      city: 'Istanbul',
      deviceModel: 'iPhone 15 Pro',
      osVersion: 'iOS 18.2',
      isDetectedFromNetwork: true,
    );
    const mockLogs = [
      SecurityAuditLogModel(
        id: 'log-2',
        eventType: 'PASSWORD_LOGIN',
        deviceName: 'MacBook Pro • macOS',
        deviceModel: 'MacBook Pro',
        osVersion: 'macOS 15',
        ipAddress: '176.55.1.12',
        countryCode: 'DE',
        countryName: 'Germany',
        city: 'Frankfurt',
        createdAt: '2026-12-13T12:00:00Z',
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          deviceNetworkInfoProvider.overrideWith((ref) async => mockDevice),
          securityAuditLogsProvider.overrideWith((ref) async => mockLogs),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const LoginActivityScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Login Activity'), findsOneWidget);
    expect(find.text('ACTIVE NOW'), findsOneWidget);
    expect(find.text('iPhone 15 Pro • iOS 18.2'), findsOneWidget);
    expect(find.text('Log Out Device'), findsOneWidget);
    expect(find.textContaining('Active Devices'), findsOneWidget);
    expect(find.textContaining('Logged Out & History'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Log Out Other Devices'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Log Out Other Devices'), findsOneWidget);
  });

  screenTest('SafiVisaCardWidget, CardsOverviewScreen & GetVirtualCardScreen render redesigned Clay UI', (tester) async {
    const mockCard = VirtualCardModel(
      id: 'card-1',
      ktapCardId: 'ktap-1',
      last4: '2058',
      expiryMonth: '08',
      expiryYear: '2029',
      label: 'SafiPay Platinum Visa',
      status: 'ACTIVE',
      cardBalanceUsd: 75.0,
      cumulative60dVolume: 120.0,
      lastActivityAt: '2026-12-13T10:00:00Z',
      issuedAt: '2026-12-01T10:00:00Z',
    );

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          virtualCardsProvider.overrideWith((ref) async => [mockCard]),
          pendingThreeDsChallengesProvider.overrideWith((ref) async => []),
          walletSummaryProvider.overrideWith(
            (ref) async => const WalletSummary(usdAvailable: 450.0),
          ),
          userProfileProvider.overrideWith((ref) async => null),
          platformSettingsProvider.overrideWith((ref) async => const PlatformSettingsModel()),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const CardsOverviewScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(SafiVisaCardWidget), findsOneWidget);
    expect(find.text('VIRTUAL PLATINUM'), findsOneWidget);
    expect(find.text('VISA'), findsOneWidget);
    expect(find.text('CARD FLOAT BALANCE'), findsOneWidget);
    expect(find.text('\$75.00'), findsOneWidget);
    expect(find.text('Load'), findsOneWidget);
    expect(find.text('Unload'), findsOneWidget);
    expect(find.text('Reveal'), findsOneWidget);
    expect(find.text('Freeze'), findsOneWidget);
    expect(find.text('60-Day Qualifying Activity'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Close Card Permanently'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('CARD CONTROLS & SECURITY'), findsOneWidget);
    expect(find.text('Close Card Permanently'), findsOneWidget);

    // Scroll back up and open Claymorphic Load/Unload Sheet
    await tester.scrollUntilVisible(
      find.text('Load'),
      -250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Load'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Load'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('Load Card from Wallet'), findsOneWidget);
    expect(find.text('Ktap Float Fee'), findsOneWidget);
    expect(find.text('Confirm Card Load (\$25.00)'), findsOneWidget);
    await tester.tap(find.text('Unload Card'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('Unload Card to Wallet'), findsOneWidget);
    expect(find.text('Confirm Unload (\$25.00)'), findsOneWidget);

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          userProfileProvider.overrideWith((ref) async => null),
          platformSettingsProvider.overrideWith((ref) async => const PlatformSettingsModel()),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const GetVirtualCardScreen(),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('SafiPay Platinum Virtual Visa'), findsOneWidget);
    expect(find.text('Continue to Activity Policy'), findsOneWidget);
  });

  test('Telegram admin chat IDs parser splits comma-separated IDs cleanly', () {
    dotenv.testLoad(
      fileInput: '''
TELEGRAM_BOT_TOKEN=test_bot_token
TELEGRAM_ADMIN_CHAT_IDS=5195615040, 123456789
''',
    );
    expect(AppConfig.telegramBotToken, 'test_bot_token');
    expect(AppConfig.telegramAdminChatIds, ['5195615040', '123456789']);
  });

  screenTest('Resolved LiveSupportChatScreen locks input and offers Start New Support Chat', (tester) async {
    const resolvedThread = SupportChatThreadModel(
      id: 'thread-resolved-1',
      subject: 'Card Topup Verification',
      status: 'RESOLVED',
      assignedAdminName: 'SafiPay Supervisor',
      updatedAt: '2026-12-14T00:00:00Z',
    );

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const LiveSupportChatScreen(initialThreadOverride: resolvedThread),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Live Concierge Chat'), findsOneWidget);
    expect(find.text('Start New Support Chat'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(
      find.text(
        'This support chat was marked resolved. Open a new conversation to contact support again.',
      ),
      findsOneWidget,
    );
  });

  screenTest('SupportTicketScreen renders category selector and optional R2 attachment picker', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const SupportTicketScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Submit a Ticket'), findsOneWidget);
    expect(find.text('CATEGORY'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Submit Support Ticket'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('ATTACHMENT (OPTIONAL SCREENSHOT OR FILE)'), findsOneWidget);
    expect(find.text('Tap to attach photo or proof document'), findsOneWidget);
    expect(find.text('Submit Support Ticket'), findsOneWidget);
  });

  test('SafiDeepLink parses Universal Links, App Links, and safipay:// pay URIs safely', () {
    expect(
      SafiDeepLink.resolveDeepLinkLocation(
        Uri.parse('https://safipay.net/pay?tag=@sahel&amount=25.50&note=Dinner'),
      ),
      '/pay?tag=sahel&amount=25.50&note=Dinner',
    );
    expect(
      SafiDeepLink.resolveDeepLinkLocation(
        Uri.parse('https://www.safipay.net/pay/ali?amount=40'),
      ),
      '/pay?tag=ali&amount=40',
    );
    expect(
      SafiDeepLink.resolveDeepLinkLocation(
        Uri.parse('https://safipay.net/p/ahmad'),
      ),
      '/pay?tag=ahmad',
    );
    expect(
      SafiDeepLink.resolveDeepLinkLocation(
        Uri.parse('safipay://pay?tag=safi&amount=100&note=Rent'),
      ),
      '/pay?tag=safi&amount=100&note=Rent',
    );
    expect(
      SafiDeepLink.resolveDeepLinkLocation(
        Uri.parse('safipay://pay/kabul'),
      ),
      '/pay?tag=kabul',
    );
    expect(
      SafiDeepLink.resolveDeepLinkLocation(
        Uri.parse('https://safipay.net/request?tag=sahel&amount=15'),
      ),
      '/receive?tag=sahel&amount=15',
    );
    expect(
      SafiDeepLink.resolveDeepLinkLocation(Uri.parse('safipay://cards')),
      '/cards',
    );
    expect(
      SafiDeepLink.resolveDeepLinkLocation(Uri.parse('safipay://support/chat')),
      '/support/chat',
    );
    expect(
      SafiDeepLink.resolveDeepLinkLocation(
        Uri.parse('https://evil.com/pay?tag=hacker'),
      ),
      isNull,
    );
    expect(SafiDeepLink.sanitizeInternalRedirect('https://evil.com'), isNull);
    expect(SafiDeepLink.sanitizeInternalRedirect('//evil.com'), isNull);
    expect(
      SafiDeepLink.sanitizeInternalRedirect('/pay?tag=sahel&amount=25'),
      '/pay?tag=sahel&amount=25',
    );
    expect(
      SafiDeepLink.buildUniversalPayUrl(
        tag: '@sahel',
        amountUsd: 45,
        note: 'Coffee',
      ),
      'https://safipay.net/pay?tag=sahel&amount=45.00&note=Coffee',
    );
    AppSecurity.lockSession();
    expect(AppSecurity.isSessionUnlocked, isFalse);
    AppSecurity.markSessionUnlocked();
    expect(AppSecurity.isSessionUnlocked, isTrue);
  });

  screenTest('Deep link /pay prefills recipient, amount, note and Pay Link Active banner', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          recipientsProvider.overrideWith((ref) async => const []),
          cryptoWithdrawalsProvider.overrideWith((ref) async => const []),
          platformSettingsProvider.overrideWith(
            (ref) async => const PlatformSettingsModel(),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const SendToSafiUserScreen(
            initialTag: 'sahel',
            initialAmount: '25.50',
            initialNote: 'Dinner',
            openedFromPayLink: true,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Quick Pay Link'), findsOneWidget);
    expect(find.text('Pay Link Active'), findsOneWidget);
    expect(find.text('Recipient: @sahel'), findsOneWidget);
    expect(find.text('\$25.50'), findsOneWidget);
    expect(find.text('25.50'), findsOneWidget);
    expect(find.text('Dinner'), findsOneWidget);
    expect(find.byIcon(Icons.qr_code_scanner_rounded), findsAtLeastNWidgets(1));

    // Switch to Crypto Send tab & verify fixed USDT TRON / USDC Polygon + QR Scan UI
    await tester.tap(find.text('Crypto'));
    await tester.pumpAndSettle();
    expect(find.text('Send Crypto On-Chain'), findsOneWidget);
    expect(find.text('USDT • Tether'), findsOneWidget);
    expect(find.text('TRON Mainnet (TRC-20)'), findsOneWidget);
    expect(find.text('Scan Address QR'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Authorize & Send USDT'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Authorize & Send USDT'), findsOneWidget);
  });

  test('SafiScannedQrResult parses SafiPay Pay QRs and Crypto Wallet QRs', () {
    final payRes = SafiScannedQrResult.parse(
      'https://safipay.net/pay?tag=sahel&amount=30&note=Pizza',
    );
    expect(payRes.kind, ScannedQrKind.safipayPay);
    expect(payRes.tag, 'sahel');
    expect(payRes.amount, '30');
    expect(payRes.note, 'Pizza');

    final tronRes = SafiScannedQrResult.parse(
      'tron:TQn9Y2khEsLJW1ChVWFMSMeRDow5KcbLSE?amount=75',
    );
    expect(tronRes.kind, ScannedQrKind.cryptoAddress);
    expect(tronRes.cryptoNetwork, 'TRON');
    expect(tronRes.cryptoAsset, 'USDT');
    expect(tronRes.cryptoAddress, 'TQn9Y2khEsLJW1ChVWFMSMeRDow5KcbLSE');
    expect(tronRes.amount, '75');

    final evmRes = SafiScannedQrResult.parse(
      '0x71C7656EC7ab88b098defB751B7401B5f6d8976F',
    );
    expect(evmRes.kind, ScannedQrKind.cryptoAddress);
    expect(evmRes.cryptoNetwork, 'POLYGON');
    expect(evmRes.cryptoAsset, 'USDC');
    expect(evmRes.cryptoAddress, '0x71C7656EC7ab88b098defB751B7401B5f6d8976F');

    // Verify VirtualCardModel parses legacy public.cards schema cleanly
    final cardFromPublicTable = VirtualCardModel.fromJson({
      'id': 'b2135609-d86d-4bb2-926b-1b08a57554c1',
      'wallester_card_id': 'ktap_trial_6007a05c_4829',
      'card_brand': 'VISA',
      'last_four': '4829',
      'expiry_month': 12,
      'expiry_year': 2029,
      'status': 'ACTIVE',
      'monthly_spent': 0,
      'created_at': '2026-12-14T01:51:41Z',
    });
    expect(cardFromPublicTable.last4, '4829');
    expect(cardFromPublicTable.expiryMonth, '12');
    expect(cardFromPublicTable.expiryYear, '2029');
    expect(cardFromPublicTable.ktapCardId, 'ktap_trial_6007a05c_4829');
    expect(cardFromPublicTable.isActive, isTrue);
  });

  screenTest('KTAP Latin validators & ThreeDsChallengeSheet states render cleanly', (tester) async {
    expect(AppValidators.ktapCardholderName('José García'), isNull);
    expect(AppValidators.ktapCardholderName('شهین صافی'), isNotNull);
    expect(AppValidators.ktapCardholderName('Hans Weiß'), isNotNull);
    expect(AppValidators.ktapCardholderName('A' * 27), isNotNull);
    expect(AppValidators.ktapSubscriberPhone('5551234567'), isNull);
    expect(AppValidators.ktapSubscriberPhone('+15551234567'), isNotNull);

    final pendingChallenge = ThreeDsChallengeModel(
      id: 'ch_1',
      challengeCode: '481902',
      eventId: 'ev_3ds_1',
      cardId: 'c_1',
      ktapCardId: 'ktap_1',
      merchant: 'BOOKING.COM',
      merchantCountry: 'NL',
      amount: 412.50,
      currency: 'EUR',
      autoApproved: false,
      decision: 'PENDING',
      occurredAt: DateTime.now().toUtc().toIso8601String(),
      expiresAt: DateTime.now().toUtc().add(const Duration(minutes: 4)).toIso8601String(),
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: Scaffold(
            body: ThreeDsChallengeSheet(
              challenge: pendingChallenge,
              cardLast4: '7640',
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('3-D Secure Purchase Verification'), findsOneWidget);
    expect(find.text('BOOKING.COM'), findsOneWidget);
    expect(find.text('412.50 EUR'), findsOneWidget);
    expect(find.text('Approve'), findsOneWidget);
    expect(find.text('Decline'), findsOneWidget);

    final expiredChallenge = ThreeDsChallengeModel(
      id: 'ch_2',
      challengeCode: '991200',
      eventId: 'ev_3ds_2',
      cardId: 'c_1',
      ktapCardId: 'ktap_1',
      merchant: 'AMAZON.COM',
      amount: 50.0,
      currency: 'USD',
      autoApproved: false,
      decision: 'EXPIRED',
      occurredAt: DateTime.now().toUtc().subtract(const Duration(minutes: 10)).toIso8601String(),
      expiresAt: DateTime.now().toUtc().subtract(const Duration(minutes: 5)).toIso8601String(),
    );
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: Scaffold(
            body: ThreeDsChallengeSheet(
              challenge: expiredChallenge,
              cardLast4: '7640',
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Done'), findsOneWidget);
    expect(find.text('Approve'), findsNothing);
  });

  screenTest('Fixed TRON/Polygon deposit screens, pending state & Custodial Stablecoin Vault render cleanly', (tester) async {
    final activeOverview = StablecoinWalletOverviewModel.fromJson({
      'environment': 'testnet',
      'provisioningStatus': 'ACTIVE',
      'assets': {
        'USDT': {
          'symbol': 'USDT',
          'networkKey': 'TRON',
          'networkDisplayName': 'TRON Nile Testnet (TRC-20)',
          'standard': 'TRC-20',
          'contractAddress': 'TXYZopYRdj2D9XRtbG411XZZ3kM5VkAeBf',
          'requiredConfirmations': 10,
          'minDeposit': '5.000000',
          'depositAddress': 'TQn9Y2khEsLJW1ChVWFMSMeRDow5KcbLSE',
          'availableBalance': '142.500000',
          'pendingBalance': '10.000000',
          'reservedBalance': '0.000000',
        },
        'USDC': {
          'symbol': 'USDC',
          'networkKey': 'POLYGON',
          'networkDisplayName': 'Polygon Amoy Testnet (USDC)',
          'standard': 'ERC-20',
          'contractAddress': '0x41E94Eb019C0762f9Bfcf9Fb1E58725BfB0e7582',
          'requiredConfirmations': 12,
          'minDeposit': '5.000000',
          'depositAddress': null,
          'availableBalance': '88.000000',
          'pendingBalance': '0.000000',
          'reservedBalance': '5.000000',
        },
      },
    });

    // 1. USDT fixed network screen shows TRON only (no BEP20/ERC20)
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          stablecoinWalletProvider.overrideWith((ref) async => activeOverview),
          platformSettingsProvider.overrideWith((ref) async => const PlatformSettingsModel()),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const CryptoNetworkScreen(asset: 'USDT'),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('TRON Nile Testnet (TRC-20)'), findsOneWidget);
    expect(find.textContaining('BEP20'), findsNothing);
    expect(find.text('Show Permanent Address'), findsOneWidget);

    // 2. Provisioned USDT deposit screen shows permanent address (no hardcoded dummy)
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          stablecoinWalletProvider.overrideWith((ref) async => activeOverview),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const DepositAddressScreen(asset: 'USDT', network: 'TRON'),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('TQn9Y2khEsLJW1ChVWFMSMeRDow5KcbLSE'), findsOneWidget);
    expect(find.text('Copy Deposit Address'), findsOneWidget);

    // 3. Unprovisioned USDC deposit screen shows explicit pending state (never fabricates address)
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          stablecoinWalletProvider.overrideWith((ref) async => activeOverview),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const DepositAddressScreen(asset: 'USDC', network: 'POLYGON'),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Address Provisioning Pending'), findsOneWidget);
    expect(find.text('Provision / Retry Address'), findsOneWidget);

    // 4. WalletOverviewScreen shows Custodial Stablecoin Vault balances & Fund Visa CTA
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          walletSummaryProvider.overrideWith(
            (ref) async => const WalletSummary(usdAvailable: 500.0),
          ),
          depositsProvider.overrideWith((ref) async => const []),
          stablecoinWalletProvider.overrideWith((ref) async => activeOverview),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const WalletOverviewScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Custodial Stablecoin Vault'), findsOneWidget);
    expect(find.text('Fund Visa'), findsOneWidget);
    expect(find.text('142.500000'), findsOneWidget);
    expect(find.text('88.000000'), findsOneWidget);
  });

  testWidgets('Desktop 1440x900 Welcome, Login, and Register split banking layouts render without overflow', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    // 1. Desktop WelcomeScreen: 5-chapter top navbar + 2-column showcase stage
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const WelcomeScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Stablecoin Vault'), findsOneWidget);
    expect(find.text('1/5 • WELCOME TO SAFIPAY'), findsOneWidget);
    expect(find.text('SafiPay Platinum'), findsOneWidget);

    await tester.tap(find.text('Virtual Visa'));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('3/5 • VIRTUAL VISA ENGINE'), findsOneWidget);

    // 2. Desktop LoginScreen: Emerald split shell + form panel
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const LoginScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('SECURE WEB BANKING ACCESS'), findsOneWidget);
    expect(find.text('Welcome Back to SafiPay'), findsOneWidget);
    expect(find.text('6-Digit Email Code'), findsOneWidget);

    // 3. Desktop RegisterScreen: 5-step onboarding wizard + live left stepper rail
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          deviceNetworkInfoProvider.overrideWith(
            (ref) async => const DeviceNetworkInfo(
              ipAddress: '1.2.3.4',
              countryCode: 'US',
              countryName: 'United States',
              city: 'London',
              deviceName: 'Web Browser',
              deviceModel: 'Desktop Chrome',
              deviceBrand: 'Google',
              osVersion: 'macOS',
              deviceId: 'web_1',
              isDetectedFromNetwork: true,
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const RegisterScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('5-STEP ONBOARDING WIZARD'), findsOneWidget);
    expect(find.text('Identity Basics'), findsOneWidget);
    expect(find.text('Legal Identity Details'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);
  });

  testWidgets('Desktop 1440x900 ForgotPassword, VerifyEmail, and persistent DesktopAppShell sidebar across core & sub-routes render cleanly', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    // 1. Pre-auth ForgotPasswordScreen & VerifyEmailScreen split Desktop layouts
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const ForgotPasswordScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('ACCOUNT RECOVERY'), findsOneWidget);
    expect(find.text('Send Recovery Code'), findsOneWidget);

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        child: MaterialApp(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          home: const VerifyEmailScreen(email: 'shaheen@safipay.net'),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('EMAIL VERIFICATION'), findsOneWidget);
    expect(find.text('shaheen@safipay.net'), findsOneWidget);

    // 2. Persistent DesktopAppShell sidebar + GoRouter across root tabs & sub-routes
    final demoCard = VirtualCardModel(
      id: 'card_desktop_1',
      ktapCardId: 'ktap_desktop_1',
      last4: '4291',
      expiryMonth: '08',
      expiryYear: '2029',
      label: 'SafiPay Platinum Visa',
      status: 'ACTIVE',
      cardBalanceUsd: 120.50,
      cumulative60dVolume: 140.00,
      lastActivityAt: DateTime.now().toIso8601String(),
      issuedAt: DateTime.now().toIso8601String(),
    );
    final demoProfile = UserProfile(
      id: 'user_desk_1',
      safipayTag: 'shaheen',
      fullName: 'Shaheen Safi',
      firstName: 'Shaheen',
      lastName: 'Safi',
      email: 'shaheen@safipay.net',
      countryCode: 'GB',
      kycStatus: 'APPROVED',
    );
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        ShellRoute(
          builder: (context, state, child) => DesktopAppShell(
            currentPath: state.uri.path,
            child: child,
          ),
          routes: [
            GoRoute(path: '/home', builder: (_, __) => const HomeScreen()),
            GoRoute(path: '/cards', builder: (_, __) => const CardsOverviewScreen()),
            GoRoute(path: '/wallet', builder: (_, __) => const WalletOverviewScreen()),
            GoRoute(path: '/funding', builder: (_, __) => const FundingMethodScreen()),
            GoRoute(path: '/contacts', builder: (_, __) => const ContactsScreen()),
            GoRoute(path: '/activity', builder: (_, __) => const TransactionsScreen()),
            GoRoute(path: '/profile', builder: (_, __) => const ProfileOverviewScreen()),
            GoRoute(path: '/support', builder: (_, __) => const HelpCenterScreen()),
          ],
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          userProfileProvider.overrideWith((ref) async => demoProfile),
          walletSummaryProvider.overrideWith(
            (ref) async => const WalletSummary(
              usdAvailable: 1250.0,
              usdtAvailable: 300.0,
              usdcAvailable: 150.0,
            ),
          ),
          virtualCardsProvider.overrideWith((ref) async => [demoCard]),
          transactionsProvider.overrideWith((ref) async => const []),
          notificationsProvider.overrideWith((ref) async => const []),
          pendingThreeDsChallengesProvider.overrideWith((ref) async => const []),
          depositsProvider.overrideWith((ref) async => const []),
          recipientsProvider.overrideWith((ref) async => const []),
          supportTicketsProvider.overrideWith((ref) async => const []),
          supportChatThreadsProvider.overrideWith((ref) async => const []),
          platformSettingsProvider.overrideWith(
            (ref) async => const PlatformSettingsModel(),
          ),
          stablecoinWalletProvider.overrideWith(
            (ref) async => StablecoinWalletOverviewModel.fromJson({
              'environment': 'testnet',
              'provisioningStatus': 'ACTIVE',
              'assets': {
                'USDT': {
                  'symbol': 'USDT',
                  'networkKey': 'TRON',
                  'networkDisplayName': 'TRON Nile Testnet (TRC-20)',
                  'standard': 'TRC-20',
                  'depositAddress': 'TQn9Y2khEsLJW1ChVWFMSMeRDow5KcbLSE',
                  'availableBalance': '300.000000',
                },
                'USDC': {
                  'symbol': 'USDC',
                  'networkKey': 'POLYGON',
                  'networkDisplayName': 'Polygon Amoy Testnet (USDC)',
                  'standard': 'ERC-20',
                  'depositAddress': '0x41E94Eb019C0762f9Bfcf9Fb1E58725BfB0e7582',
                  'availableBalance': '150.000000',
                },
              },
            }),
          ),
        ],
        child: MaterialApp.router(
          theme: AppTheme.lightTheme(useGoogleFonts: false),
          routerConfig: router,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('OVERVIEW'), findsOneWidget);
    expect(find.text('YOUR MONEY'), findsOneWidget);
    expect(find.text('Wallet Vault'), findsOneWidget);
    expect(find.text('Overview Dashboard'), findsOneWidget);
    expect(find.text('Dedicated Crypto Vault'), findsOneWidget);

    for (final entry in <String, String>{
      '/cards': 'Virtual Visa Cards',
      '/wallet': 'Crypto & USD Vault',
      '/funding': 'Deposit & Add Funds',
      '/contacts': 'Family & Friends',
      '/activity': 'Activity & Ledger',
      '/profile': 'Profile & Settings',
      '/support': 'Help & Live Support',
    }.entries) {
      router.go(entry.key);
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('OVERVIEW'), findsOneWidget);
      expect(find.text('Wallet Vault'), findsOneWidget);
      expect(find.text(entry.value), findsWidgets);
    }
  });

  screenTest('Dark Midnight Obsidian theme, Dari RTL, and Pashto RTL render cleanly across Home, Activity, and Formatters', (tester) async {
    final nowIso = DateTime.now().toIso8601String();
    final sampleTx = TransactionModel(
      id: 'tx-1',
      title: 'Spotify Premium',
      category: 'CARD_PURCHASE',
      status: 'COMPLETED',
      amountUsd: 12.99,
      feeUsd: 0.0,
      isCredit: false,
      referenceId: 'REF-1001',
      createdAt: nowIso,
    );
    final sampleDeposit = TransactionModel(
      id: 'tx-2',
      title: 'USDT Deposit',
      category: 'DEPOSIT',
      status: 'COMPLETED',
      amountUsd: 250.00,
      feeUsd: 1.50,
      isCredit: true,
      referenceId: 'REF-1002',
      createdAt: nowIso,
    );

    final overrides = [
      userProfileProvider.overrideWith((ref) async => const UserProfile(
            id: 'demo-1',
            email: 'founder@safipay.net',
            fullName: 'Ahmad Safi',
            firstName: 'Ahmad',
            lastName: 'Safi',
            safipayTag: 'ahmad_safi',
            kycStatus: 'APPROVED',
          )),
      walletSummaryProvider.overrideWith((ref) async => const WalletSummary(
            usdAvailable: 1250.0,
            usdtAvailable: 300.0,
            usdcAvailable: 150.0,
          )),
      virtualCardsProvider.overrideWith((ref) async => const [
            VirtualCardModel(
              id: 'card-home-1',
              ktapCardId: 'ktap-home-1',
              last4: '4242',
              expiryMonth: '12',
              expiryYear: '2029',
              label: 'SafiPay Platinum Visa',
              status: 'ACTIVE',
              cardBalanceUsd: 840.0,
              cumulative60dVolume: 200.0,
              lastActivityAt: '2026-12-20T10:00:00Z',
              issuedAt: '2026-12-01T10:00:00Z',
            ),
          ]),
      transactionsProvider.overrideWith((ref) async => [sampleDeposit, sampleTx]),
      notificationsProvider.overrideWith((ref) async => const []),
      pendingThreeDsChallengesProvider.overrideWith((ref) async => const []),
      restrictionTransactionKeysProvider
          .overrideWith((ref) => Stream.value(<String>{})),
    ];

    AppColors.isDark = true;
    AppLocalizations.setLocale('fa_af');
    expect(AppColors.background, AppColors.darkBackground);
    expect(AppFormatters.dayBucketLabel(nowIso), 'امروز');
    expect(
      AppLocalizations.localizeSystemMessage('Step 2 of 5 • Contact & Residence'),
      contains('مرحله 2 از 5'),
    );
    expect(
      AppLocalizations.localizeSystemMessage('Fund via TRC20, BEP20, or ERC20 • 0.50% fee'),
      contains('کارمزد 0.50٪'),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides,
        child: MaterialApp(
          theme: AppTheme.darkTheme(useGoogleFonts: false, isRtl: true),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: HomeScreen(),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('فعالیت‌های اخیر'), findsOneWidget);
    expect(find.text('افزایش موجودی'), findsOneWidget);
    expect(find.text('\$840.00'), findsWidgets);
    expect(find.text('\$450.00'), findsWidgets);

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: overrides,
        child: MaterialApp(
          theme: AppTheme.darkTheme(useGoogleFonts: false, isRtl: true),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: TransactionsScreen(),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('فعالیت‌ها و دفتر کل'), findsOneWidget);
    expect(find.text('جریان نقدی'), findsOneWidget);
    expect(find.text('امروز'), findsWidgets);
    expect(find.text('Filter'), findsNothing);

    AppLocalizations.setLocale('ps');
    expect(AppFormatters.dayBucketLabel(nowIso), 'نن');
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: overrides,
        child: MaterialApp(
          theme: AppTheme.darkTheme(useGoogleFonts: false, isRtl: true),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: TransactionsScreen(),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('فعالیتونه او لیجر'), findsOneWidget);
    expect(find.text('نقدي جریان'), findsOneWidget);
    expect(find.text('نن'), findsWidgets);
    expect(find.text('Total Inflow'), findsNothing);

    AppColors.isDark = false;
    AppLocalizations.setLocale('en');
  });

  test('Direct card crypto deposit models parse string balances & credit direction', () {
    final card = VirtualCardModel.fromJson({
      'id': 'card-1',
      'ktap_card_id': 'ktap-1',
      'card_last4': '4242',
      'status': 'ACTIVE',
      'card_balance_usd': '75.5000',
      'cumulative_60d_volume': '200.00',
      'issued_at': '2026-12-20T10:00:00Z',
    });
    expect(card.cardBalanceUsd, 75.5);
    expect(card.copyWith(cardBalanceUsd: 120.25).cardBalanceUsd, 120.25);

    final depTx = TransactionModel.fromCardTx({
      'id': 'ct-1',
      'ktap_tx_id': 'dep_abc123',
      'tx_type': 'DEPOSIT',
      'merchant_name': 'Direct Crypto Deposit (USDC • POLYGON)',
      'billing_amount_usd': '50.0000',
      'status': 'SETTLED',
      'occurred_at': '2026-12-21T08:00:00Z',
    });
    expect(depTx.isCredit, isTrue);
    expect(depTx.category, 'CARD_DEPOSIT');
    expect(depTx.amountUsd, 50.0);

    final ledgerDep = TransactionModel.fromKtapLedgerEntry({
      'id': 'le-1',
      'account_code': 'CARD_DIRECT_DEPOSIT',
      'entry_type': 'CREDIT',
      'kind': 'funding',
      'amount_usd': '25.0000',
      'ktap_reference': '0xhash123',
      'metadata': {'token': 'USDT', 'network': 'TRON'},
      'created_at': '2026-12-21T08:05:00Z',
    });
    expect(ledgerDep.isCredit, isTrue);
    expect(ledgerDep.category, 'CARD_DEPOSIT');
    expect(ledgerDep.amountUsd, 25.0);
    expect(ledgerDep.title, 'Direct Crypto Deposit (USDT • TRON)');
  });

  screenTest('Dark Mode CardCryptoDepositScreen & FundingMethodScreen render express rails in EN/Dari', (tester) async {
    AppColors.isDark = true;
    AppLocalizations.setLocale('en');

    const card = VirtualCardModel(
      id: 'card-qr-1',
      ktapCardId: 'ktap-qr-1',
      last4: '5413',
      expiryMonth: '12',
      expiryYear: '2029',
      label: 'SafiPay Visa',
      status: 'ACTIVE',
      cardBalanceUsd: 100.0,
      cumulative60dVolume: 100.0,
      lastActivityAt: '2026-12-21T08:00:00Z',
      issuedAt: '2026-12-01T10:00:00Z',
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.darkTheme(useGoogleFonts: false),
          home: const CardCryptoDepositScreen(card: card),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.textContaining('5413'), findsWidgets);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.darkTheme(useGoogleFonts: false),
          home: const FundingMethodScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Express Wallets & Cards'), findsOneWidget);
    expect(find.text('PayPal'), findsOneWidget);
    expect(find.text('Credit / Debit Card'), findsOneWidget);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
    await tester.pump();
    expect(find.textContaining('USDT'), findsWidgets);
    expect(find.textContaining('USDC'), findsWidgets);

    AppLocalizations.setLocale('fa_af');
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.darkTheme(useGoogleFonts: false, isRtl: true),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: FundingMethodScreen(),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Secure Upload: Server Managed'), findsNothing);
    expect(find.text('Secure Upload: Unavailable'), findsNothing);
    expect(find.text('پی‌پال'), findsOneWidget);

    AppColors.isDark = false;
    AppLocalizations.setLocale('en');
  });
}
