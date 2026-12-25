// ==============================================================================
// SAFIPAY SECURITY ENGINE: PERSISTENT PIN VAULT (LOCAL + SUPABASE user_security)
// File: lib/core/security/app_security.dart
// ==============================================================================

import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import '../api/supabase_service.dart';
import '../routing/deep_link_parser.dart';

typedef PinVerifyResult = ({
  bool ok,
  Duration? lockedFor,
  int attemptsRemaining,
});

class AppSecurity {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
  static final LocalAuthentication _localAuth = LocalAuthentication();

  static bool _sessionUnlocked = false;
  static final sessionChanges = ValueNotifier<bool>(false);
  static String? _pendingDeepLink;

  static bool get isSessionUnlocked => _sessionUnlocked;

  static void markSessionUnlocked() {
    _sessionUnlocked = true;
    sessionChanges.value = true;
  }

  static void lockSession() {
    _sessionUnlocked = false;
    sessionChanges.value = false;
  }

  static void setPendingDeepLink(String? target) {
    final sanitized = SafiDeepLink.sanitizeInternalRedirect(target);
    if (sanitized != null) {
      _pendingDeepLink = sanitized;
    }
  }

  static String? peekPendingDeepLink() => _pendingDeepLink;

  static String? consumePendingDeepLink() {
    final next = _pendingDeepLink;
    _pendingDeepLink = null;
    return next;
  }

  static const _pinKeyPrefix = 'safipay_user_pin_';
  static const _pinHashKeyPrefix = 'safipay_user_pin_hash_';
  static const _pinFailCountPrefix = 'safipay_pin_fails_';
  static const _pinLockUntilPrefix = 'safipay_pin_lock_until_';
  static const _biometricsKeyPrefix = 'safipay_biometrics_enabled_';
  static const _autoLockMinutesKey = 'safipay_auto_lock_minutes';
  static const _privacyShieldKey = 'safipay_privacy_shield_enabled';
  static const _onboardingDoneKey = 'safipay_onboarding_done';
  static const _rememberDeviceKey = 'safipay_remember_device';
  static Timer? _clipboardClearTimer;

  static String _uid() => SupabaseService().currentUser?.id ?? 'local_guest';

  /// Legacy v1 hash (kept for backward-compatible verification & auto-upgrade).
  static String hashPin(String pin, String userId) {
    final bytes = utf8.encode('$userId:$pin:safipay_v1');
    return sha256.convert(bytes).toString();
  }

  /// Hardened v2 iterated hash (10,000 rounds SHA-256 with user-scoped salt).
  static String hashPinV2(String pin, String userId) {
    var digest = sha256.convert(utf8.encode('safipay_v2:$userId:$pin')).bytes;
    for (var i = 0; i < 10000; i++) {
      digest = sha256.convert([...digest, ...utf8.encode(userId)]).bytes;
    }
    return 'v2:${base64UrlEncode(digest)}';
  }

  /// Syncs PIN hash & biometric preference from Supabase `user_security` table
  static Future<void> syncFromDatabase() async {
    final userId = SupabaseService().currentUser?.id;
    if (userId == null) return;

    try {
      final row = await SupabaseService()
          .client
          .from('user_security')
          .select('pin_hash, is_pin_enabled, is_biometric_enabled')
          .eq('user_id', userId)
          .maybeSingle();

      if (row != null) {
        final dbHash = row['pin_hash']?.toString();
        final pinEnabled = row['is_pin_enabled'] == true;
        final bioEnabled = row['is_biometric_enabled'] == true;

        if (pinEnabled && dbHash != null && dbHash.isNotEmpty) {
          await _storage.write(key: '$_pinHashKeyPrefix$userId', value: dbHash);
        }
        await _storage.write(
          key: '$_biometricsKeyPrefix$userId',
          value: bioEnabled.toString(),
        );
      }
    } catch (_) {}
  }

  static Future<bool> isPinSet() async {
    final uid = _uid();
    final localPin = await _storage.read(key: '$_pinKeyPrefix$uid');
    if (localPin != null && localPin.length == 6) return true;

    final localHash = await _storage.read(key: '$_pinHashKeyPrefix$uid');
    if (localHash != null && localHash.isNotEmpty) return true;

    // Check remote Supabase user_security in case of fresh device/reinstall
    await syncFromDatabase();
    final syncedHash = await _storage.read(key: '$_pinHashKeyPrefix$uid');
    return syncedHash != null && syncedHash.isNotEmpty;
  }

