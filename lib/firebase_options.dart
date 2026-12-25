import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Firebase configuration for project `dairy-management-27a57`.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.windows:
      case TargetPlatform.linux:
      case TargetPlatform.macOS:
      case TargetPlatform.iOS:
      case TargetPlatform.fuchsia:
        return web;
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyCvMgTW7qNm3M2rE11lDE5COvgUsZ1ATW8',
    appId: '1:343864033374:web:6520e963220b04f088f4cf',
    messagingSenderId: '343864033374',
    projectId: 'dairy-management-27a57',
    authDomain: 'dairy-management-27a57.firebaseapp.com',
    storageBucket: 'dairy-management-27a57.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyArgy5Rks2kqtyc_BllEoepVx4krguvRnY',
    appId: '1:343864033374:android:bc18c83e6bdf1b2988f4cf',
    messagingSenderId: '343864033374',
    projectId: 'dairy-management-27a57',
    storageBucket: 'dairy-management-27a57.firebasestorage.app',
  );
}
