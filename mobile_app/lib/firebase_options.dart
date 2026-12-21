// ==============================================================================
// SAFIPAY FIREBASE OPTIONS (Android, iOS & Web)
// Project: safipay-38d9b (729712897588)
// ==============================================================================

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static const String webVapidKey =
      'BBtPP0xumkDcpi5hwBxgrWIA2oj4APBDr5LAWCHp6XooRRjKdqdK7dUI2REsYOR_foG_PIQyf6w9JB15poj45Ew';

  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyB0-i57J6Y2O4YaTg6_McodaXEGc6ypWS4',
    appId: '1:729712897588:web:6375e6b52e1b2b0ef92461',
    messagingSenderId: '729712897588',
    projectId: 'safipay-38d9b',
    authDomain: 'safipay-38d9b.firebaseapp.com',
    storageBucket: 'safipay-38d9b.firebasestorage.app',
    measurementId: 'G-DNQE749V4C',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBuVx8073Iu9ROs2B6wrm8WWfMx8hv1eFk',
    appId: '1:729712897588:android:4fedde50674fdda2f92461',
    messagingSenderId: '729712897588',
    projectId: 'safipay-38d9b',
    storageBucket: 'safipay-38d9b.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyBL82VEvuLyXrBblgyMxNoDgmBPnBy-Y54',
    appId: '1:729712897588:ios:f9f01c9399a32fe6f92461',
    messagingSenderId: '729712897588',
    projectId: 'safipay-38d9b',
    storageBucket: 'safipay-38d9b.firebasestorage.app',
    iosBundleId: 'net.safipay.mobileapp',
  );
}
