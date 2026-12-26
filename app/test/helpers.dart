import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jublapp/app.dart';
import 'package:jublapp/i18n/i18n.dart';
import 'package:jublapp/main.dart' show appProviders;
import 'package:jublapp/services/api_client.dart';
import 'package:jublapp/services/auth_service.dart';
import 'package:jublapp/services/einkauf_service.dart';
import 'package:jublapp/services/error_reporter.dart';
import 'package:jublapp/services/file_saver.dart';
import 'package:jublapp/services/forms_service.dart';
import 'package:jublapp/services/lager_service.dart';
import 'package:jublapp/services/planung_service.dart';
import 'package:jublapp/services/platform_services.dart';
import 'package:jublapp/services/update_service.dart';
import 'package:jublapp/services/weather_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 1×1-PNG für Foto-Tests.
final Uint8List tinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

class RecordedRequest {
  RecordedRequest(this.method, this.url, this.headers, this.body);
  final String method;
  final Uri url;
  final Map<String, String> headers;
  final String body;

  Map<String, dynamic> get json => jsonDecode(body) as Map<String, dynamic>;
  Map<String, String> get form => Uri.splitQueryString(body);
  @override
  String toString() => '$method $url';
}

class FakeUrlOpener implements UrlOpener {
  final List<Uri> opened = [];
  bool result = true;

  @override
  Future<bool> open(Uri uri, {bool sameTab = false}) async {
    opened.add(uri);
    return result;
  }
}

class FakeFileSaver implements FileSaver {
  @override
  bool supported = true;
  final List<(String, Uint8List, String)> saved = [];

  @override
  Future<String> save(String name, Uint8List bytes, String mimeType) async {
    saved.add((name, bytes, mimeType));
    return name;
  }
}

class FakePhotoPicker implements PhotoPicker {
  @override
  bool cameraSupported = true;
  List<PickedPhoto> gallery = [
    PickedPhoto(name: 'a.png', bytes: tinyPng, mimeType: 'image/png'),
  ];
  PickedPhoto? camera = PickedPhoto(name: 'cam.jpg', bytes: tinyPng);

  @override
  Future<List<PickedPhoto>> pickFromGallery() async => gallery;

  @override
  Future<PickedPhoto?> takePhoto() async => camera;
}

final sampleWeather = {
  'current': {
    'time': '2026-10-30T10:00',
    'temperature_2m': 12.4,
    'relative_humidity_2m': 81,
    'weather_code': 63,
    'wind_speed_10m': 7.2,
    'precipitation': 0.0,
  },
  'hourly': {
    'time': [
      for (var h = 0; h < 48; h++)
        '2026-10-${30 + h ~/ 24}T${(h % 24).toString().padLeft(2, '0')}:00',
    ],
    'temperature_2m': [for (var h = 0; h < 48; h++) 10.0 + h % 5],
    'weather_code': [for (var h = 0; h < 48; h++) h.isEven ? 3 : 61],
  },
  'daily': {
    'time': [
      '2026-10-30',
      '2026-10-31',
      '2026-11-01',
      '2026-11-02',
      '2026-11-03',
      '2026-11-04',
      '2026-11-05',
    ],
    'weather_code': [63, 3, 0, 95, 71, 45, 61],
    'temperature_2m_max': [13.0, 11.5, 9.0, 8.0, 3.0, 5.0, 7.0],
    'temperature_2m_min': [8.0, 6.0, 4.0, 3.0, -1.0, 0.0, 2.0],
    'rain_sum': [4.2, 0.0, 0.0, 1.0, 0.0, 0.0, 2.5],
  },
};

