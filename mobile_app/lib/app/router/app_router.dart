import '../../core/security/account_notice_status.dart';
// ==============================================================================
// SAFIPAY CENTRALIZED ROUTER & ROUTE GUARDS
// File: lib/app/router/app_router.dart
// ==============================================================================

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import '../../core/api/supabase_service.dart';
import '../../core/routing/deep_link_parser.dart';
import '../../core/security/app_security.dart';
import '../../shared/models/models.dart';
import '../../features/splash/presentation/splash_screen.dart';
import '../../features/onboarding/presentation/welcome_screen.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../features/authentication/presentation/register_screen.dart';
import '../../features/authentication/presentation/verify_email_screen.dart';
import '../../features/authentication/presentation/verify_phone_screen.dart';
import '../../features/authentication/presentation/create_pin_screen.dart';
import '../../features/authentication/presentation/enable_biometrics_screen.dart';
import '../../features/authentication/presentation/login_screen.dart';
import '../../features/authentication/presentation/forgot_password_screen.dart';
import '../../features/verification/presentation/kyc_intro_screen.dart';
import '../../features/verification/presentation/kyc_personal_info_screen.dart';
import '../../features/verification/presentation/kyc_document_selection_screen.dart';
import '../../features/verification/presentation/kyc_document_capture_screen.dart';
import '../../features/verification/presentation/kyc_selfie_screen.dart';
import '../../features/verification/presentation/kyc_address_screen.dart';
import '../../features/verification/presentation/kyc_review_submit_screen.dart';
import '../../features/verification/presentation/kyc_status_screens.dart';
import '../../features/home/presentation/main_shell_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/wallet/presentation/wallet_overview_screen.dart';
import '../../features/funding/presentation/funding_screens.dart';
import '../../features/cards/presentation/cards_overview_screen.dart';
import '../../features/cards/presentation/card_order_flow_screens.dart';
import '../../features/cards/presentation/card_transactions_screen.dart';
import '../../features/digital_commerce/data/digital_catalog_service.dart';
import '../../features/digital_commerce/presentation/digital_cards_screen.dart';
import '../../features/digital_commerce/presentation/digital_checkout_screen.dart';
import '../../features/digital_commerce/presentation/digital_product_detail_screen.dart';
import '../../features/digital_commerce/presentation/digital_orders_history_screen.dart';
import '../../features/digital_commerce/presentation/esim_plans_screen.dart';
import '../../features/digital_commerce/presentation/gift_cards_store_screen.dart';
import '../../features/digital_commerce/presentation/mobile_topup_screen.dart';
import '../../features/digital_commerce/presentation/operator_packages_screen.dart';
import '../../features/digital_commerce/presentation/topup_package_detail_screen.dart';
import '../../features/digital_commerce/presentation/travel_esim_screen.dart';
import '../../features/visa_direct/presentation/visa_direct_screens.dart';
import '../../features/transfers/presentation/transfer_screens.dart';
import '../../features/transfers/presentation/receive_screen.dart';
import '../../features/contacts/presentation/contacts_screen.dart';
import '../../features/transactions/presentation/transactions_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/account_notices/account_notices.dart';
import '../../features/profile/presentation/profile_screens.dart';
import '../../features/profile/presentation/account_deletion_screen.dart';
import '../../shared/widgets/desktop_app_shell.dart';
import '../../shared/widgets/kyc_access_gate.dart';
import '../../shared/widgets/app_back_navigation_scope.dart';
import '../../features/support/presentation/support_screens.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();
final _subShellNavigatorKey = GlobalKey<NavigatorState>(
  debugLabel: 'desktopSubShell',
);
final _bankingSubShellKey = GlobalKey<NavigatorState>(
  debugLabel: 'desktopBankingSubShell',
);

class AppRouter {
  AppRouter._();

  static GlobalKey<NavigatorState> get rootNavigatorKey => _rootNavigatorKey;

  static final List<GlobalKey<NavigatorState>> nestedNavigatorKeys =
      AppBackNavigationScope.nestedNavigatorKeys = [
    _bankingSubShellKey,
    _subShellNavigatorKey,
  ];

  static const _publicRoutes = {
    '/splash',
    '/welcome',
    '/onboarding',
    '/auth/register',
    '/auth/login',
    '/auth/verify-email',
    '/auth/verify-phone',
    '/auth/forgot-password',
  };