  static Future<void> savePin(String pin) async {
    final uid = _uid();
    final hashed = hashPinV2(pin, uid);

    // Never persist plaintext PIN; store only the iterated cryptographic hash.
    await _storage.delete(key: '$_pinKeyPrefix$uid');
    await _storage.write(key: '$_pinHashKeyPrefix$uid', value: hashed);
    await _storage.delete(key: '$_pinFailCountPrefix$uid');
    await _storage.delete(key: '$_pinLockUntilPrefix$uid');

    final userId = SupabaseService().currentUser?.id;
    if (userId != null) {
      try {
        await SupabaseService().client.from('user_security').upsert({
          'user_id': userId,
          'pin_hash': hashed,
          'is_pin_enabled': true,
          'failed_pin_attempts': 0,
          'require_pin_for_transfers': true,
          'updated_at': DateTime.now().toIso8601String(),
        });
      } catch (_) {}
    }
  }

  static Future<Duration?> pinLockoutRemaining() async {
    final uid = _uid();
    final raw = await _storage.read(key: '$_pinLockUntilPrefix$uid');
    if (raw == null || raw.isEmpty) return null;
    final untilMs = int.tryParse(raw);
    if (untilMs == null) return null;
    final remaining =
        DateTime.fromMillisecondsSinceEpoch(untilMs).difference(DateTime.now());
    if (remaining <= Duration.zero) {
      await _storage.delete(key: '$_pinLockUntilPrefix$uid');
      return null;
    }
    return remaining;
  }

  static Future<PinVerifyResult> verifyPinDetailed(String enteredPin) async {
    final locked = await pinLockoutRemaining();
    if (locked != null) {
      return (ok: false, lockedFor: locked, attemptsRemaining: 0);
    }

    final uid = _uid();
    var matched = false;
    var needsUpgradeToV2 = false;

    var storedHash = await _storage.read(key: '$_pinHashKeyPrefix$uid');
    if (storedHash == null || storedHash.isEmpty) {
      await syncFromDatabase();
      storedHash = await _storage.read(key: '$_pinHashKeyPrefix$uid');
    }

    if (storedHash != null && storedHash.isNotEmpty) {
      if (storedHash.startsWith('v2:')) {
        matched = hashPinV2(enteredPin, uid) == storedHash;
      } else {
        matched = hashPin(enteredPin, uid) == storedHash;
        if (matched) needsUpgradeToV2 = true;
      }
    }

    // Legacy fallback if only plaintext key existed on device
    if (!matched) {
      final legacyPlain = await _storage.read(key: '$_pinKeyPrefix$uid');
      if (legacyPlain != null && legacyPlain == enteredPin) {
        matched = true;
        needsUpgradeToV2 = true;
      }
    }

    if (matched) {
      await _storage.delete(key: '$_pinFailCountPrefix$uid');
      await _storage.delete(key: '$_pinLockUntilPrefix$uid');
      await _storage.delete(key: '$_pinKeyPrefix$uid');
      if (needsUpgradeToV2) {
        unawaited(savePin(enteredPin));
      }
      return (ok: true, lockedFor: null, attemptsRemaining: 5);
    }

    // Record failed attempt & apply progressive brute-force lockout
    final prevFails =
        int.tryParse(await _storage.read(key: '$_pinFailCountPrefix$uid') ?? '0') ??
            0;
    final fails = prevFails + 1;
    await _storage.write(key: '$_pinFailCountPrefix$uid', value: '$fails');

    Duration? lockout;
    if (fails >= 10) {
      lockout = const Duration(minutes: 15);
    } else if (fails >= 8) {
      lockout = const Duration(minutes: 5);
    } else if (fails >= 5) {
      lockout = const Duration(seconds: 60);
    }

    if (lockout != null) {
      final until = DateTime.now().add(lockout).millisecondsSinceEpoch;
      await _storage.write(key: '$_pinLockUntilPrefix$uid', value: '$until');
      unawaited(SupabaseService().recordSecurityEvent(
        eventType: 'PIN_LOCKOUT',
        severity: 'WARN',
      ));
    }

    final userId = SupabaseService().currentUser?.id;
    if (userId != null) {
      unawaited(() async {
        try {
          await SupabaseService().client.from('user_security').upsert({
            'user_id': userId,
            'failed_pin_attempts': fails,
            'updated_at': DateTime.now().toIso8601String(),
          });
        } catch (_) {}
      }());
    }

    final attemptsRemaining = fails < 5 ? (5 - fails) : 0;
    return (
      ok: false,
      lockedFor: lockout,
      attemptsRemaining: attemptsRemaining,
    );
  }

