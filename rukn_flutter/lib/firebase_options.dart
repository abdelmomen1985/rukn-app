// Firebase config of the customer app (com.ruknthamin.app) in the `rukn-staff-app` project.
// Same shape as `flutterfire configure` writes; see README → Push notifications.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) throw UnsupportedError('Firebase is not configured for web.');
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => android,
      TargetPlatform.iOS => ios,
      _ => throw UnsupportedError('Firebase is not configured for this platform.'),
    };
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCXwM6IxI3N19dzykmJmZudATzn85Huorc',
    appId: '1:235214959450:android:48793ae8e01491ee243963',
    messagingSenderId: '235214959450',
    projectId: 'rukn-staff-app',
    storageBucket: 'rukn-staff-app.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyDgdcL2f4bZ0i-FB-pQAEEP6ZiHt_IF-JA',
    appId: '1:235214959450:ios:2465000c2aaac2c5243963',
    messagingSenderId: '235214959450',
    projectId: 'rukn-staff-app',
    storageBucket: 'rukn-staff-app.firebasestorage.app',
    iosBundleId: 'com.ruknthamin.app',
  );
}
