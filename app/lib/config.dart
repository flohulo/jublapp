import 'package:flutter/foundation.dart';

import 'version.dart';

/// Zentrale Konfiguration. Alle Werte lassen sich beim Build per
/// `--dart-define=NAME=wert` überschreiben.
class AppConfig {
  AppConfig._();

  static const String version = appVersion;
  static const String buildNumber = appBuildNumber;

  /// Produktiv-Deployment, gegen das die native App (Android/Windows) spricht.
  static const String productionUrl =
      'https://jubla-wald-reporting.netlify.app';

  static const String _apiBaseUrlOverride = String.fromEnvironment(
    'API_BASE_URL',
  );

  /// Basis-URL für API, Formulare und Handbuch.
  ///
  /// Im Web ist sie leer (gleiche Origin wie die ausgelieferte App, damit das
  /// Auth-Cookie automatisch mitgesendet wird). Native Apps nutzen die
  /// Produktiv-URL.
  static String get baseUrl {
    if (_apiBaseUrlOverride.isNotEmpty) {
      return _apiBaseUrlOverride.replaceAll(RegExp(r'/+$'), '');
    }
    return kIsWeb ? '' : productionUrl;
  }

  /// Öffentliche URL des Handbuchs (MkDocs unter /handbuch).
  static String get handbookUrl => kIsWeb && _apiBaseUrlOverride.isEmpty
      ? '/handbuch/'
      : '${baseUrl.isEmpty ? productionUrl : baseUrl}/handbuch/';

  /// Datenschutzerklärung (Seite im Handbuch).
  static String get privacyUrl => '${handbookUrl}datenschutz/';

  /// Changelog (von release-please gepflegt).
  static const String changelogUrl =
      'https://github.com/flohulo/jublapp/blob/main/CHANGELOG.md';

  /// Neuestes Release (APK und Windows-ZIP hängen daran).
  static const String latestReleaseUrl =
      'https://github.com/flohulo/jublapp/releases/latest';
  static const String latestReleaseApiUrl =
      'https://api.github.com/repos/flohulo/jublapp/releases/latest';

  /// Padlet des Lagers (Einbettungs-Adresse).
  static const String padletUrl =
      'https://padlet.com/embed/s024ubhxblf5j103t2p9';

  /// Wetter-Standort (Wald/ZH).
  static const double weatherLat = 47.2753;
  static const double weatherLon = 8.9168;

  // GlitchTip (Sentry-kompatibel), wie in der PWA.
  static const String glitchtipHost = 'app.glitchtip.com';
  static const String glitchtipProjectId = '27686';
  static const String glitchtipKey = '6844209f01aa45e6b55f510ebd812e41';
  static const String environment = kReleaseMode ? 'production' : 'development';
}
