import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const MethodChannel _passkeyChannel = MethodChannel('net.safipay.app/passkey');

bool get passkeyPlatformSupported =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

Future<Map<String, dynamic>> createPasskeyCredential(
    Map<String, dynamic> options) async {
  final rawOptions = options['publicKey'] is Map
      ? Map<String, dynamic>.from(options['publicKey'] as Map)
      : options;
  final result = await _passkeyChannel.invokeMethod<String>(
    'createCredential',
    <String, dynamic>{'requestJson': jsonEncode(rawOptions)},
  );
  if (result == null || result.isEmpty) {
    throw StateError('No passkey credential returned from device.');
  }
  return Map<String, dynamic>.from(jsonDecode(result) as Map);
}

Future<Map<String, dynamic>> getPasskeyCredential(
    Map<String, dynamic> options) async {
  final rawOptions = options['publicKey'] is Map
      ? Map<String, dynamic>.from(options['publicKey'] as Map)
      : options;
  final result = await _passkeyChannel.invokeMethod<String>(
    'getCredential',
    <String, dynamic>{'requestJson': jsonEncode(rawOptions)},
  );
  if (result == null || result.isEmpty) {
    throw StateError('No passkey assertion returned from device.');
  }
  return Map<String, dynamic>.from(jsonDecode(result) as Map);
}