/// Gebündelte Test-Umgebung: gefälschtes Backend + App-Start.
class TestEnv {
  TestEnv({
    this.pin = '1234',
    this.token = 'tok123',
    this.alarms = const [],
    this.strikeStatus = 200,
    this.rapportStatus = 200,
    this.formStatus = 200,
    this.scharEmail = 'schar@example.ch',
    this.weatherFails = false,
    this.loginRateLimited = false,
    this.latestReleaseTag = 'jubla-reporting-v0.0.1',
    this.lagerFails = false,
    this.einkaufFails = false,
    this.planungFails = false,
    List<Map<String, Object?>>? planungSemester,
    Map<int, List<Map<String, Object?>>>? termine,
    List<Map<String, Object?>>? vorlagen,
    List<Map<String, Object?>>? einkauf,
    this.identityPassword = 'geheim',
    List<Map<String, Object?>>? lager,
  }) : planungSemester =
           planungSemester ??
           [
             {'id': 2, 'name': 'Frühling 2027'},
             {'id': 1, 'name': 'Herbst 2026'},
           ],
       termine =
           termine ??
           {
             2: [
               {
                 'id': 2,
                 'datum': '2026-12-04',
                 'typ': 'hinweis',
                 'titel': 'Ferien',
                 'bemerkung': '',
                 'verlauf': '',
               },
               {
                 'id': 3,
                 'datum': '2026-12-05',
                 'typ': 'gruppenstunde',
                 'haupt': 'Anna',
                 'hilfs': '',
                 'bemerkung': 'Vorbereitung Weihnachtsfeier',
                 'verlauf': '',
               },
               {
                 'id': 4,
                 'datum': '2026-12-12',
                 'typ': 'gruppenstunde',
                 'haupt': 'Ben',
                 'hilfs': 'Cleo',
                 'bemerkung': '',
                 'verlauf': '',
               },
             ],
             1: [
               {
                 'id': 2,
                 'datum': '2026-11-21',
                 'typ': 'gruppenstunde',
                 'haupt': '',
                 'hilfs': '',
                 'bemerkung': 'Biberstunde',
                 'verlauf': '',
               },
             ],
           },
       vorlagen =
           vorlagen ??
           [
             {'id': 7, 'artikel': 'Milch', 'menge': '2 l'},
             {
               'id': 9,
               'artikel': 'Eier',
               'menge': '6 Stück',
               'ohneLogin': true,
               'mengeFrei': true,
             },
             {'id': 8, 'artikel': 'Zucker', 'menge': ''},
           ],
       einkauf =
           einkauf ??
           [
             {'id': 1, 'artikel': 'Milch', 'menge': '2 l', 'erledigt': false},
             {'id': 2, 'artikel': 'Brot', 'menge': '', 'erledigt': true},
           ],
       lager =
           lager ??
           [
             {
               'id': 1,
               'name': 'Sola 26',
               'padletUrl': 'https://padlet.com/embed/sola',
               'aktiv': true,
             },
             {
               'id': 2,
               'name': 'Pfila 26',
               'padletUrl': 'https://padlet.com/embed/pfila',
               'aktiv': false,
             },
           ];

  final String pin;
  final String token;
  List<Map<String, Object?>> alarms;
  int strikeStatus;
  int rapportStatus;
  int formStatus;
  String scharEmail;
  bool weatherFails;
  bool loginRateLimited;

  /// Lager in der gefälschten Datenbank (inkl. nicht aufgeschalteter).
  List<Map<String, Object?>> lager;
  bool lagerFails;

  /// Artikel auf der gefälschten Einkaufsliste.
  List<Map<String, Object?>> einkauf;
  bool einkaufFails;

  /// Semester der gefälschten Leiterplanung (neuste zuerst) und ihre Termine.
  List<Map<String, Object?>> planungSemester;
  Map<int, List<Map<String, Object?>>> termine;
  bool planungFails;

  /// Schubladen-Codes in der gefälschten Datenbank.
  List<Map<String, Object?>> vorlagen;

  /// Passwort des Identity-Nutzers `admin@example.ch`.
  String identityPassword;

  /// Tag des neuesten GitHub-Releases (Standard: älter als die App, kein Update).
  String latestReleaseTag;

  final List<RecordedRequest> requests = [];
  final opener = FakeUrlOpener();
  final photos = FakePhotoPicker();
  final files = FakeFileSaver();
  late SharedPreferences prefs;
  late I18n i18n;
  late AuthService auth;
  late ApiClient api;

