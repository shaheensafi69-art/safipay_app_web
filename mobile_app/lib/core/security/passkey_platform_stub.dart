bool get passkeyPlatformSupported => false;
Future<Map<String, dynamic>> createPasskeyCredential(
        Map<String, dynamic> options) =>
    Future.error(UnsupportedError('WebAuthn is available on the web only.'));
Future<Map<String, dynamic>> getPasskeyCredential(
        Map<String, dynamic> options) =>
    Future.error(UnsupportedError('WebAuthn is available on the web only.'));
