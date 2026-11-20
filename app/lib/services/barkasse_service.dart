import 'dart:convert';

import 'api_client.dart';

/// Eine Buchung im Kassenbuch. [betragRappen] ist bei Einnahmen positiv,
/// bei Ausgaben negativ.
class Buchung {
  const Buchung({
    required this.id,
    required this.datum,
    required this.beschreibung,
    required this.betragRappen,
    required this.erfasstVon,
  });

  factory Buchung.fromJson(Map<String, dynamic> json) => Buchung(
    id: (json['id'] as num).toInt(),
    datum: DateTime.parse(json['datum'] as String),
    beschreibung: json['beschreibung'] as String,
    betragRappen: (json['betragRappen'] as num).toInt(),
    erfasstVon: json['erfasstVon'] as String,
  );

  final int id;
  final DateTime datum;
  final String beschreibung;
  final int betragRappen;
  final String erfasstVon;
}

class Kassenbuch {
  const Kassenbuch({required this.saldoRappen, required this.buchungen});
  final int saldoRappen;
  final List<Buchung> buchungen;
}

/// Formatiert Rappen als Franken, z. B. `-1250` -> `-12.50`.
String formatChf(int rappen) {
  final sign = rappen < 0 ? '-' : '';
  final abs = rappen.abs();
  return '$sign${abs ~/ 100}.${(abs % 100).toString().padLeft(2, '0')}';
}

/// Kassenbuch der Barkasse (backend/functions/barkasse.mjs).
class BarkasseService {
  BarkasseService(this._api);

  static const String path = '/api/barkasse';

  final ApiClient _api;

  Future<Kassenbuch> load() async {
    final response = await _api.get(path);
    final data = _ensureOk(response.statusCode, response.bodyBytes);
    return Kassenbuch(
      saldoRappen: (data['saldoRappen'] as num).toInt(),
      buchungen: [
        for (final item in data['buchungen'] as List<dynamic>)
          Buchung.fromJson(item as Map<String, dynamic>),
      ],
    );
  }

  /// [datum] als `TT.MM.JJJJ`, [betrag] wie eingegeben (z. B. `12,50`).
  Future<void> add({
    required String datum,
    required bool einnahme,
    required String betrag,
    required String beschreibung,
    required String erfasstVon,
  }) => _send('POST', path, {
    'datum': datum,
    'art': einnahme ? 'einnahme' : 'ausgabe',
    'betrag': betrag,
    'beschreibung': beschreibung,
    'erfasstVon': erfasstVon,
  });

  Future<void> remove(int id) => _send('DELETE', '$path?id=$id');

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
