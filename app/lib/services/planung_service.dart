import 'dart:convert';

import 'package:http/http.dart' as http;

import 'api_client.dart';
import 'lager_service.dart';

/// Ein Semester mit eigenem Google Sheet.
class PlanungSemester {
  const PlanungSemester({required this.id, required this.name});

  factory PlanungSemester.fromJson(Map<String, dynamic> json) =>
      PlanungSemester(
        id: (json['id'] as num).toInt(),
        name: json['name'] as String,
      );

  final int id;
  final String name;
}

/// Ein Gruppenstunden-Termin (eine Zeile im Sheet) mit den eingetragenen
/// Leitenden. [id] ist die Zeilennummer im Sheet.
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
        (e as Map<String, dynamic>)['name'] as String,
    ],
  );

  final int id;
  final DateTime datum;
  final String titel;
  final int benoetigt;
  final List<String> leitende;

  int get fehlend =>
      benoetigt > leitende.length ? benoetigt - leitende.length : 0;
}

/// Antwort der Leiterplanung: alle Semester, das angezeigte und dessen Termine.
class PlanungDaten {
  const PlanungDaten({
    required this.semester,
    required this.aktiv,
    required this.termine,
  });

  final List<PlanungSemester> semester;

  /// ID des angezeigten Semesters, `null` ohne Semester.
  final int? aktiv;
  final List<PlanungTermin> termine;
}

/// Leiterplanung (backend/functions/planung.mjs): Die Gruppenstunden stehen je
/// Semester in einem Google Sheet. Hier werden sie gelesen und Leitende ein-
/// und ausgetragen. Semester hinzufügen und entfernen verlangt die
/// Admin-Anmeldung (Netlify Identity), die [LagerService] hält; ohne sie wirft
/// die Methode [AdminExpiredException].
class PlanungService {
  PlanungService(this._api, this._admin);

  static const String path = '/api/planung';

  final ApiClient _api;
  final LagerService _admin;

  /// Termine ab heute; ohne [semester] das neuste Semester.
  Future<PlanungDaten> load({int? semester}) async {
    final response = await _api.get(
      semester == null ? path : '$path?semester=$semester',
    );
    final data = _ensureOk(response);
    return PlanungDaten(
      semester: _semester(data),
      aktiv: (data['aktiv'] as num?)?.toInt(),
      termine: [
        for (final t in data['termine'] as List<dynamic>)
          PlanungTermin.fromJson(t as Map<String, dynamic>),
      ],
    );
  }

  /// Nur die Semester (ohne das Sheet zu lesen) und das Konto, für das jedes
  /// Sheet zum Bearbeiten freizugeben ist. Für die Verwaltung.
  Future<({List<PlanungSemester> semester, String konto})>
  loadSemester() async {
    final data = _ensureOk(await _api.get('$path?nur_semester=1'));
    return (semester: _semester(data), konto: (data['konto'] as String?) ?? '');
  }

  List<PlanungSemester> _semester(Map<String, dynamic> data) => [
    for (final s in data['semester'] as List<dynamic>)
      PlanungSemester.fromJson(s as Map<String, dynamic>),
  ];

  /// [link] ist der Link zum Google Sheet.
  Future<void> addSemester({
    required String name,
    required String link,
  }) async => _ensureOk(
    await _admin.adminRequest('POST', path, body: {'name': name, 'link': link}),
  );

  Future<void> removeSemester(int id) async =>
      _ensureOk(await _admin.adminRequest('DELETE', '$path?semester=$id'));

  Future<void> eintragen(int semester, int terminId, String name) =>
      _send('POST', '$path?semester=$semester&zeile=$terminId', {'name': name});

  Future<void> austragen(int semester, int terminId, String name) => _send(
    'DELETE',
    '$path?semester=$semester&zeile=$terminId&name=${Uri.encodeQueryComponent(name)}',
  );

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
    _ensureOk(response);
  }

  /// Fehlercode des Servers (z. B. `duplicate`) steht in [ApiException.message].
  Map<String, dynamic> _ensureOk(http.Response response) {
    final status = response.statusCode;
    Map<String, dynamic>? data;
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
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
