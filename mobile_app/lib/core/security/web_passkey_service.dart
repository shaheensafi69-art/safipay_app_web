import '../api/supabase_service.dart';
import 'passkey_platform.dart';

class WebPasskeyService {
  static bool get supported => passkeyPlatformSupported;

  static Future<void> register() async {
    if (!supported) {
      throw StateError('Passkeys are unavailable in this browser.');
    }
    final auth = SupabaseService().client.auth;
    final options =
        await auth.passkey.startRegistration(friendlyName: 'SafiPay');
    final credential = await createPasskeyCredential(options.options);
    await auth.passkey.verifyRegistration(
      challengeId: options.challengeId,
      credential: credential,
    );
  }

  static Future<void> signIn({String? expectedUserId}) async {
    if (!supported) {
      throw StateError('Passkeys are unavailable in this browser.');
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
