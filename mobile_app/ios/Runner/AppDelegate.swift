import AuthenticationServices
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var passkeyHandler: SafiPasskeyHandler?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let channel = FlutterMethodChannel(
      name: "net.safipay.app/passkey",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    let handler = SafiPasskeyHandler()
    self.passkeyHandler = handler
    channel.setMethodCallHandler { [weak self] call, result in
      self?.passkeyHandler?.handle(call: call, result: result)
    }
  }
}

private final class SafiPasskeyHandler: NSObject,
  ASAuthorizationControllerDelegate,
  ASAuthorizationControllerPresentationContextProviding
{
  private var pendingResult: FlutterResult?

  func handle(call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard #available(iOS 16.0, *) else {
      result(FlutterError(code: "UNSUPPORTED", message: "Passkeys require iOS 16 or newer.", details: nil))
      return
    }
    switch call.method {
    case "isSupported":
      result(true)
    case "createCredential":
      guard let args = call.arguments as? [String: Any],
            let jsonStr = args["requestJson"] as? String,
            let data = jsonStr.data(using: .utf8),
            let opts = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let challengeStr = opts["challenge"] as? String,
            let challenge = base64UrlDecode(challengeStr),
            let user = opts["user"] as? [String: Any],
            let userIdStr = user["id"] as? String,
            let userId = base64UrlDecode(userIdStr)
      else {
        result(FlutterError(code: "INVALID_ARGS", message: "Invalid passkey registration options.", details: nil))
        return
      }
      let rp = opts["rp"] as? [String: Any]
      let rpId = (rp?["id"] as? String) ?? "safipay.net"
      let userName = (user["name"] as? String) ?? "SafiPay"

      let provider = ASAuthorizationPlatformPublicKeyCredentialProvider(relyingPartyIdentifier: rpId)
      let req = provider.createCredentialRegistrationRequest(
        challenge: challenge,
        name: userName,
        userID: userId
      )
      perform(request: req, result: result)

    case "getCredential":
      guard let args = call.arguments as? [String: Any],
            let jsonStr = args["requestJson"] as? String,
            let data = jsonStr.data(using: .utf8),
            let opts = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let challengeStr = opts["challenge"] as? String,
            let challenge = base64UrlDecode(challengeStr)
      else {
        result(FlutterError(code: "INVALID_ARGS", message: "Invalid passkey authentication options.", details: nil))
        return
      }
      let rpId = (opts["rpId"] as? String) ?? "safipay.net"
      let provider = ASAuthorizationPlatformPublicKeyCredentialProvider(relyingPartyIdentifier: rpId)
      let req = provider.createCredentialAssertionRequest(challenge: challenge)
      if let allowList = opts["allowCredentials"] as? [[String: Any]] {
        req.allowedCredentials = allowList.compactMap { item in
          guard let idStr = item["id"] as? String, let idData = base64UrlDecode(idStr) else { return nil }
          return ASAuthorizationPlatformPublicKeyCredentialDescriptor(credentialID: idData)
        }
      }
      perform(request: req, result: result)

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  @available(iOS 16.0, *)
  private func perform(request: ASAuthorizationRequest, result: @escaping FlutterResult) {
    if let prev = pendingResult {
      prev(FlutterError(code: "CANCELLED", message: "Superseded by a new passkey request.", details: nil))
    }
    pendingResult = result
    DispatchQueue.main.async {
      let controller = ASAuthorizationController(authorizationRequests: [request])
      controller.delegate = self
      controller.presentationContextProvider = self
      controller.performRequests()
    }
  }

  func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
    return UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap { $0.windows }
      .first { $0.isKeyWindow } ?? UIWindow()
  }

  func authorizationController(
    controller: ASAuthorizationController,
    didCompleteWithAuthorization authorization: ASAuthorization
  ) {
    guard let result = pendingResult else { return }
    pendingResult = nil

    if #available(iOS 16.0, *) {
      if let reg = authorization.credential as? ASAuthorizationPlatformPublicKeyCredentialRegistration {
        let credId = base64UrlEncode(reg.credentialID)
        let payload: [String: Any] = [
          "id": credId,
          "rawId": credId,
          "type": "public-key",
          "authenticatorAttachment": "platform",
          "response": [
            "clientDataJSON": base64UrlEncode(reg.rawClientDataJSON),
            "attestationObject": base64UrlEncode(reg.rawAttestationObject ?? Data()),
          ],
          "clientExtensionResults": [String: Any](),
        ]
        if let json = try? JSONSerialization.data(withJSONObject: payload),
           let str = String(data: json, encoding: .utf8) {
          result(str)
          return
        }
      } else if let assertion = authorization.credential as? ASAuthorizationPlatformPublicKeyCredentialAssertion {
        let credId = base64UrlEncode(assertion.credentialID)
        var resp: [String: Any] = [
          "clientDataJSON": base64UrlEncode(assertion.rawClientDataJSON),
          "authenticatorData": base64UrlEncode(assertion.rawAuthenticatorData),
          "signature": base64UrlEncode(assertion.signature),
        ]
        if !assertion.userID.isEmpty {
          resp["userHandle"] = base64UrlEncode(assertion.userID)
        }
        let payload: [String: Any] = [
          "id": credId,
          "rawId": credId,
          "type": "public-key",
          "authenticatorAttachment": "platform",
          "response": resp,
          "clientExtensionResults": [String: Any](),
        ]
        if let json = try? JSONSerialization.data(withJSONObject: payload),
           let str = String(data: json, encoding: .utf8) {
          result(str)
          return
        }
      }
    }
    result(FlutterError(code: "INVALID_RESPONSE", message: "Unexpected Apple passkey response.", details: nil))
  }

  func authorizationController(
    controller: ASAuthorizationController,
    didCompleteWithError error: Error
  ) {
    guard let result = pendingResult else { return }
    pendingResult = nil
    let nsErr = error as NSError
    let code = nsErr.code == ASAuthorizationError.canceled.rawValue ? "CANCELLED" : "PASSKEY_ERROR"
    result(FlutterError(code: code, message: error.localizedDescription, details: nil))
  }

  private func base64UrlDecode(_ s: String) -> Data? {
    var b = s.replacingOccurrences(of: "-", with: "+")
      .replacingOccurrences(of: "_", with: "/")
    let rem = b.count % 4
    if rem > 0 { b += String(repeating: "=", count: 4 - rem) }
    return Data(base64Encoded: b)
  }

  private func base64UrlEncode(_ data: Data) -> String {
    return data.base64EncodedString()
      .replacingOccurrences(of: "+", with: "-")
      .replacingOccurrences(of: "/", with: "_")
      .replacingOccurrences(of: "=", with: "")
  }
}