  /// Streaming-Mock: Multipart-Bodies (Binärdaten) lassen sich so auslesen.
  MockClient get client => MockClient.streaming((request, bodyStream) async {
    final bytes = await bodyStream.toBytes();
    final body = utf8.decode(bytes, allowMalformed: true);
    final response = await _handle(request, body);
    return http.StreamedResponse(
      Stream.value(utf8.encode(response.body)),
      response.statusCode,
      headers: response.headers,
      request: request,
    );
  });

  List<RecordedRequest> where(String path) =>
      requests.where((r) => r.url.path == path).toList();

  Future<http.Response> _handle(http.BaseRequest request, String body) async {
    requests.add(
      RecordedRequest(request.method, request.url, request.headers, body),
    );
    final json = {'content-type': 'application/json; charset=utf-8'};
    switch (request.url.path) {
      case '/api/login':
        if (loginRateLimited) {
          return http.Response(
            '{"error":"Too many attempts"}',
            429,
            headers: json,
          );
        }
        if (Uri.splitQueryString(body)['pin'] == pin) {
          return http.Response(
            '{"ok":true}',
            200,
            headers: {
              ...json,
              'set-cookie':
                  'auth=$token; Path=/; HttpOnly; SameSite=Lax; Max-Age=2592000',
            },
          );
        }
        return http.Response('{"error":"Invalid PIN"}', 401, headers: json);
      case '/api/logout':
        return http.Response(
          '',
          204,
          headers: {
            'set-cookie': 'auth=; Path=/; HttpOnly; SameSite=Lax; Max-Age=0',
          },
        );
      case '/api/config':
        return http.Response(
          jsonEncode({'SCHAR_EMAIL': scharEmail}),
          200,
          headers: json,
        );
      case '/api/strikes':
        if (strikeStatus != 200) {
          return http.Response(
            '{"ok":false,"error":"Boom"}',
            strikeStatus,
            headers: json,
          );
        }
        return http.Response(
          jsonEncode({'ok': true, 'saved': 1, 'alarms': alarms}),
          200,
          headers: json,
        );
      case '/api/rapport':
        return rapportStatus == 200
            ? http.Response('{"ok":true,"mailSent":true}', 200, headers: json)
            : http.Response(
                '{"ok":false,"error":"save_failed"}',
                rapportStatus,
                headers: json,
              );
      case '/.netlify/identity/token':
        final form = Uri.splitQueryString(body);
        if (form['username'] == 'admin@example.ch' &&
            form['password'] == identityPassword) {
          return http.Response(
            '{"access_token":"jwt-admin","token_type":"bearer"}',
            200,
            headers: json,
          );
        }
        return http.Response('{"error":"invalid_grant"}', 400, headers: json);
      case '/api/lager':
        return _handleLager(request, body, json);
      case '/api/einkauf':
        return _handleEinkauf(request, body, json);
      case '/api/planung':
        return _handlePlanung(request, body, json);
      case '/api/einkauf-vorlage':
        return _handleVorlage(request, body, json);
      case '/api/schublade':
        return _handleSchublade(request, body, json);
      case '/forms.html':
        return http.Response('<html></html>', formStatus);
      case '/v1/forecast':
        if (weatherFails) return http.Response('nope', 500);
        return http.Response(jsonEncode(sampleWeather), 200, headers: json);
      case '/repos/flohulo/jublapp-downloads/releases/latest':
        return http.Response(
          jsonEncode({'tag_name': latestReleaseTag}),
          200,
          headers: json,
        );
    }
    return http.Response('not found', 404);
  }

