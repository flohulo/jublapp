import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config.dart';
import '../router.dart';
import 'api_client.dart';
import 'lager_service.dart';

/// Ein Schubladen-Code: Artikel (und Menge), der per QR-Code oder NFC-Kleber
/// auf die Einkaufsliste kommt.
class EinkaufVorlage {
  const EinkaufVorlage({
    required this.id,
    required this.artikel,
    required this.menge,
    this.ohneLogin = false,
    this.mengeFrei = false,
  });

  factory EinkaufVorlage.fromJson(Map<String, dynamic> json) => EinkaufVorlage(
    id: (json['id'] as num).toInt(),
    artikel: json['artikel'] as String,
    menge: (json['menge'] as String?) ?? '',
    ohneLogin: json['ohneLogin'] == true,
    mengeFrei: json['mengeFrei'] == true,
  );

  final int id;
  final String artikel;
  final String menge;

  /// Hinzufügen per Code geht auch ohne PIN-Anmeldung.
  final bool ohneLogin;

  /// Wer scannt, gibt die Menge selbst ein ([menge] ist die Vorgabe).
  final bool mengeFrei;
}

/// Der Code verlangt die PIN-Anmeldung, die Person ist nicht angemeldet.
class LoginRequiredException implements Exception {
  const LoginRequiredException();
  @override
  String toString() => 'LoginRequiredException';
}

/// Schubladen-Codes.
///
/// Scannen ([scanLoad], [scanAdd]) läuft über `/api/schublade`
/// (backend/functions/schublade.mjs), auch ohne PIN-Anmeldung, wenn der Code
/// das erlaubt. Verwalten läuft über `/api/einkauf-vorlage` und verlangt die
/// Admin-Anmeldung (Netlify Identity), die [LagerService] hält.
class VorlageService {
  VorlageService(this._api, this._admin);

  static const String path = '/api/einkauf-vorlage';
  static const String scanPath = '/api/schublade';

  final ApiClient _api;
  final LagerService _admin;

  /// Link für QR-Code bzw. NFC-Kleber. Im Web die eigene Adresse, in den
  /// nativen Apps die Produktiv-URL (der Link öffnet die Web-App).
  static String link(int id) {
    final base = AppConfig.baseUrl.isNotEmpty
        ? AppConfig.baseUrl
        : (kIsWeb ? Uri.base.origin : AppConfig.productionUrl);
    return '$base${Routes.einkauf}?${Routes.vorlageParam}=$id';
  }

  /// Code für das Scannen laden. Wirft [LoginRequiredException], wenn der Code
  /// die Anmeldung verlangt und niemand angemeldet ist. Bewusst über
  /// [ApiClient.send], damit ein 401 nicht die Sitzung beendet.
  Future<EinkaufVorlage> scanLoad(int id) async {
    final data = _ensureScan(await _api.send('GET', '$scanPath?id=$id'));
    return EinkaufVorlage.fromJson(data['vorlage'] as Map<String, dynamic>);
  }

  /// Setzt den Artikel des Codes auf die Einkaufsliste. [menge] zählt nur bei
  /// Codes mit [EinkaufVorlage.mengeFrei]; leer heisst Vorgabe.
  Future<void> scanAdd(int id, {String? menge}) async => _ensureScan(
    await _api.send('POST', '$scanPath?id=$id', jsonBody: {'menge': ?menge}),
  );

  Map<String, dynamic> _ensureScan(http.Response response) {
    if (response.statusCode == 401) throw const LoginRequiredException();
    return _ensureOk(response);
  }

  Future<List<EinkaufVorlage>> loadAll() async {
    final data = _ensureOk(await _admin.adminRequest('GET', '$path?all=1'));
    return [
      for (final v in data['vorlagen'] as List<dynamic>)
        EinkaufVorlage.fromJson(v as Map<String, dynamic>),
    ];
  }

  Future<void> create(VorlageInput input) async =>
      _ensureOk(await _admin.adminRequest('POST', path, body: input.toJson()));

  Future<void> update(int id, VorlageInput input) async => _ensureOk(
    await _admin.adminRequest('PUT', '$path?id=$id', body: input.toJson()),
  );

  Future<void> remove(int id) async =>
      _ensureOk(await _admin.adminRequest('DELETE', '$path?id=$id'));

  /// Fehlercode des Servers (z. B. `not_found`) steht in [ApiException.message].
  Map<String, dynamic> _ensureOk(http.Response response) {
    Map<String, dynamic>? data;
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) data = decoded;
    } catch (_) {}
    final status = response.statusCode;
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

/// Eingaben der Verwaltung für einen Schubladen-Code.
class VorlageInput {
  const VorlageInput({
    required this.artikel,
    required this.menge,
    required this.ohneLogin,
    required this.mengeFrei,
  });

  final String artikel;
  final String menge;
  final bool ohneLogin;
  final bool mengeFrei;

  Map<String, Object?> toJson() => {
    'artikel': artikel,
    'menge': menge,
    'ohneLogin': ohneLogin,
    'mengeFrei': mengeFrei,
  };
}
