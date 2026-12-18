// Connection details for the Firebase project the app keeps its data in.
// These values identify the project; access is controlled by the Firestore
// security rules, not by keeping this file secret.

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    if (defaultTargetPlatform == TargetPlatform.android) return android;
    throw UnsupportedError(
      'Medical Store runs on the web and on Android only.',
    );
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyAJy1YqkvOWc54e79suteeuAyfF2oikK6Y',
    appId: '1:644447781064:web:4f52e59d67faa0287625fd',
    messagingSenderId: '644447781064',
    projectId: 'bag-project-383a4',
    authDomain: 'bag-project-383a4.firebaseapp.com',
    storageBucket: 'bag-project-383a4.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyAKvM4xZy87wSW74Q7mdHco-quX6ZQRRcA',
    appId: '1:644447781064:android:1b19c11480ae12eb7625fd',
    messagingSenderId: '644447781064',
    projectId: 'bag-project-383a4',
    storageBucket: 'bag-project-383a4.firebasestorage.app',
  );
}