  static Future<bool> verifyPin(String enteredPin) async {
    final res = await verifyPinDetailed(enteredPin);
    return res.ok;
  }

  static Future<bool> isBiometricsSupported() async {
    if (kIsWeb) return false;
    try {
      final canCheck = await _localAuth.canCheckBiometrics;
      final isDeviceSupported = await _localAuth.isDeviceSupported();
      return canCheck && isDeviceSupported;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> isBiometricsEnabled() async {
    final uid = _uid();
    final val = await _storage.read(key: '$_biometricsKeyPrefix$uid');
    if (val != null) return val == 'true';

    await syncFromDatabase();
    final synced = await _storage.read(key: '$_biometricsKeyPrefix$uid');
    return synced == 'true';
  }

  static Future<bool> hasBiometricChoiceRecorded() async {
    final uid = _uid();
    final val = await _storage.read(key: '$_biometricsKeyPrefix$uid');
    return val != null;
  }

  static Future<void> setBiometricsEnabled(bool enabled) async {
    final uid = _uid();
    await _storage.write(
        key: '$_biometricsKeyPrefix$uid', value: enabled.toString());

    final userId = SupabaseService().currentUser?.id;
    if (userId != null) {
      try {
        await SupabaseService().client.from('user_security').upsert({
          'user_id': userId,
          'is_biometric_enabled': enabled,
          'updated_at': DateTime.now().toIso8601String(),
        });
        await SupabaseService().updateProfile({'bio_login_enabled': enabled});
      } catch (_) {}
    }
  }

  static Future<bool> isOnboardingDone() async {
    final val = await _storage.read(key: _onboardingDoneKey);
    return val == 'true';
  }

  static Future<void> setOnboardingDone(bool done) async {
    await _storage.write(key: _onboardingDoneKey, value: done.toString());
  }

  static Future<bool> isRememberDevice() async {
    final val = await _storage.read(key: _rememberDeviceKey);
    return val != 'false';
  }

  static Future<void> setRememberDevice(bool remember) async {
    await _storage.write(key: _rememberDeviceKey, value: remember.toString());
  }

  static Future<int> getAutoLockMinutes() async {
    final raw = await _storage.read(key: _autoLockMinutesKey);
    final parsed = int.tryParse(raw ?? '');
    if (parsed == null || parsed < 1 || parsed > 30) return 2;
    return parsed;
  }

  static Future<void> setAutoLockMinutes(int minutes) async {
    await _storage.write(
        key: _autoLockMinutesKey, value: minutes.clamp(1, 30).toString());
  }

  static Future<bool> isPrivacyShieldEnabled() async {
    final raw = await _storage.read(key: _privacyShieldKey);
    return raw != 'false';
  }

  static Future<void> setPrivacyShieldEnabled(bool enabled) async {
    await _storage.write(key: _privacyShieldKey, value: enabled.toString());
  }

  /// Copies sensitive data (PAN, CVV, wallet address) and auto-wipes clipboard.
  static Future<void> copySensitiveText(
    String value, {
    Duration clearAfter = const Duration(seconds: 45),
  }) async {
    await Clipboard.setData(ClipboardData(text: value));
    _clipboardClearTimer?.cancel();
    _clipboardClearTimer = Timer(clearAfter, () async {
      try {
        final current = await Clipboard.getData(Clipboard.kTextPlain);
        if (current?.text == value) {
          await Clipboard.setData(const ClipboardData(text: ''));
        }
      } catch (_) {}
    });
  }

  static Future<bool> authenticateWithBiometrics({
    String reason = 'Authenticate to access SafiPay',
  }) async {
    try {
      final supported = await isBiometricsSupported();
      if (!supported) return false;

      return await _localAuth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: true,
        ),
      );
    } catch (_) {
      return false;
    }
  }
}