  http.Response _handleLager(
    http.BaseRequest request,
    String body,
    Map<String, String> json,
  ) {
    if (lagerFails) {
      return http.Response(
        '{"error":"x","code":"TestFehler"}',
        503,
        headers: json,
      );
    }
    final isAdmin = request.headers['Authorization'] == 'Bearer jwt-admin';
    final all = request.url.queryParameters['all'] == '1';
    final id = int.tryParse(request.url.queryParameters['id'] ?? '');
    if (request.method == 'GET' && !all) {
      return http.Response(
        jsonEncode({
          'ok': true,
          'lager': [
            for (final l in lager)
              if (l['aktiv'] == true) l,
          ],
        }),
        200,
        headers: json,
      );
    }
    if (!isAdmin) return http.Response('{"error":"x"}', 401, headers: json);
    final data = body.isEmpty ? <String, dynamic>{} : jsonDecode(body);
    switch (request.method) {
      case 'GET':
        return http.Response(
          jsonEncode({'ok': true, 'lager': lager}),
          200,
          headers: json,
        );
      case 'POST':
        if (!(data['padletUrl'] as String).startsWith('https://padlet.com/')) {
          return http.Response('{"error":"invalid_url"}', 400, headers: json);
        }
        lager.add({'id': lager.length + 10, ...data});
      case 'PUT':
        final row = lager.firstWhere((l) => l['id'] == id);
        row.addAll(Map<String, Object?>.from(data));
      case 'DELETE':
        lager.removeWhere((l) => l['id'] == id);
    }
    return http.Response('{"ok":true}', 200, headers: json);
  }

  /// Wie backend/functions/lib/schublade-handler.js.
  http.Response _handleSchublade(
    http.BaseRequest request,
    String body,
    Map<String, String> json,
  ) {
    final id = int.tryParse(request.url.queryParameters['id'] ?? '');
    final match = vorlagen.where((v) => v['id'] == id).toList();
    if (match.isEmpty) {
      return http.Response(
        '{"ok":false,"error":"not_found"}',
        404,
        headers: json,
      );
    }
    final v = match.single;
    final loggedIn = (request.headers['Cookie'] ?? '').contains('auth=');
    if (v['ohneLogin'] != true && !loggedIn) {
      return http.Response(
        '{"ok":false,"error":"login_required"}',
        401,
        headers: json,
      );
    }
    if (request.method == 'GET') {
      return http.Response(
        jsonEncode({
          'ok': true,
          'vorlage': {
            'id': v['id'],
            'artikel': v['artikel'],
            'menge': v['menge'],
            'mengeFrei': v['mengeFrei'] == true,
          },
        }),
        200,
        headers: json,
      );
    }
    final data = body.isEmpty ? <String, dynamic>{} : jsonDecode(body);
    final eingabe = (data['menge'] as String?)?.trim() ?? '';
    final menge = v['mengeFrei'] == true && eingabe.isNotEmpty
        ? eingabe
        : v['menge'];
    einkauf.add({
      'id': einkauf.length + 50,
      'artikel': v['artikel'],
      'menge': menge,
      'erledigt': false,
    });
    return http.Response('{"ok":true}', 200, headers: json);
  }

  http.Response _handleVorlage(
    http.BaseRequest request,
    String body,
    Map<String, String> json,
  ) {
    final q = request.url.queryParameters;
    final id = int.tryParse(q['id'] ?? '');
    if (request.method == 'GET' && q['all'] != '1') {
      final match = vorlagen.where((v) => v['id'] == id);
      return match.isEmpty
          ? http.Response(
              '{"ok":false,"error":"not_found"}',
              404,
              headers: json,
            )
          : http.Response(
              jsonEncode({'ok': true, 'vorlage': match.single}),
              200,
              headers: json,
            );
    }
    if (request.headers['Authorization'] != 'Bearer jwt-admin') {
      return http.Response('{"error":"admin_required"}', 403, headers: json);
    }
    final data = body.isEmpty ? <String, dynamic>{} : jsonDecode(body);
    switch (request.method) {
      case 'GET':
        return http.Response(
          jsonEncode({'ok': true, 'vorlagen': vorlagen}),
          200,
          headers: json,
        );
      case 'POST':
        vorlagen.add({'id': vorlagen.length + 20, ...data});
      case 'PUT':
        vorlagen
            .firstWhere((v) => v['id'] == id)
            .addAll(Map<String, Object?>.from(data));
      case 'DELETE':
        vorlagen.removeWhere((v) => v['id'] == id);
    }
    return http.Response('{"ok":true}', 200, headers: json);
  }

