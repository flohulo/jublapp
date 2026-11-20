import 'dart:convert';
import 'dart:math';

import 'api_client.dart';

/// Ein Spiel aus der Spieledatenbank (Google Sheet, Tab «Spiele»).
class Spiel {
  const Spiel({
    required this.id,
    required this.name,
    this.beschreibung = '',
    this.kategorie = '',
    this.ort,
    this.kinderMin,
    this.kinderMax,
    this.alterMin,
    this.alterMax,
    this.dauer,
    this.material = '',
  });

  factory Spiel.fromJson(Map<String, dynamic> json) => Spiel(
    id: (json['id'] as num).toInt(),
    name: json['name'] as String,
    beschreibung: json['beschreibung'] as String? ?? '',
    kategorie: json['kategorie'] as String? ?? '',
    ort: SpielOrt.parse(json['ort'] as String?),
    kinderMin: (json['kinderMin'] as num?)?.toInt(),
    kinderMax: (json['kinderMax'] as num?)?.toInt(),
    alterMin: (json['alterMin'] as num?)?.toInt(),
    alterMax: (json['alterMax'] as num?)?.toInt(),
    dauer: (json['dauer'] as num?)?.toInt(),
    material: json['material'] as String? ?? '',
  );

  final int id;
  final String name;
  final String beschreibung;
  final String kategorie;

  /// Leer, wenn im Sheet nichts angegeben ist.
  final SpielOrt? ort;
  final int? kinderMin;
  final int? kinderMax;
  final int? alterMin;
  final int? alterMax;

  /// Ungefähre Dauer in Minuten.
  final int? dauer;
  final String material;
}

enum SpielOrt {
  drinnen,
  draussen,
  beides;

  static SpielOrt? parse(String? value) {
    for (final o in values) {
      if (o.name == value) return o;
    }
    return null;
  }
}

/// Filter der Spieleliste. Felder ohne Angabe im Sheet schliessen ein Spiel
/// nicht aus (lieber ein Spiel zu viel als eines verstecken).
class SpielFilter {
  const SpielFilter({
    this.query = '',
    this.kategorie,
    this.ort,
    this.kinder,
    this.alter,
    this.maxDauer,
  });

  final String query;
  final String? kategorie;

  /// Nur [SpielOrt.drinnen] oder [SpielOrt.draussen]; «beides» passt immer.
  final SpielOrt? ort;
  final int? kinder;
  final int? alter;
  final int? maxDauer;

  bool get isActive =>
      kategorie != null ||
      ort != null ||
      kinder != null ||
      alter != null ||
      maxDauer != null;

  SpielFilter copyWith({
    String? query,
    String? Function()? kategorie,
    SpielOrt? Function()? ort,
    int? Function()? kinder,
    int? Function()? alter,
    int? Function()? maxDauer,
  }) => SpielFilter(
    query: query ?? this.query,
    kategorie: kategorie != null ? kategorie() : this.kategorie,
    ort: ort != null ? ort() : this.ort,
    kinder: kinder != null ? kinder() : this.kinder,
    alter: alter != null ? alter() : this.alter,
    maxDauer: maxDauer != null ? maxDauer() : this.maxDauer,
  );

  SpielFilter cleared() => SpielFilter(query: query);

  bool matches(Spiel s) {
    final q = query.trim().toLowerCase();
    if (q.isNotEmpty &&
        !s.name.toLowerCase().contains(q) &&
        !s.beschreibung.toLowerCase().contains(q) &&
        !s.material.toLowerCase().contains(q) &&
        !s.kategorie.toLowerCase().contains(q)) {
      return false;
    }
    if (kategorie != null && s.kategorie != kategorie) return false;
    if (ort != null &&
        s.ort != null &&
        s.ort != SpielOrt.beides &&
        s.ort != ort) {
      return false;
    }
    if (!_inRange(kinder, s.kinderMin, s.kinderMax)) return false;
    if (!_inRange(alter, s.alterMin, s.alterMax)) return false;
    final dauer = s.dauer;
    if (maxDauer != null && dauer != null && dauer > maxDauer!) return false;
    return true;
  }

  static bool _inRange(int? value, int? min, int? max) {
    if (value == null) return true;
    if (min != null && value < min) return false;
    if (max != null && value > max) return false;
    return true;
  }

  List<Spiel> apply(List<Spiel> spiele) => spiele.where(matches).toList();
}

/// Lädt die Spiele vom Backend (`/api/spiele`).
class SpieleService {
  SpieleService(this._api, {Random? random}) : _random = random ?? Random();

  static const String path = '/api/spiele';

  final ApiClient _api;
  final Random _random;

  Future<List<Spiel>> load() async {
    final response = await _api.get(path);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      String? detail;
      try {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        if (data is Map && data['code'] is String) {
          detail = data['code'] as String;
        }
      } catch (_) {}
      throw ApiException(
        'failed',
        statusCode: response.statusCode,
        detail: detail,
      );
    }
    final data =
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    final spiele = [
      for (final item in data['spiele'] as List<dynamic>)
        Spiel.fromJson(item as Map<String, dynamic>),
    ];
    spiele.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return spiele;
  }

  /// Zufällige Reihenfolge für das Durchswipen.
  List<Spiel> shuffled(List<Spiel> spiele) =>
      List<Spiel>.of(spiele)..shuffle(_random);
}
