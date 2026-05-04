import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError(
        'Web platform is not supported for this app.',
      );
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCr_09_b-kSLteKZcvdbTjeKSwvAZ2G6ZI',
    appId: '1:291226770958:android:2b54c659eae2f0072ae65f',
    messagingSenderId: '291226770958',
    projectId: 'smarthelmet1-b01b3',
    storageBucket: 'smarthelmet1-b01b3.appspot.com',
  );
}