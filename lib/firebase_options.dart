// ============================================================================
// FIREBASE YAPILANDIRMASI (chentic projesi — Web & Android)
// ----------------------------------------------------------------------------
// `chentic` (proje no: 232268100352) Firebase uygulamasının Web ve Android
// SDK ayarlarını tutar. `Firebase.initializeApp(options: ...)` burayı okur.
// ============================================================================

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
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
        return web;
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyDFRG9FqU58QmEg-HGWtrac437GT4zaiRk',
    appId: '1:232268100352:web:7da03b3f7d70bdd11cf9e5',
    messagingSenderId: '232268100352',
    projectId: 'chentic',
    authDomain: 'chentic.firebaseapp.com',
    storageBucket: 'chentic.firebasestorage.app',
    measurementId: 'G-Q1PG2MPBJ7',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyByiKzYVq0omIJkEuOPoux_JfvclywhQRU',
    appId: '1:232268100352:android:5969a0ca562946e21cf9e5',
    messagingSenderId: '232268100352',
    projectId: 'chentic',
    storageBucket: 'chentic.firebasestorage.app',
  );
}
