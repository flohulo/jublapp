import 'dart:convert';

import 'api_client.dart';

/// Ein Artikel auf der gemeinsamen Einkaufsliste.
class EinkaufArtikel {
  const EinkaufArtikel({
    required this.id,
    required this.artikel,
    required this.menge,
    required this.erledigt,
  });

  factory EinkaufArtikel.fromJson(Map<String, dynamic> json) => EinkaufArtikel(
    id: (json['id'] as num).toInt(),
    artikel: json['artikel'] as String,
    menge: (json['menge'] as String?) ?? '',
    erledigt: json['erledigt'] as bool,
  );

  final int id;
  final String artikel;
  final String menge;
  final bool erledigt;
}

/// Gemeinsame Einkaufsliste (backend/functions/einkauf.mjs). Alle mit PIN
/// angemeldeten Nutzer sehen und bearbeiten dieselbe Liste.
class EinkaufService {
  EinkaufService(this._api);

  static const String path = '/api/einkauf';

  final ApiClient _api;

  Future<List<EinkaufArtikel>> load() async {
    final response = await _api.get(path);
    final data = _ensureOk(response.statusCode, response.bodyBytes);
    return [
      for (final item in data['artikel'] as List<dynamic>)
        EinkaufArtikel.fromJson(item as Map<String, dynamic>),
    ];
  }

  Future<void> add(String artikel, String menge) =>
      _send('POST', path, {'artikel': artikel, 'menge': menge});

  Future<void> setDone(int id, bool erledigt) =>
      _send('PUT', '$path?id=$id', {'erledigt': erledigt});

  Future<void> remove(int id) => _send('DELETE', '$path?id=$id');

  Future<void> removeDone() => _send('DELETE', '$path?erledigt=1');

  Future<void> _send(
    String method,
    String url, [
    Map<String, Object?>? body,
  ]) async {
    final response = await _api.send(method, url, jsonBody: body);
    if (response.statusCode == 401 || response.statusCode == 403) {
      // Wie bei get(): zurück zum Login.
      _api.onUnauthorized?.call();
      throw UnauthorizedException(response.statusCode);
    }
    _ensureOk(response.statusCode, response.bodyBytes);
  }

  /// Fehlercode des Servers (z. B. `list_full`) steht in [ApiException.message],
  /// der technische Code für die Fehlersuche in [ApiException.detail].
  Map<String, dynamic> _ensureOk(int status, List<int> bytes) {
    Map<String, dynamic>? data;
    try {
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is Map<String, dynamic>) data = decoded;
    } catch (_) {}
    if (status >= 200 && status < 300 && data != null) return data;
    final code = data?['error'];
    final detail = data?['code'];
    throw ApiException(
      code is String ? code : 'failed',
      statusCode: status,
      detail: detail is String ? detail : null,
    );
  }
}
