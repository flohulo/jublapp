import 'dart:convert';

import 'api_client.dart';

/// Eine eingetragene Person bei einem Termin.
class PlanungEintrag {
  const PlanungEintrag({required this.id, required this.name});
  final int id;
  final String name;
}

/// Ein Gruppenstunden-Termin mit den eingetragenen Leitenden.
class PlanungTermin {
  const PlanungTermin({
    required this.id,
    required this.datum,
    required this.titel,
    required this.benoetigt,
    required this.leitende,
  });

  factory PlanungTermin.fromJson(Map<String, dynamic> json) => PlanungTermin(
    id: (json['id'] as num).toInt(),
    datum: DateTime.parse(json['datum'] as String),
    titel: json['titel'] as String,
    benoetigt: (json['benoetigt'] as num).toInt(),
    leitende: [
      for (final e in json['leitende'] as List<dynamic>)
        PlanungEintrag(
          id: ((e as Map<String, dynamic>)['id'] as num).toInt(),
          name: e['name'] as String,
        ),
    ],
  );

  final int id;
  final DateTime datum;
  final String titel;
  final int benoetigt;
  final List<PlanungEintrag> leitende;

  int get fehlend =>
      benoetigt > leitende.length ? benoetigt - leitende.length : 0;
}

/// Leiterplanung (backend/functions/planung.mjs): Termine ab heute, ein- und
/// austragen.
class PlanungService {
  PlanungService(this._api);

  static const String path = '/api/planung';

  final ApiClient _api;

  Future<List<PlanungTermin>> load() async {
    final response = await _api.get(path);
    final data = _ensureOk(response.statusCode, response.bodyBytes);
    return [
      for (final t in data['termine'] as List<dynamic>)
        PlanungTermin.fromJson(t as Map<String, dynamic>),
    ];
  }

  /// [datum] als `TT.MM.JJJJ`.
  Future<void> addTermin({
    required String datum,
    required String titel,
    required int benoetigt,
  }) => _send('POST', path, {
    'datum': datum,
    'titel': titel,
    'benoetigt': benoetigt,
  });

  Future<void> removeTermin(int id) => _send('DELETE', '$path?id=$id');

  Future<void> eintragen(int terminId, String name) =>
      _send('POST', '$path?termin=$terminId', {'name': name});

  Future<void> austragen(int eintragId) =>
      _send('DELETE', '$path?eintrag=$eintragId');

  Future<void> _send(
    String method,
    String url, [
    Map<String, Object?>? body,
  ]) async {
    final response = await _api.send(method, url, jsonBody: body);
    if (response.statusCode == 401 || response.statusCode == 403) {
      _api.onUnauthorized?.call();
      throw UnauthorizedException(response.statusCode);
    }
    _ensureOk(response.statusCode, response.bodyBytes);
  }

  /// Fehlercode des Servers (z. B. `duplicate`) steht in [ApiException.message].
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
