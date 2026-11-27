import 'package:flutter/foundation.dart';

/// Configuration injectée à la compilation :
///   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080 --dart-define=MAPS_ENABLED=true
class AppConfig {
  AppConfig._();

  static const String _configuredApiBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// URL du backend, sans "/" final. Les téléphones réels doivent utiliser l'IP du PC.
  static String get apiBaseUrl {
    if (_configuredApiBaseUrl.isNotEmpty) return _configuredApiBaseUrl;
    if (kIsWeb ||
        defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.linux) {
      return 'http://localhost:8080';
    }
    return 'http://10.0.2.2:8080';
  }

  /// Activer les cartes Google (nécessite la clé Maps dans AndroidManifest.xml).
  static const bool mapsEnabled = bool.fromEnvironment('MAPS_ENABLED', defaultValue: false);

  static const String googleWebClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');
  static const String googleIosClientId = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');
  static const String facebookAppId = String.fromEnvironment('FACEBOOK_APP_ID');

  static bool get googleSignInConfigured => googleWebClientId.isNotEmpty;
  static bool get facebookSignInConfigured => facebookAppId.isNotEmpty;
}
