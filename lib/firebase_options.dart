// Generated from the Firebase client configuration for LAVORA.
// These values identify the Firebase project; do not place server secrets here.
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError(
          'LAVORA Firebase options are not configured for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyABE-rpBleR7FQK0w21kkolvQZjioLVgiM',
    appId: '1:1008627207969:web:521ac57362a299e682b860',
    messagingSenderId: '1008627207969',
    projectId: 'circular-byway-34flp',
    authDomain: 'circular-byway-34flp.firebaseapp.com',
    storageBucket: 'circular-byway-34flp.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCslSJbZWaiBDDuvt6RmhqWVTXgY_M46jE',
    appId: '1:704382458111:android:7a38197b31a35fdbec14ca',
    messagingSenderId: '704382458111',
    projectId: 'lavora-2b4b8',
    storageBucket: 'lavora-2b4b8.firebasestorage.app',
  );
}