  http.Response _handleEinkauf(
    http.BaseRequest request,
    String body,
    Map<String, String> json,
  ) {
    if (einkaufFails) {
      return http.Response(
        '{"ok":false,"error":"unavailable","code":"TestFehler"}',
        503,
        headers: json,
      );
    }
    final id = int.tryParse(request.url.queryParameters['id'] ?? '');
    final data = body.isEmpty ? <String, dynamic>{} : jsonDecode(body);
    switch (request.method) {
      case 'GET':
        final sorted = [
          ...einkauf.where((a) => a['erledigt'] != true),
          ...einkauf.where((a) => a['erledigt'] == true),
        ];
        return http.Response(
          jsonEncode({'ok': true, 'artikel': sorted}),
          200,
          headers: json,
        );
      case 'POST':
        final nextId =
            einkauf.fold<int>(
              0,
              (m, a) => (a['id'] as int) > m ? a['id'] as int : m,
            ) +
            1;
        einkauf.add({'id': nextId, 'erledigt': false, ...data});
      case 'PUT':
        einkauf
            .firstWhere((a) => a['id'] == id)
            .addAll(Map<String, Object?>.from(data));
      case 'DELETE':
        einkauf.removeWhere((a) => a['id'] == id);
    }
    return http.Response('{"ok":true}', 200, headers: json);
  }

  http.Response _handlePlanung(
    http.BaseRequest request,
    String body,
    Map<String, String> json,
  ) {
    if (planungFails) {
      return http.Response(
        '{"ok":false,"error":"unavailable","code":"TestFehler"}',
        503,
        headers: json,
      );
    }
    final q = request.url.queryParameters;
    final data = body.isEmpty ? <String, dynamic>{} : jsonDecode(body);
    final isAdmin = request.headers['Authorization'] == 'Bearer jwt-admin';
    http.Response error(int status, String code) =>
        http.Response('{"ok":false,"error":"$code"}', status, headers: json);
    Map<String, Object?> termin(int semester, int zeile) =>
        termine[semester]!.firstWhere((t) => t['id'] == zeile);
    switch (request.method) {
      case 'GET' when q.containsKey('nur_semester'):
        return http.Response(
          jsonEncode({
            'ok': true,
            'semester': planungSemester,
            'konto': 'bot@example.iam',
          }),
          200,
          headers: json,
        );
      case 'GET':
        final aktiv = q.containsKey('semester')
            ? int.parse(q['semester']!)
            : (planungSemester.isEmpty
                  ? null
                  : planungSemester.first['id'] as int);
        return http.Response(
          jsonEncode({
            'ok': true,
            'semester': planungSemester,
            'aktiv': aktiv,
            'termine': aktiv == null ? [] : termine[aktiv] ?? [],
          }),
          200,
          headers: json,
        );
      case 'POST' when q.containsKey('semester'):
        final sem = int.parse(q['semester']!);
        final aktion = data['aktion'];
        if (aktion == 'termin') {
          final d = (data['datum'] as String).split('.');
          termine[sem]!.add({
            'id': termine[sem]!.length + 10,
            'datum': '${d[2]}-${d[1]}-${d[0]}',
            'typ': data['typ'],
            if (data['typ'] == 'hinweis') 'titel': data['titel'],
            if (data['typ'] != 'hinweis') 'haupt': '',
            if (data['typ'] != 'hinweis') 'hilfs': '',
            'bemerkung': data['bemerkung'],
            'verlauf': 'Termin angelegt von ${data['von']}',
          });
          break;
        }
        final t = termin(sem, data['zeile'] as int);
        final rolle = data['rolle'] as String?;
        switch (aktion) {
          case 'eintragen':
            final name = data['name'] as String;
            if (t['haupt'] == name || t['hilfs'] == name) {
              return error(409, 'duplicate');
            }
            if ((t[rolle!] as String).isNotEmpty) return error(409, 'taken');
            if ((t['ausfall'] as String?)?.isNotEmpty ?? false) {
              return error(409, 'cancelled');
            }
            t[rolle] = name;
          case 'austragen':
            if (t[rolle!] == data['name']) {
              t[rolle] = '';
              t['verlauf'] =
                  '${t['verlauf']}Ausgetragen von ${data['von']}: ${data['grund']}';
            }
          case 'wechseln':
            if (t[rolle!] != data['alt']) return error(409, 'changed');
            t[rolle] = data['neu'];
            t['verlauf'] =
                '${t['verlauf']}Gewechselt von ${data['von']}: ${data['grund']}';
          case 'ausfall':
            t['ausfall'] = data['ausfall'] == true ? data['grund'] : '';
            t['verlauf'] =
                '${t['verlauf']}Ausfall von ${data['von']}: ${data['grund']}';
          case 'bemerkung':
            t['bemerkung'] = data['bemerkung'];
            if (data.containsKey('titel')) t['titel'] = data['titel'];
            t['verlauf'] =
                '${t['verlauf']}Bemerkung von ${data['von']}: ${data['grund']}';
        }
      case 'POST' when !isAdmin:
      case 'DELETE' when !isAdmin:
        return error(403, 'admin_required');
      case 'POST':
        if (!(data['link'] as String).contains('/spreadsheets/d/')) {
          return error(400, 'invalid_link');
        }
        if ((data['link'] as String).contains('gesperrt')) {
          return http.Response(
            '{"ok":false,"error":"sheet_unreachable","code":"sheets_403"}',
            400,
            headers: json,
          );
        }
        final id = planungSemester.length + 10;
        planungSemester.insert(0, {'id': id, 'name': data['name']});
        termine[id] = [];
      case 'DELETE':
        final id = int.parse(q['semester']!);
        planungSemester.removeWhere((s) => s['id'] == id);
        termine.remove(id);
    }
    return http.Response('{"ok":true}', 200, headers: json);
  }

