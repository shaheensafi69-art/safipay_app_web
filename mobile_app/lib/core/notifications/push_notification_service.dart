import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/router/app_router.dart';
import '../../firebase_options.dart';
import '../routing/notification_routes.dart';

@pragma('vm:entry-point')
Future<void> safipayFirebaseBackgroundHandler(RemoteMessage message) async {
  // Background messages are data-only; the operating system renders alert payloads.
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }
}

class PushNotificationService {
  PushNotificationService._();

  static final PushNotificationService instance = PushNotificationService._();
  FirebaseMessaging get _messaging => FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  final ValueNotifier<RemoteMessage?> foregroundMessages =
      ValueNotifier<RemoteMessage?>(null);
  StreamSubscription<AuthState>? _authSubscription;
  StreamSubscription<String>? _tokenSubscription;
  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  StreamSubscription<RemoteMessage>? _openedSubscription;
  String? _registeredUserId;
  String? _registeredToken;
  bool _ready = false;
  Future<void>? _registerInFlight;

  Future<void> initialize() async {
    if (_ready || Firebase.apps.isEmpty) return;

    if (!kIsWeb) {
      FirebaseMessaging.onBackgroundMessage(safipayFirebaseBackgroundHandler);
      const android = AndroidInitializationSettings('@mipmap/launcher_icon');
      const ios = DarwinInitializationSettings();
      await _local.initialize(
        const InitializationSettings(android: android, iOS: ios),
        onDidReceiveNotificationResponse: (response) =>
            _openRoute(response.payload),
      );
      const channel = AndroidNotificationChannel(
        'safipay_activity',
        'Account and payment activity',
        description: 'Security, account, and transaction updates',
        importance: Importance.max,
      );
      final androidPlugin = _local.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.createNotificationChannel(channel);
      await androidPlugin?.requestNotificationsPermission();
    }

    _foregroundSubscription = FirebaseMessaging.onMessage.listen(_showMessage);
    _openedSubscription = FirebaseMessaging.onMessageOpenedApp.listen(
      (message) => _openRoute(NotificationRoutes.destination(
        message.data['route']?.toString(),
        type: message.data['type']?.toString(),
      )),
    );
    _tokenSubscription = _messaging.onTokenRefresh.listen((token) {
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId != null) {
        unawaited(_saveToken(userId, token).then((saved) {
          if (saved) {
            _registeredUserId = userId;
            _registeredToken = token;
          }
        }));
      }
    });
    _authSubscription = Supabase.instance.client.auth.onAuthStateChange.listen(
      (event) {
        final userId = event.session?.user.id;
        if (userId != null) {
          unawaited(_registerForUser(userId).catchError((Object error) {
            debugPrint('Push registration failed: $error');
          }));
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('Authentication notification stream failed: ${error.runtimeType}');
      },
    );
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId != null) await _registerForUser(userId);
    final initial = await _messaging.getInitialMessage();
    if (initial != null) {
      _openRoute(NotificationRoutes.destination(
        initial.data['route']?.toString(),
        type: initial.data['type']?.toString(),
      ));
    }
    _ready = true;
  }

  Future<void> ensureRegistered({bool forceRefresh = false}) async {
    if (!(kIsWeb ||
        defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS)) {
      return;
    }
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }
      if (!_ready) {
        await initialize();
      }
    } catch (error) {
      debugPrint('Push initialization on ensureRegistered failed: $error');
      return;
    }
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) return;
    if (!forceRefresh && _registeredUserId == userId && _registeredToken != null) {
      return;
    }
    await _registerForUser(userId, forceRefresh: forceRefresh);
  }

  Future<void> _registerForUser(String userId, {bool forceRefresh = false}) async {
    if (!forceRefresh && _registeredUserId == userId && _registeredToken != null) {
      return;
    }
    if (_registerInFlight != null) {
      await _registerInFlight;
      if (!forceRefresh && _registeredUserId == userId && _registeredToken != null) {
        return;
      }
    }
    final future = _performRegisterForUser(userId);
    _registerInFlight = future;
    try {
      await future;
    } finally {
      if (identical(_registerInFlight, future)) {
        _registerInFlight = null;
      }
    }
  }

  Future<void> _performRegisterForUser(String userId) async {
    final permission = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    if (permission.authorizationStatus == AuthorizationStatus.denied) {
      debugPrint('Push notification permission denied by user.');
      return;
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      String? apnsToken;
      for (var attempt = 0; attempt < 10 && apnsToken == null; attempt++) {
        apnsToken = await _messaging.getAPNSToken();
        if (apnsToken == null) {
          await Future<void>.delayed(const Duration(milliseconds: 500));
        }
      }
      if (apnsToken == null) {
        debugPrint(
            'APNs is not ready; push registration will retry on next sign-in.');
        return;
      }
    }
    try {
      final token = await _messaging.getToken(
        vapidKey: kIsWeb ? DefaultFirebaseOptions.webVapidKey : null,
      );
      if (token == null || token.isEmpty) {
        throw StateError('The FCM registration token is not available.');
      }
      var saved = await _saveToken(userId, token);
      if (!saved) {
        await Future<void>.delayed(const Duration(milliseconds: 800));
        saved = await _saveToken(userId, token);
      }
      if (!saved) {
        throw StateError('The FCM registration token could not be saved.');
      }
      _registeredToken = token;
      _registeredUserId = userId;
    } catch (error) {
      debugPrint('Push registration is not available yet: $error');
    }
  }

  Future<bool> _saveToken(String userId, String token) async {
    if (Supabase.instance.client.auth.currentUser?.id != userId) return false;
    final platform = kIsWeb
        ? 'web'
        : (defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android');
    try {
      if (_registeredUserId == userId &&
          _registeredToken != null &&
          _registeredToken != token) {
        await Supabase.instance.client.rpc('unregister_push_device', params: {
          'p_fid': _registeredToken,
        });
      }
      await Supabase.instance.client.rpc('register_push_device', params: {
        'p_fid': token,
        'p_platform': platform,
      });
      _registeredToken = token;
      return true;
    } catch (error) {
      debugPrint('Push device could not be saved: $error');
      return false;
    }
  }

  Future<void> unregisterCurrentDevice() async {
    try {
      final token = _registeredToken;
      if (token != null && token.isNotEmpty) {
        await Supabase.instance.client.rpc('unregister_push_device', params: {
          'p_fid': token,
        });
      }
    } catch (error) {
      debugPrint('Could not unregister this push token: $error');
    }
    _registeredUserId = null;
    _registeredToken = null;
  }

  Future<void> _showMessage(RemoteMessage message) async {
    final title =
        message.notification?.title ?? message.data['title']?.toString();
    final body = message.notification?.body ?? message.data['body']?.toString();
    if ((title ?? '').isEmpty && (body ?? '').isEmpty) return;

    if (kIsWeb) {
      foregroundMessages.value = message;
      return;
    }

    await _local.show(
      message.hashCode,
      title,
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'safipay_activity',
          'Account and payment activity',
          channelDescription: 'Security, account, and transaction updates',
          importance: Importance.max,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      payload: NotificationRoutes.destination(message.data['route']?.toString(),
          type: message.data['type']?.toString()),
    );
  }

  void _openRoute(String? route) {
    final destination = NotificationRoutes.destination(route);
    AppRouter.router.go(destination ?? '/notifications');
  }

  Future<void> dispose() async {
    await _authSubscription?.cancel();
    await _tokenSubscription?.cancel();
    await _foregroundSubscription?.cancel();
    await _openedSubscription?.cancel();
  }
}
