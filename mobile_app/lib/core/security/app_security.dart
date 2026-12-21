// ==============================================================================
// SAFIPAY SECURITY ENGINE: PERSISTENT PIN VAULT (LOCAL + SUPABASE user_security)
// File: lib/core/security/app_security.dart
// ==============================================================================

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import '../api/supabase_service.dart';
import '../routing/deep_link_parser.dart';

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
  static const _biometricsKeyPrefix = 'safipay_biometrics_enabled_';
  static const _onboardingDoneKey = 'safipay_onboarding_done';
  static const _rememberDeviceKey = 'safipay_remember_device';

  static String _uid() => SupabaseService().currentUser?.id ?? 'local_guest';

  static String hashPin(String pin, String userId) {
    final bytes = utf8.encode('$userId:$pin:safipay_v1');
    return sha256.convert(bytes).toString();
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
    final hashed = hashPin(pin, uid);

    await _storage.write(key: '$_pinKeyPrefix$uid', value: pin);
    await _storage.write(key: '$_pinHashKeyPrefix$uid', value: hashed);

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

  static Future<bool> verifyPin(String enteredPin) async {
    final uid = _uid();
    final storedPin = await _storage.read(key: '$_pinKeyPrefix$uid');
    if (storedPin != null && storedPin == enteredPin) {
      return true;
    }

    var storedHash = await _storage.read(key: '$_pinHashKeyPrefix$uid');
    if (storedHash == null || storedHash.isEmpty) {
      await syncFromDatabase();
      storedHash = await _storage.read(key: '$_pinHashKeyPrefix$uid');
    }

    if (storedHash != null && storedHash.isNotEmpty) {
      final candidateHash = hashPin(enteredPin, uid);
      if (candidateHash == storedHash) {
        await _storage.write(key: '$_pinKeyPrefix$uid', value: enteredPin);
        return true;
      }
    }
    return false;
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