  Future<void> pumpApp(
    WidgetTester tester, {
    String lang = 'de',
    bool loggedIn = true,
    String initialLocation = '/',
    Size size = const Size(700, 1500),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({
      'lang': lang,
      if (loggedIn) 'auth_token': token,
    });
    prefs = await SharedPreferences.getInstance();
    // Direkt aus den Dateien (rootBundle-Laden ist in FakeAsync-Tests unzuverlässig).
    i18n = I18n.fromMaps(
      {
        for (final l in I18n.supported)
          l: (jsonDecode(
            File('assets/locales/$l.json').readAsStringSync(),
          ) as Map<String, dynamic>).map((k, v) => MapEntry(k, v as String)),
      },
      lang: I18n.detectLanguage(stored: prefs.getString('lang')),
      prefs: prefs,
    );

    final client = this.client;
    api = ApiClient(
      client: client,
      baseUrl: 'https://test.local',
      manageCookie: true,
    );
    final reporter = ErrorReporter(client: client, enabled: false);
    auth = AuthService(api, prefs, reporter);
    final lager = LagerService(api);

    // Frischer Baum pro Aufruf (sonst bleibt der State/Router des vorigen erhalten).
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MultiProvider(
        key: UniqueKey(),
        providers: appProviders(
          i18n: i18n,
          api: api,
          auth: auth,
          reporter: reporter,
          forms: FormsService(api),
          config: ConfigService(api),
          lager: lager,
          einkauf: EinkaufService(api),
          planung: PlanungService(api, lager),
          weather: WeatherService(client: client),
          update: UpdateService(client: client, prefs: prefs),
          opener: opener,
          photos: photos,
          fileSaver: files,
        ),
        child: JublaApp(initialLocation: initialLocation),
      ),
    );
    await tester.pumpAndSettle();
  }
}

/// Alle sichtbaren Texte der aktuellen Ansicht.
List<String> visibleTexts(WidgetTester tester) => [
  for (final w in tester.widgetList<Text>(find.byType(Text)))
    if (w.data != null) w.data! else w.textSpan?.toPlainText() ?? '',
];

/// Rohe Übersetzungsschlüssel (`foo.bar_baz`) wären ein Übersetzungsfehler.
/// (Domainnamen wie `jubla.ch` sind erlaubt.)
final RegExp rawKeyPattern = RegExp(r'^(?![a-z0-9-]+\.ch$)[a-z]+\.[a-z0-9_]+$');
