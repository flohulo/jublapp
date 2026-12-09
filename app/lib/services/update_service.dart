import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';

/// Eine neuere App-Version, die zum Download bzw. Neuladen bereitsteht.
class AppUpdate {
  const AppUpdate(this.version);
  final String version;
}

/// Ergebnis einer von Hand ausgelösten Versionsprüfung.
enum UpdateCheckResult { available, upToDate, failed }

/// Prüft beim Start der App, ob eine neuere Version verfügbar ist.
///
/// - Web: Vergleich mit der `version.json`, die der Flutter-Build neben die
///   App legt (die geladene App kann dadurch veraltet sein).
/// - Android/Windows: Vergleich mit dem neuesten GitHub-Release.
///
/// Fehler (offline, Rate-Limit, privates Repository) bleiben stumm: ein
/// fehlgeschlagener Check darf die App nie stören.
class UpdateService extends ChangeNotifier {
  UpdateService({
    http.Client? client,
    this._prefs,
    this._currentVersion = AppConfig.version,
    String? baseUrl,
    bool? isWeb,
  }) : _client = client ?? http.Client(),
       _baseUrl = baseUrl ?? AppConfig.baseUrl,
       _isWeb = isWeb ?? kIsWeb;

  static const String _dismissedKey = 'update_dismissed';
  static const Duration _timeout = Duration(seconds: 8);

  final http.Client _client;
  final SharedPreferences? _prefs;
  final String _currentVersion;
  final String _baseUrl;
  final bool _isWeb;

  bool _checked = false;
  AppUpdate? _available;

  /// Verfügbares, noch nicht weggeklicktes Update.
  AppUpdate? get available => _available;

  /// Im Web wird die App neu geladen, sonst die Release-Seite geöffnet.
  bool get reloadsInPlace => _isWeb;

  /// Installierte Version, z. B. `0.15.0`.
  String get currentVersion => _currentVersion;

  /// Prüft einmal pro App-Start.
  Future<void> check() async {
    if (_checked) return;
    _checked = true;
    try {
      final remote = await _fetchLatestVersion().timeout(_timeout);
      if (remote == null || !isNewer(remote, _currentVersion)) return;
      if (_prefs?.getString(_dismissedKey) == remote) return;
      _available = AppUpdate(remote);
      notifyListeners();
    } catch (_) {
      // Bewusst ignoriert, siehe Klassenkommentar.
    }
  }

  /// Prüfung von Hand (Menü "Version prüfen"). Anders als [check] läuft sie
  /// bei jedem Aufruf, meldet Fehler und zeigt auch eine zuvor mit "Später"
  /// ausgeblendete Version wieder an.
  Future<UpdateCheckResult> checkNow() async {
    _checked = true;
    try {
      final remote = await _fetchLatestVersion().timeout(_timeout);
      if (remote == null) return UpdateCheckResult.failed;
      if (!isNewer(remote, _currentVersion)) return UpdateCheckResult.upToDate;
      _available = AppUpdate(remote);
      notifyListeners();
      return UpdateCheckResult.available;
    } catch (_) {
      return UpdateCheckResult.failed;
    }
  }

  /// "Später": Das Banner verschwindet und kommt erst bei einer noch
  /// neueren Version wieder.
  Future<void> dismiss() async {
    final update = _available;
    if (update == null) return;
    _available = null;
    notifyListeners();
    try {
      await _prefs?.setString(_dismissedKey, update.version);
    } catch (_) {}
  }

  Future<String?> _fetchLatestVersion() async {
    if (_isWeb) {
      // "?t=" statt "?v=": Der Flutter-Service-Worker schneidet "?v=" ab und
      // würde sonst die zwischengespeicherte Datei liefern.
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final response = await _client.get(
        Uri.parse('$_baseUrl/version.json?t=$stamp'),
      );
      if (response.statusCode != 200) return null;
      final json = jsonDecode(response.body);
      return json is Map ? _versionOf('${json['version']}') : null;
    }
    final response = await _client.get(
      Uri.parse(AppConfig.latestReleaseApiUrl),
      headers: {'Accept': 'application/vnd.github+json'},
    );
    if (response.statusCode != 200) return null;
    final json = jsonDecode(utf8.decode(response.bodyBytes));
    return json is Map ? _versionOf('${json['tag_name']}') : null;
  }

  /// Zieht `1.2.3` aus `1.2.3` oder einem Tag wie `jubla-reporting-v1.2.3`.
  static String? _versionOf(String text) =>
      RegExp(r'(\d+\.\d+\.\d+)\s*$').firstMatch(text)?.group(1);

  /// `true`, wenn [remote] eine höhere Version als [local] ist.
  @visibleForTesting
  static bool isNewer(String remote, String local) {
    final a = _parts(remote);
    final b = _parts(local);
    if (a == null || b == null) return false;
    for (var i = 0; i < 3; i++) {
      if (a[i] != b[i]) return a[i] > b[i];
    }
    return false;
  }

  static List<int>? _parts(String version) {
    final match = RegExp(r'^(\d+)\.(\d+)\.(\d+)').firstMatch(version.trim());
    if (match == null) return null;
    return [for (var i = 1; i <= 3; i++) int.parse(match.group(i)!)];
  }
}
