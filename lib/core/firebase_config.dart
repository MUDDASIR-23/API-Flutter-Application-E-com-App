import 'package:firebase_core/firebase_core.dart';

/// Compile-time Firebase configuration.
///
/// Alongside runs in a clearly-labelled local Demo Mode until Firebase credentials
/// are supplied. Provide them with `--dart-define-from-file=firebase.env.json`
/// (see `firebase.env.example.json` and README.md). No secrets are committed.
class FirebaseConfig {
  FirebaseConfig._();

  static const String apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const String appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const String messagingSenderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
  );
  static const String projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const String storageBucket = String.fromEnvironment(
    'FIREBASE_STORAGE_BUCKET',
  );
  static const String measurementId = String.fromEnvironment(
    'FIREBASE_MEASUREMENT_ID',
  );

  /// Web OAuth client ID used as `serverClientId` by Google Sign-In on Android.
  static const String googleServerClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
  );

  static bool get isConfigured =>
      apiKey.isNotEmpty &&
      appId.isNotEmpty &&
      messagingSenderId.isNotEmpty &&
      projectId.isNotEmpty;

  static FirebaseOptions get options => FirebaseOptions(
    apiKey: apiKey,
    appId: appId,
    messagingSenderId: messagingSenderId,
    projectId: projectId,
    storageBucket: storageBucket.isEmpty
        ? '$projectId.firebasestorage.app'
        : storageBucket,
    measurementId: measurementId.isEmpty ? null : measurementId,
  );
}