  static final GoRouter router = GoRouter(
    refreshListenable: AccountNoticeStatus.instance,
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/welcome',
    redirect: (context, state) async {
      final fullUri = state.uri;
      final path = fullUri.path;
      final isAuthed = SupabaseService().isAuthenticated;

      // 1. Auth & Verification Callbacks (safipay://login-callback, https://safipay.net/auth/callback)
      if (SafiDeepLink.isAuthCallbackUri(fullUri)) {
        if (!isAuthed) return '/auth/login';
        return AppSecurity.isSessionUnlocked
            ? (AppSecurity.consumePendingDeepLink() ?? '/home')
            : '/auth/login?unlock=true';
      }

      // 2. Universal / App Link & QR Scanner Routing
      // Handles /pay, /pay/<tag>, /p/<tag>, safipay://pay?..., https://safipay.net/pay?..., /request, etc.
      final resolvedDeepLink = SafiDeepLink.resolveDeepLinkLocation(fullUri);
      if (resolvedDeepLink != null) {
        if (!isAuthed) {
          AppSecurity.setPendingDeepLink(resolvedDeepLink);
          return '/auth/login?redirect=${Uri.encodeComponent(resolvedDeepLink)}';
        }
        if (!AppSecurity.isSessionUnlocked) {
          AppSecurity.setPendingDeepLink(resolvedDeepLink);
          return '/auth/login?unlock=true&redirect=${Uri.encodeComponent(resolvedDeepLink)}';
        }
        final canonicalUri = Uri.parse(resolvedDeepLink);
        final needsRewrite = fullUri.hasScheme ||
            fullUri.path != canonicalUri.path ||
            fullUri.query != canonicalUri.query;
        if (needsRewrite && fullUri.toString() != resolvedDeepLink) {
          return resolvedDeepLink;
        }
        return null;
      }

      final isPublic = _publicRoutes.contains(path);
      if (isAuthed &&
          AppSecurity.isSessionUnlocked &&
          !isPublic &&
          !AccountNoticeStatus.instance.permits(path)) {
        return '/account/appeal';
      }

      if (path == '/welcome' && isAuthed) {
        return '/auth/login?unlock=true';
      }
      if (!isPublic && !isAuthed) {
        return '/auth/login';
      }
      if (kIsWeb && isAuthed && !isPublic && !AppSecurity.isSessionUnlocked) {
        if (path == '/security/create-pin' && !await AppSecurity.isPinSet()) {
          return null;
        }
        return '/auth/login?unlock=true&redirect=${Uri.encodeComponent(fullUri.toString())}';
      }
      return null;
    },
    routes: [
      GoRoute(
          path: '/account/appeal',
          builder: (_, __) => const AccountRestrictionAppealScreen()),
      GoRoute(
          path: '/account/requests',
          builder: (_, __) => const AccountProofRequestsScreen()),
      GoRoute(
        path: '/splash',
        builder: (_, __) => const AppBackNavigationScope(child: SplashScreen()),
      ),
      GoRoute(
        path: '/welcome',
        builder: (_, __) =>
            const AppBackNavigationScope(child: WelcomeScreen()),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (_, __) =>
            const AppBackNavigationScope(child: OnboardingScreen()),
      ),

      // Authentication & Security
      GoRoute(
          path: '/auth/register',
          builder: (_, __) =>
              const AppBackNavigationScope(child: RegisterScreen())),
      GoRoute(
        path: '/auth/login',
        builder: (_, state) => AppBackNavigationScope(
          child: LoginScreen(
            unlockMode: state.uri.queryParameters['unlock'] == 'true',
            redirectTo: state.uri.queryParameters['redirect'],
          ),
        ),
      ),
      GoRoute(
        path: '/auth/verify-email',
        builder: (_, state) => AppBackNavigationScope(
          child: VerifyEmailScreen(
            email: state.uri.queryParameters['email'] ?? '',
            phone: state.uri.queryParameters['phone'] ?? '',
          ),
        ),
      ),
      GoRoute(
        path: '/auth/verify-phone',
        builder: (_, state) => AppBackNavigationScope(
          child: VerifyPhoneScreen(
            phone: state.uri.queryParameters['phone'] ?? '',
          ),
        ),
      ),
      GoRoute(
        path: '/auth/forgot-password',
        builder: (_, __) => const AppBackNavigationScope(
          child: ForgotPasswordScreen(),
        ),
      ),
      // Authenticated Sub-Routes wrapped in unified Desktop Sidebar Shell (>= 900px)
      ShellRoute(
        builder: (context, state, child) => DesktopAppShell(
          currentPath: state.uri.path,
          child: child,
        ),
        routes: [
          ShellRoute(
            navigatorKey: _subShellNavigatorKey,
            builder: (_, __, child) => AppBackNavigationScope(child: child),
            routes: [
              GoRoute(
                path: '/security/create-pin',
                builder: (_, __) => const CreatePinScreen(),
              ),
              GoRoute(
                path: '/security/biometric',
                builder: (_, __) => const EnableBiometricsScreen(),
              ),

              // KYC & Verification Flow
              GoRoute(
                path: '/kyc/introduction',
                builder: (_, __) => const KycIntroScreen(),
              ),
              GoRoute(
                path: '/kyc/personal-information',
                builder: (_, __) => const KycPersonalInfoScreen(),
              ),
              GoRoute(
                path: '/kyc/document-selection',
                builder: (_, __) => const KycDocumentSelectionScreen(),
              ),
              GoRoute(
                path: '/kyc/document-front',
                builder: (_, state) => KycDocumentCaptureScreen(
                  mode: state.uri.queryParameters['mode'] ?? 'front',
                ),
              ),
              GoRoute(
                path: '/kyc/document-back',
                builder: (_, __) =>
                    const KycDocumentCaptureScreen(mode: 'back'),
              ),
              GoRoute(
                path: '/kyc/selfie',
                builder: (_, __) => const KycSelfieScreen(),
              ),
              GoRoute(
                path: '/kyc/address',
                builder: (_, __) => const KycAddressScreen(),
              ),
              GoRoute(
                path: '/kyc/review',
                builder: (_, __) => const KycReviewSubmitScreen(),
              ),
              GoRoute(
                path: '/kyc/pending',
                builder: (_, __) => const KycPendingScreen(),
              ),
              GoRoute(
                path: '/kyc/approved',
                builder: (_, __) => const KycApprovedScreen(),
              ),
              GoRoute(
                path: '/kyc/rejected',
                builder: (_, __) => const KycRejectedScreen(),
              ),
            ],
          ),

          // 5-Tab Floating Claymorphic Shell (Home | Cards | Contacts | Activity | Profile)
          StatefulShellRoute.indexedStack(
            builder: (context, state, navigationShell) {
              return AppBackNavigationScope(
                child: MainShellScreen(navigationShell: navigationShell),
              );
            },
            branches: [
              StatefulShellBranch(
                routes: [
                  GoRoute(
                      path: '/home', builder: (_, __) => const HomeScreen()),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                      path: '/cards',
                      builder: (_, __) => const CardsOverviewScreen()),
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
                    builder: (_, state) => TransactionsScreen(
                      initialSelected: state.extra is TransactionModel
                          ? state.extra as TransactionModel
                          : null,
                    ),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                      path: '/profile',
                      builder: (_, __) => const ProfileOverviewScreen()),
                ],
              ),
            ],
          ),

          // Banking, Wallet, Card Actions, Transfers, Activity, Profile & Support
          // Also wrapped in unified Desktop Sidebar Shell (>= 900px) so ZERO screens lack a sidebar.
          ShellRoute(
            navigatorKey: _bankingSubShellKey,
            builder: (_, __, child) => AppBackNavigationScope(child: child),
            routes: [
              // Digital Commerce Dedicated Storefronts (Top-Up, eSIM, Gift Cards, Detail, Checkout)
              GoRoute(
                  path: '/topup',
                  builder: (_, __) => const KycAccessGate(
                      productName: 'Mobile Top-Up',
                      child: MobileTopUpScreen())),
              GoRoute(
                path: '/topup-operator',
                builder: (_, state) {
                  final extra =
                      (state.extra as Map<String, dynamic>?) ?? const {};
                  return OperatorPackagesScreen(
                    operatorProduct: extra['product'] as DigitalProductItem,
                    packages: (extra['packages'] as List<DigitalPackageOption>?) ??
                        const [],
                    phoneNumber: extra['phoneNumber']?.toString() ?? '',
                    salesEnabled: extra['salesEnabled'] == true,
                  );
                },
              ),
              GoRoute(
                path: '/topup-package',
                builder: (_, state) {
                  final extra =
                      (state.extra as Map<String, dynamic>?) ?? const {};
                  return TopUpPackageDetailScreen(
                    product: extra['product'] as DigitalProductItem,
                    package: extra['package'] as DigitalPackageOption,
                    phoneNumber: extra['phoneNumber']?.toString() ?? '',
                    salesEnabled: extra['salesEnabled'] == true,
                  );
                },
              ),
              GoRoute(
                  path: '/esim',
                  builder: (_, __) => const KycAccessGate(
                      productName: 'Travel eSIM',
                      child: TravelEsimScreen())),
              GoRoute(
                path: '/esim-plans',
                builder: (_, state) {
                  final extra =
                      (state.extra as Map<String, dynamic>?) ?? const {};
                  return EsimPlansScreen(
                    esimProduct: extra['product'] as DigitalProductItem,
                    salesEnabled: extra['salesEnabled'] == true,
                  );
                },
              ),
              GoRoute(
                  path: '/gift-cards',
                  builder: (_, __) => const KycAccessGate(
                      productName: 'Gift Cards & Gaming',
                      child: GiftCardsStoreScreen())),
              GoRoute(
                  path: '/digital-orders',
                  builder: (_, __) => const KycAccessGate(
                      productName: 'My Gift Card Codes',
                      child: DigitalOrdersHistoryScreen(isEsimVault: false))),
              GoRoute(
                  path: '/my-esims',
                  builder: (_, __) => const KycAccessGate(
                      productName: 'My eSIM QR Codes',
                      child: DigitalOrdersHistoryScreen(isEsimVault: true))),
              GoRoute(
                path: '/digital-product',
                builder: (_, state) {
                  final extra =
                      (state.extra as Map<String, dynamic>?) ?? const {};
                  final product = extra['product'] as DigitalProductItem;
                  return DigitalProductDetailScreen(
                    product: product,
                    salesEnabled: extra['salesEnabled'] == true,
                    initialPhone: extra['initialPhone']?.toString(),
                  );
                },
              ),
              GoRoute(
                path: '/digital-checkout',
                builder: (_, state) {
                  final extra =
                      (state.extra as Map<String, dynamic>?) ?? const {};
                  final product = extra['product'] as DigitalProductItem;
                  return DigitalCheckoutScreen(
                    product: product,
                    salesEnabled: extra['salesEnabled'] == true,
                    selectedPackage: extra['package'] as DigitalPackageOption?,
                    quantity: (extra['quantity'] as int?) ?? 1,
                    phoneNumber: extra['phoneNumber']?.toString() ?? '',
                  );
                },
              ),
              GoRoute(
                  path: '/digital-cards',
                  builder: (_, state) => KycAccessGate(
                      productName: 'Gift Cards & Gaming',
                      child: DigitalCardsScreen(
                        initialTab: state.uri.queryParameters['tab'] ?? 'gift_cards',
                      ))),
              GoRoute(
                  path: '/wallet',
                  builder: (_, __) => const KycAccessGate(
                      productName: 'Crypto Wallet',
                      child: WalletOverviewScreen())),
              GoRoute(
                  path: '/funding',
                  builder: (_, __) => const KycAccessGate(
                      productName: 'Crypto Funding',
                      child: FundingMethodScreen())),
              GoRoute(
                  path: '/funding/method',
                  builder: (_, __) => const KycAccessGate(
                      productName: 'Crypto Funding',
                      child: FundingMethodScreen())),
              GoRoute(
                path: '/funding/network',
                builder: (_, state) => KycAccessGate(
                    productName: 'Crypto Funding',
                    child: CryptoNetworkScreen(
                      asset: state.uri.queryParameters['asset'] ?? 'USDT',
                    )),
              ),
              GoRoute(
                path: '/funding/address',
                builder: (_, state) {
                  final asset = (state.uri.queryParameters['asset'] ?? 'USDT')
                      .toUpperCase();
                  final defaultNet = asset == 'USDC' ? 'POLYGON' : 'TRON';
                  return KycAccessGate(
                      productName: 'Crypto Wallet',
                      child: DepositAddressScreen(
                        asset: asset,
                        network:
                            state.uri.queryParameters['network'] ?? defaultNet,
                      ));
                },
              ),
              GoRoute(
                path: '/funding/history',
                builder: (_, __) => const KycAccessGate(
                    productName: 'Crypto Wallet',
                    child: DepositHistoryScreen()),
              ),

              // Virtual Visa Card Order & Management Sub-routes
              GoRoute(
                path: '/cards/order',
                builder: (_, __) => const KycAccessGate(
                    productName: 'Virtual Card', child: GetVirtualCardScreen()),
              ),
              GoRoute(
                path: '/cards/activity-notice',
                builder: (_, __) => const CardActivityNoticeScreen(),
              ),
              GoRoute(
                path: '/cards/order-review',
                builder: (_, __) => const CardOrderSummaryScreen(),
              ),
              GoRoute(
                path: '/cards/details',
                builder: (_, __) => const CardsOverviewScreen(),
              ),
              GoRoute(
                path: '/cards/security',
                builder: (_, __) => const CardsOverviewScreen(),
              ),
              GoRoute(
                path: '/cards/transactions',
                builder: (_, __) => const CardTransactionsScreen(),
              ),

              // Visa Direct
              GoRoute(
                path: '/visa-direct/receive',
                builder: (_, __) => const VisaDirectReceiveScreen(),
              ),
              GoRoute(
                path: '/visa-direct/send',
                builder: (_, __) => const VisaDirectSendScreen(),
              ),
              GoRoute(
                path: '/visa-direct/review',
                builder: (_, __) => const VisaDirectReviewScreen(),
              ),

              // Internal P2P Transfers & Receive / Request Money & Deep Link /pay Checkout
              GoRoute(
                path: '/pay',
                builder: (_, state) => SendToSafiUserScreen(
                  initialTag: state.uri.queryParameters['tag'],
                  initialAmount: state.uri.queryParameters['amount'],
                  initialNote: state.uri.queryParameters['note'],
                  initialTab: state.uri.queryParameters['tab'],
                  requestId: state.uri.queryParameters['requestId'],
                  openedFromPayLink: true,
                ),
              ),
              GoRoute(
                path: '/transfers',
                builder: (_, state) => SendToSafiUserScreen(
                  initialTag: state.uri.queryParameters['tag'],
                  initialAmount: state.uri.queryParameters['amount'],
                  initialNote: state.uri.queryParameters['note'],
                  initialTab: state.uri.queryParameters['tab'],
                  requestId: state.uri.queryParameters['requestId'],
                ),
              ),
              GoRoute(
                path: '/receive',
                builder: (_, state) => ReceiveMoneyScreen(
                  initialTag: state.uri.queryParameters['tag'],
                  initialAmount: state.uri.queryParameters['amount'],
                  initialNote: state.uri.queryParameters['note'],
                ),
              ),
              GoRoute(
                path: '/transfers/recipient',
                builder: (_, __) => const TransferHistoryScreen(),
              ),
              GoRoute(
                path: '/transfers/review',
                builder: (_, __) => const TransferReviewScreen(),
              ),

              // Transactions & Notifications
              GoRoute(
                path: '/transactions',
                builder: (_, state) => TransactionsScreen(
                  initialSelected: state.extra is TransactionModel
                      ? state.extra as TransactionModel
                      : null,
                ),
              ),
              GoRoute(
                path: '/notifications',
                builder: (_, __) => const NotificationsScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (_, state) => NotificationDetailScreen(
                      id: state.pathParameters['id']!,
                      initial: state.extra is NotificationItemModel
                          ? state.extra as NotificationItemModel
                          : null,
                    ),
                  ),
                ],
              ),

              // Profile Sub-routes
              GoRoute(
                path: '/profile/personal-information',
                builder: (_, __) => const PersonalInfoScreen(),
              ),
              GoRoute(
                path: '/profile/security',
                builder: (_, __) => const SecurityCenterScreen(),
              ),
              GoRoute(
                path: '/profile/security/login-activity',
                builder: (_, __) => const LoginActivityScreen(),
              ),
              GoRoute(
                path: '/profile/change-password',
                builder: (_, __) => const ChangePasswordScreen(),
              ),
              GoRoute(
                path: '/profile/change-email',
                builder: (_, __) => const ChangeEmailScreen(),
              ),
              GoRoute(
                path: '/profile/language',
                builder: (_, __) => const LanguageSettingsScreen(),
              ),
              GoRoute(
                path: '/profile/notifications',
                builder: (_, __) => const NotificationSettingsScreen(),
              ),
              GoRoute(
                path: '/profile/privacy',
                builder: (_, __) => const PrivacySettingsScreen(),
              ),
              GoRoute(
                path: '/profile/legal',
                builder: (_, __) => const LegalCenterScreen(),
              ),
              GoRoute(
                path: '/profile/delete-account',
                builder: (_, __) => const AccountDeletionScreen(),
              ),

              // Support & Live Chat
              GoRoute(
                  path: '/support',
                  builder: (_, __) => const HelpCenterScreen()),
              GoRoute(
                path: '/support/chat',
                builder: (_, state) => LiveSupportChatScreen(
                  selectedThread: state.extra is SupportChatThreadModel
                      ? state.extra as SupportChatThreadModel
                      : null,
                ),
              ),
              GoRoute(
                path: '/support/ticket',
                builder: (_, __) => const SupportTicketScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
