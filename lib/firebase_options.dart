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
    apiKey: 'AIzaSyBlg7idoTcKIxFhYD10kDkIHtZRu8t3GPk',
    appId: '1:704382458111:web:1cae7a4ef004d15aec14ca',
    messagingSenderId: '704382458111',
    projectId: 'lavora-2b4b8',
    authDomain: 'lavora-2b4b8.firebaseapp.com',
    storageBucket: 'lavora-2b4b8.firebasestorage.app',
    measurementId: 'G-E22NTX3VS3',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCslSJbZWaiBDDuvt6RmhqWVTXgY_M46jE',
    appId: '1:704382458111:android:7a38197b31a35fdbec14ca',
    messagingSenderId: '704382458111',
    projectId: 'lavora-2b4b8',
    storageBucket: 'lavora-2b4b8.firebasestorage.app',
  );
}
