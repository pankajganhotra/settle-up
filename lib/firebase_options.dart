import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

/// Web-only Firebase config (public). Android/iOS read their native
/// google-services config, so `main.dart` only passes this when `kIsWeb`.
class DefaultFirebaseOptions {
  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyAV6lsmkzIxeT34Fs1BuXL8PpYTlBFkLTw',
    appId: '1:732778224705:web:d2ee4bad10316f644b7ac0',
    messagingSenderId: '732778224705',
    projectId: 'settle-up-fb6a2',
    authDomain: 'settle-up-fb6a2.firebaseapp.com',
    storageBucket: 'settle-up-fb6a2.firebasestorage.app',
  );

  static FirebaseOptions get currentPlatform => web;
}
