// ignore_for_file: experimental_member_use

import 'package:supabase_flutter/supabase_flutter.dart';

import '../api/supabase_service.dart';
import '../network/device_network_service.dart';
import 'passkey_platform.dart';

class WebPasskeyService {
  static const int maxPasskeysPerAccount = 3;

  static bool get supported => passkeyPlatformSupported;

  static Future<String> currentDeviceTag() async {
    try {
      final info = await DeviceNetworkService().detect();
      final rawId = info.deviceId.trim();
      final shortId = rawId.isEmpty
          ? 'WEB'
          : rawId
              .replaceAll(RegExp(r'[^A-Za-z0-9]'), '')
              .toUpperCase()
              .padRight(4, '0')
              .substring(0, 6);
      return shortId;
    } catch (_) {
      return 'DEV';
    }
  }

  static Future<String> currentDeviceFriendlyName() async {
    try {
      final info = await DeviceNetworkService().detect();
      final tag = await currentDeviceTag();
      final label = info.friendlyDeviceName.trim();
      return '$label [$tag]';
    } catch (_) {
      return 'SafiPay Device [DEV]';
    }
  }

  static Future<List<Passkey>> listPasskeys() async {
    final auth = SupabaseService().client.auth;
    return await auth.passkey.list();
  }

  static Future<bool> hasPasskeyForCurrentDevice([List<Passkey>? existing]) async {
    final list = existing ?? await listPasskeys();
    final tag = await currentDeviceTag();
    final token = '[$tag]';
    return list.any((k) => (k.friendlyName ?? '').contains(token));
  }

  static Future<void> deletePasskey(String passkeyId) async {
    final auth = SupabaseService().client.auth;
    await auth.passkey.delete(passkeyId: passkeyId);
  }

  static Future<void> register() async {
    if (!supported) {
      throw StateError('Passkeys are unavailable on this device.');
    }
    final auth = SupabaseService().client.auth;
    final existing = await auth.passkey.list();
    if (existing.length >= maxPasskeysPerAccount) {
      throw StateError(
          'Maximum 3 passkeys allowed per account. Remove an existing passkey first.');
    }
    if (await hasPasskeyForCurrentDevice(existing)) {
      throw StateError(
          'This device already has an active passkey. Only 1 passkey per device is allowed.');
    }
    final friendlyName = await currentDeviceFriendlyName();
    final options =
        await auth.passkey.startRegistration(friendlyName: friendlyName);
    final credential = await createPasskeyCredential(options.options);
    await auth.passkey.verifyRegistration(
      challengeId: options.challengeId,
      credential: credential,
    );
  }

  static Future<void> signIn({String? expectedUserId}) async {
    if (!supported) {
      throw StateError('Passkeys are unavailable on this device.');
    }
    final auth = SupabaseService().client.auth;
    final options = await auth.passkey.startAuthentication();
    final credential = await getPasskeyCredential(options.options);
    final response = await auth.passkey.verifyAuthentication(
      challengeId: options.challengeId,
      credential: credential,
    );
    if (response.session == null || response.user == null) {
      throw StateError('Passkey sign in did not complete.');
    }
    if (expectedUserId != null && response.user!.id != expectedUserId) {
      await auth.signOut();
      throw StateError(
          'This passkey belongs to another account. Sign in again.');
    }
  }
}
