import 'dart:convert';

import 'package:http/http.dart' as http;

import 'api_client.dart';

/// Ein Lager mit eigenem Padlet.
class Lager {
  const Lager({
    required this.id,
    required this.name,
    required this.padletUrl,
    required this.aktiv,
  });

  factory Lager.fromJson(Map<String, dynamic> json) => Lager(
    id: (json['id'] as num).toInt(),
    name: json['name'] as String,
    padletUrl: json['padletUrl'] as String,
    aktiv: json['aktiv'] as bool,
  );

  final int id;
  final String name;
  final String padletUrl;
  final bool aktiv;
}

enum AdminLoginResult { success, invalid, failed }

/// Die Admin-Anmeldung (Netlify Identity) ist abgelaufen oder fehlt.
class AdminExpiredException implements Exception {
  const AdminExpiredException();
  @override
  String toString() => 'AdminExpiredException';
}

/// Lager laden und verwalten.
///
/// Aktive Lager sieht jeder angemeldete Nutzer. Verwalten dürfen nur
/// Identity-Nutzer: Das JWT bleibt nur im Speicher und wird als
/// `Authorization: Bearer` mitgesendet (Identity-Tokens laufen nach rund
/// einer Stunde ab).
class LagerService {
  LagerService(this._api);

  static const String path = '/api/lager';
  static const String _identityTokenPath = '/.netlify/identity/token';

  final ApiClient _api;
  String? _identityToken;

  bool get isAdmin => _identityToken != null;

  Future<List<Lager>> loadActive() async {
    final response = await _api.get(path);
    return _parseList(response.statusCode, response.bodyBytes);
  }

  Future<List<Lager>> loadAll() async {
    final response = await _admin('GET', '$path?all=1');
    return _parseList(response.statusCode, response.bodyBytes);
  }

  Future<AdminLoginResult> adminLogin(String email, String password) async {
    try {
      final response = await _api.postFormRaw(_identityTokenPath, {
        'grant_type': 'password',
        'username': email.trim(),
        'password': password,
      });
      if (response.statusCode == 400 || response.statusCode == 401) {
        return AdminLoginResult.invalid;
      }
      if (response.statusCode != 200) return AdminLoginResult.failed;
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      final token = data is Map ? data['access_token'] : null;
      if (token is! String || token.isEmpty) return AdminLoginResult.failed;
      _identityToken = token;
      return AdminLoginResult.success;
    } catch (_) {
      return AdminLoginResult.failed;
    }
  }

  void adminLogout() => _identityToken = null;

  Future<void> create({
    required String name,
    required String padletUrl,
    required bool aktiv,
  }) async {
    final response = await _admin(
      'POST',
      path,
      body: {'name': name, 'padletUrl': padletUrl, 'aktiv': aktiv},
    );
    _ensureOk(response.statusCode, response.bodyBytes);
  }

  Future<void> update(
    int id, {
    String? name,
    String? padletUrl,
    bool? aktiv,
  }) async {
    final response = await _admin(
      'PUT',
      '$path?id=$id',
      body: {'name': ?name, 'padletUrl': ?padletUrl, 'aktiv': ?aktiv},
    );
    _ensureOk(response.statusCode, response.bodyBytes);
  }

  Future<void> remove(int id) async {
    final response = await _admin('DELETE', '$path?id=$id');
    _ensureOk(response.statusCode, response.bodyBytes);
  }

  /// Anfrage mit der Admin-Anmeldung, auch für andere Verwaltungen
  /// (Schubladen-Codes der Einkaufsliste, siehe vorlage_service.dart).
  Future<http.Response> adminRequest(
    String method,
    String url, {
    Map<String, Object?>? body,
  }) => _admin(method, url, body: body);

  Future<http.Response> _admin(
    String method,
    String url, {
    Map<String, Object?>? body,
  }) async {
    final token = _identityToken;
    if (token == null) throw const AdminExpiredException();
    final response = await _api.send(
      method,
      url,
      headers: {'Authorization': 'Bearer $token'},
      jsonBody: body,
    );
    if (response.statusCode == 401 || response.statusCode == 403) {
      _identityToken = null;
      throw const AdminExpiredException();
    }
    return response;
  }

  List<Lager> _parseList(int status, List<int> bytes) {
    _ensureOk(status, bytes);
    final data = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    return [
      for (final item in data['lager'] as List<dynamic>)
        Lager.fromJson(item as Map<String, dynamic>),
    ];
  }

  /// Fehlercode des Servers (z. B. `invalid_url`) steht in [ApiException.message],
  /// der technische Code für die Fehlersuche in [ApiException.detail].
  void _ensureOk(int status, List<int> bytes) {
    if (status >= 200 && status < 300) return;
    var code = 'failed';
    String? detail;
    try {
      final data = jsonDecode(utf8.decode(bytes));
      if (data is Map && data['error'] is String) code = data['error'] as String;
      if (data is Map && data['code'] is String) detail = data['code'] as String;
    } catch (_) {}
    throw ApiException(code, statusCode: status, detail: detail);
  }
}
