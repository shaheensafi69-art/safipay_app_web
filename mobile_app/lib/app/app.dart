// ==============================================================================
// SAFIPAY ROOT APPLICATION WIDGET (LIGHT EMERALD + DARK BLACK/GOLD + EN/FA/PS)
// File: lib/app/app.dart
// ==============================================================================

import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/supabase_service.dart';
import '../core/notifications/push_notification_service.dart';
import '../core/routing/notification_routes.dart';
import '../core/routing/safi_back_button_dispatcher.dart';
import '../core/security/app_security.dart';
import '../features/account_notices/account_notices.dart';
import '../shared/services/app_providers.dart';
import 'localization/app_localizations.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';

class SafiPayApp extends ConsumerStatefulWidget {
  const SafiPayApp({super.key});

  @override
  ConsumerState<SafiPayApp> createState() => _SafiPayAppState();
}

class _SafiPayAppState extends ConsumerState<SafiPayApp>
    with WidgetsBindingObserver {
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  late final _backDispatcher =
      SafiBackButtonDispatcher(AppRouter.router, _messengerKey);
  Timer? _idleTimer;
  DateTime _lastActivity = DateTime.now();
  DateTime? _backgroundedAt;
  bool _privacyShieldActive = false;
  bool _privacyShieldEnabled = true;
  Duration _autoLockDuration = const Duration(minutes: 2);

  @override
  void initState() {
    super.initState();
    // Ensure nested shell navigator keys are registered before first Back press.
    AppRouter.nestedNavigatorKeys;
    WidgetsBinding.instance.addObserver(this);
    _loadSecurityPreferences();
    _idleTimer =
        Timer.periodic(const Duration(seconds: 15), (_) => _checkIdle());
    if (kIsWeb) {
      PushNotificationService.instance.foregroundMessages
          .addListener(_onForegroundPush);
    }
  }

  Future<void> _loadSecurityPreferences() async {
    final mins = await AppSecurity.getAutoLockMinutes();
    final shield = await AppSecurity.isPrivacyShieldEnabled();
    if (mounted) {
      setState(() {
        _autoLockDuration = Duration(minutes: mins);
        _privacyShieldEnabled = shield;
      });
    }
  }

  void _onForegroundPush() {
    final message = PushNotificationService.instance.foregroundMessages.value;
    if (message == null) return;
    final rawTitle =
        message.notification?.title ?? message.data['title']?.toString() ?? '';
    final rawBody =
        message.notification?.body ?? message.data['body']?.toString() ?? '';
    final title = AppLocalizations.localizeSystemMessage(rawTitle);
    final body = AppLocalizations.localizeSystemMessage(rawBody);
    final text = [title, body].where((e) => e.trim().isNotEmpty).join(' — ');
    if (text.isEmpty) return;
    final destination = NotificationRoutes.destination(
          message.data['route']?.toString(),
          type: message.data['type']?.toString(),
        ) ??
        '/notifications';
    _messengerKey.currentState?.showSnackBar(
      SnackBar(
        content: Text(text),
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(
          label: AppLocalizations.t('view'),
          onPressed: () => AppRouter.router.go(destination),
        ),
      ),
    );
  }

  void _activity() {
    if (AppSecurity.isSessionUnlocked &&
        DateTime.now().difference(_lastActivity) >= _autoLockDuration) {
      _checkIdle();
    }
    _lastActivity = DateTime.now();
  }

  void _checkIdle() {
    if (!AppSecurity.isSessionUnlocked || !SupabaseService().isAuthenticated) {
      _lastActivity = DateTime.now();
      return;
    }
    if (DateTime.now().difference(_lastActivity) >= _autoLockDuration) {
      AppSecurity.lockSession();
      AppRouter.router.go('/auth/login?unlock=true');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _backgroundedAt ??= DateTime.now();
      if (_privacyShieldEnabled &&
          AppSecurity.isSessionUnlocked &&
          !_privacyShieldActive &&
          mounted) {
        setState(() => _privacyShieldActive = true);
      }
    } else if (state == AppLifecycleState.resumed) {
      unawaited(_loadSecurityPreferences());
      if (_privacyShieldActive && mounted) {
        setState(() => _privacyShieldActive = false);
      }
      final bgAt = _backgroundedAt;
      _backgroundedAt = null;
      if (bgAt != null &&
          AppSecurity.isSessionUnlocked &&
          SupabaseService().isAuthenticated &&
          DateTime.now().difference(bgAt) >= _autoLockDuration) {
        AppSecurity.lockSession();
        AppRouter.router.go('/auth/login?unlock=true');
        return;
      }
      _checkIdle();
    }
  }

  @override
  void dispose() {
    _idleTimer?.cancel();
    _backDispatcher.dispose();
    WidgetsBinding.instance.removeObserver(this);
    if (kIsWeb) {
      PushNotificationService.instance.foregroundMessages
          .removeListener(_onForegroundPush);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    final localeCode = ref.watch(localeProvider);
    AppLocalizations.setLocale(localeCode);
    final isRtl = AppLocalizations.isRtl;
    final platformDark =
        MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    AppColors.isDark = switch (themeMode) {
      ThemeMode.dark => true,
      ThemeMode.light => false,
      ThemeMode.system => platformDark,
    };

    return MaterialApp.router(
      key: ValueKey('${AppColors.isDark}-$localeCode'),
      title: AppLocalizations.t('appName'),
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme(isRtl: isRtl),
      darkTheme: AppTheme.darkTheme(isRtl: isRtl),
      themeMode: themeMode,
      locale: AppLocalizations.flutterLocale,
      supportedLocales: const [
        Locale('en', 'US'),
        Locale('fa', 'AF'),
        Locale('ps', 'AF'),
      ],
      localizationsDelegates: const [
        _PashtoMaterialLocalizationsDelegate(),
        _PashtoCupertinoLocalizationsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (_, child) {
        final base = Directionality(
          textDirection: AppLocalizations.textDirection,
          child: AccountNoticeShell(child: child ?? const SizedBox.shrink()),
        );
        final content = Stack(
          children: [
            base,
            if (_privacyShieldActive)
              Positioned.fill(
                child: ColoredBox(
                  color: AppColors.background,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            gradient: AppColors.primaryGradient,
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: Icon(
                            Icons.shield_rounded,
                            color: AppColors.onPrimary,
                            size: 36,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'SafiPay',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
        return Listener(
          onPointerDown: (_) => _activity(),
          onPointerHover: (_) => _activity(),
          onPointerSignal: (_) => _activity(),
          child: Focus(
            canRequestFocus: false,
            onKeyEvent: (_, __) {
              _activity();
              return KeyEventResult.ignored;
            },
            child: content,
          ),
        );
      },
      scaffoldMessengerKey: _messengerKey,
      routeInformationProvider: AppRouter.router.routeInformationProvider,
      routeInformationParser: AppRouter.router.routeInformationParser,
      routerDelegate: AppRouter.router.routerDelegate,
      backButtonDispatcher: _backDispatcher,
    );
  }
}

class _PashtoMaterialLocalizationsDelegate
    extends LocalizationsDelegate<MaterialLocalizations> {
  const _PashtoMaterialLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'ps';

  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      GlobalMaterialLocalizations.delegate.load(const Locale('fa', 'AF'));

  @override
  bool shouldReload(_PashtoMaterialLocalizationsDelegate old) => false;
}

class _PashtoCupertinoLocalizationsDelegate
    extends LocalizationsDelegate<CupertinoLocalizations> {
  const _PashtoCupertinoLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'ps';

  @override
  Future<CupertinoLocalizations> load(Locale locale) =>
      GlobalCupertinoLocalizations.delegate.load(const Locale('fa', 'AF'));

  @override
  bool shouldReload(_PashtoCupertinoLocalizationsDelegate old) => false;
}
