import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;

    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
      case TargetPlatform.windows:
      case TargetPlatform.linux:
      case TargetPlatform.fuchsia:
        throw UnsupportedError(
          'Firebase ainda não foi configurado para esta plataforma. '
          'Execute flutterfire configure antes de gerar o aplicativo nativo.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyDJCqUA-k4DnCH2lSmFpyk4e0rR9Neqyt8',
    appId: '1:504722965952:web:e92842d0e599554c21f425',
    messagingSenderId: '504722965952',
    projectId: 'app-financas-d9aca',
    authDomain: 'app-financas-d9aca.firebaseapp.com',
    storageBucket: 'app-financas-d9aca.firebasestorage.app',
    measurementId: 'G-SRM7Q31STS',
  );
}
