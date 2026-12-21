import 'dart:convert';
import 'dart:js_interop';

@JS('safiPasskeySupported')
external JSBoolean _supported();
@JS('safiPasskeyCreate')
external JSPromise<JSString> _create(JSString options);
@JS('safiPasskeyGet')
external JSPromise<JSString> _get(JSString options);

bool get passkeyPlatformSupported {
  try {
    return _supported().toDart;
  } catch (_) {
    return false;
  }
}

Future<Map<String, dynamic>> createPasskeyCredential(
    Map<String, dynamic> options) async {
  final result = await _create(jsonEncode(options).toJS).toDart;
  return Map<String, dynamic>.from(jsonDecode(result.toDart) as Map);
}

Future<Map<String, dynamic>> getPasskeyCredential(
    Map<String, dynamic> options) async {
  final result = await _get(jsonEncode(options).toJS).toDart;
  return Map<String, dynamic>.from(jsonDecode(result.toDart) as Map);
}
