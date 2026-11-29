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
  });

  factory EinkaufVorlage.fromJson(Map<String, dynamic> json) => EinkaufVorlage(
    id: (json['id'] as num).toInt(),
    artikel: json['artikel'] as String,
    menge: (json['menge'] as String?) ?? '',
  );

  final int id;
  final String artikel;
  final String menge;
}

/// Schubladen-Codes (backend/functions/einkauf-vorlage.mjs).
///
/// Einen Code lesen darf jede mit PIN angemeldete Person; verwalten nur mit
/// der Admin-Anmeldung (Netlify Identity), die [LagerService] hält.
class VorlageService {
  VorlageService(this._api, this._admin);

  static const String path = '/api/einkauf-vorlage';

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

  Future<EinkaufVorlage> load(int id) async {
    final response = await _api.get('$path?id=$id');
    final data = _ensureOk(response);
    return EinkaufVorlage.fromJson(data['vorlage'] as Map<String, dynamic>);
  }

  Future<List<EinkaufVorlage>> loadAll() async {
    final data = _ensureOk(await _admin.adminRequest('GET', '$path?all=1'));
    return [
      for (final v in data['vorlagen'] as List<dynamic>)
        EinkaufVorlage.fromJson(v as Map<String, dynamic>),
    ];
  }

  Future<void> create(String artikel, String menge) async => _ensureOk(
    await _admin.adminRequest(
      'POST',
      path,
      body: {'artikel': artikel, 'menge': menge},
    ),
  );

  Future<void> update(int id, String artikel, String menge) async => _ensureOk(
    await _admin.adminRequest(
      'PUT',
      '$path?id=$id',
      body: {'artikel': artikel, 'menge': menge},
    ),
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
