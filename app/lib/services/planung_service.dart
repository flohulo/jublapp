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

/// Stelle bei einer Gruppenstunde: Haupt- oder Hilfsleitung.
enum PlanungRolle {
  haupt,
  hilfs;

  /// Wert im API-Aufruf.
  String get api => name;
}

/// Ein Termin (eine Zeile im Sheet): entweder eine Gruppenstunde mit Haupt- und
/// Hilfsleitung oder ein Hinweis ohne Gruppenstunde (z. B. Ferien). [id] ist
/// die Zeilennummer im Sheet.
class PlanungTermin {
  const PlanungTermin({
    required this.id,
    required this.datum,
    required this.hinweis,
    required this.titel,
    required this.haupt,
    required this.hilfs,
    required this.bemerkung,
    required this.verlauf,
    required this.ausfall,
  });

  factory PlanungTermin.fromJson(Map<String, dynamic> json) {
    final hinweis = json['typ'] == 'hinweis';
    return PlanungTermin(
      id: (json['id'] as num).toInt(),
      datum: DateTime.parse(json['datum'] as String),
      hinweis: hinweis,
      titel: hinweis ? json['titel'] as String : '',
      haupt: hinweis ? '' : json['haupt'] as String,
      hilfs: hinweis ? '' : json['hilfs'] as String,
      bemerkung: json['bemerkung'] as String,
      verlauf: (json['verlauf'] as String?) ?? '',
      ausfall: (json['ausfall'] as String?) ?? '',
    );
  }

  final int id;
  final DateTime datum;

  /// `true` bei Ferien, Anlässen usw.: nichts einzutragen.
  final bool hinweis;

  /// Text des Hinweises (nur bei [hinweis]).
  final String titel;

  /// Eingetragene Namen, leer = noch offen.
  final String haupt;
  final String hilfs;
  final String bemerkung;

  /// Änderungsverlauf aus Spalte E des Sheets, eine Zeile je Änderung.
  final String verlauf;

  /// Grund, wenn die Gruppenstunde ausfällt (Spalte F), sonst leer.
  final String ausfall;

  String name(PlanungRolle rolle) =>
      rolle == PlanungRolle.haupt ? haupt : hilfs;

  bool get abgesagt => ausfall.isNotEmpty;

  bool get besetzt => haupt.isNotEmpty && hilfs.isNotEmpty;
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

  String _url(int semester) => '$path?semester=$semester';

  Future<void> eintragen(
    int semester,
    int terminId,
    PlanungRolle rolle,
    String name,
  ) => _send('POST', _url(semester), {
    'aktion': 'eintragen',
    'zeile': terminId,
    'rolle': rolle.api,
    'name': name,
  });

  /// [von] ist, wer die Änderung macht; [grund] steht im Verlauf des Sheets.
  Future<void> austragen(
    int semester,
    int terminId,
    PlanungRolle rolle,
    String name, {
    required String von,
    required String grund,
  }) => _send('POST', _url(semester), {
    'aktion': 'austragen',
    'zeile': terminId,
    'rolle': rolle.api,
    'name': name,
    'von': von,
    'grund': grund,
  });

  Future<void> wechseln(
    int semester,
    int terminId,
    PlanungRolle rolle, {
    required String alt,
    required String neu,
    required String von,
    required String grund,
  }) => _send('POST', _url(semester), {
    'aktion': 'wechseln',
    'zeile': terminId,
    'rolle': rolle.api,
    'alt': alt,
    'neu': neu,
    'von': von,
    'grund': grund,
  });

  /// [titel] nur bei Hinweisen (Text der Zeile).
  Future<void> bemerkungAendern(
    int semester,
    int terminId, {
    required String bemerkung,
    String? titel,
    required String von,
    required String grund,
  }) => _send('POST', _url(semester), {
    'aktion': 'bemerkung',
    'zeile': terminId,
    'bemerkung': bemerkung,
    'titel': ?titel,
    'von': von,
    'grund': grund,
  });

  /// Gruppenstunde fällt aus ([aus] true, [grund] steht auf der Karte) oder
  /// findet doch statt ([aus] false).
  Future<void> ausfallSetzen(
    int semester,
    int terminId, {
    required bool aus,
    required String von,
    required String grund,
  }) => _send('POST', _url(semester), {
    'aktion': 'ausfall',
    'zeile': terminId,
    'ausfall': aus,
    'von': von,
    'grund': grund,
  });

  /// [datum] als `TT.MM.JJJJ`.
  Future<void> terminAnlegen(
    int semester, {
    required String datum,
    required bool hinweis,
    String titel = '',
    String bemerkung = '',
    required String von,
  }) => _send('POST', _url(semester), {
    'aktion': 'termin',
    'datum': datum,
    'typ': hinweis ? 'hinweis' : 'gruppenstunde',
    'titel': titel,
    'bemerkung': bemerkung,
    'von': von,
  });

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
