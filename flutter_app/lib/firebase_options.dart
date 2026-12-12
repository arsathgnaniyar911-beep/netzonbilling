import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Firebase configuration preserving the existing production Netzone project
/// (`earnest-scholar-nq6d2`) and named Firestore database
/// (`ai-studio-06909e5f-7b58-4c79-81e4-6da886859eb5`).
///
/// NOTE: On Android, placing `google-services.json` in `android/app/` allows
/// `Firebase.initializeApp()` to load your Android `appId` automatically.
/// Alternatively, run `flutterfire configure --project=earnest-scholar-nq6d2`
/// to populate `androidAppId` below.
class DefaultFirebaseOptions {
  static const String projectId = 'earnest-scholar-nq6d2';
  static const String firestoreDatabaseId =
      'ai-studio-06909e5f-7b58-4c79-81e4-6da886859eb5';
  static const String webOAuthClientId =
      '329844716594-1ka2svuo4rcf4r737hqqc238h7ekof3h.apps.googleusercontent.com';

  static const String _androidAppIdPlaceholder = 'TODO_REPLACE_WITH_ANDROID_APP_ID';

  /// True once an Android Firebase App ID is populated in [android].
  static bool get hasConfiguredAndroidOptions =>
      android.appId != _androidAppIdPlaceholder;

  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are configured for Android and Web.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyAMRMX2_aLueupeEmNQ0W6M8Nn7uBePaL8',
    appId: '1:329844716594:web:b4215c0547eabfb763b82b',
    messagingSenderId: '329844716594',
    projectId: 'earnest-scholar-nq6d2',
    authDomain: 'earnest-scholar-nq6d2.firebaseapp.com',
    storageBucket: 'earnest-scholar-nq6d2.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyAMRMX2_aLueupeEmNQ0W6M8Nn7uBePaL8',
    // Replace with the Android App ID from Firebase Console -> Project Settings -> Android app,
    // or simply place android/app/google-services.json (handled automatically in main.dart).
    appId: _androidAppIdPlaceholder,
    messagingSenderId: '329844716594',
    projectId: 'earnest-scholar-nq6d2',
    storageBucket: 'earnest-scholar-nq6d2.firebasestorage.app',
  );
}
