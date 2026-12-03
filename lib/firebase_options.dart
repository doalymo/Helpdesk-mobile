import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }

    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;

      default:
        throw UnsupportedError(
          'Firebase is not configured for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyAnozjPOZK3UZs2St0XZJscmfCpGZm4Pcw',
    appId: '1:758836174036:web:31b337f89e34c1a7f7af41',
    messagingSenderId: '758836174036',
    projectId: 'helpdesk-mobile-9c14b',
    authDomain: 'helpdesk-mobile-9c14b.firebaseapp.com',
    storageBucket: 'helpdesk-mobile-9c14b.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBZKv-k2btNJA2aEfOMD7_gC8Q2U80RgD4',
    appId: '1:758836174036:android:af4e8b94e12c1c96f7af41',
    messagingSenderId: '758836174036',
    projectId: 'helpdesk-mobile-9c14b',
    storageBucket: 'helpdesk-mobile-9c14b.firebasestorage.app',
  );
}
