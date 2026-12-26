import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jublapp/config.dart';
import 'package:jublapp/i18n/i18n.dart';
import 'package:jublapp/router.dart';
import 'package:jublapp/screens/strike_screen.dart';
import 'package:jublapp/widgets/desktop_sidebar.dart';
import 'package:jublapp/widgets/lang_switcher.dart';
import 'package:jublapp/services/api_client.dart';
import 'package:jublapp/services/platform_services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import 'helpers.dart';

Future<void> settle(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 1400));
  await tester.pumpAndSettle();
}

Future<void> tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> enter(WidgetTester tester, String key, String text) async {
  final finder = find.byKey(Key(key));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.enterText(finder, text);
  await tester.pump();
}

Future<void> chooseDropdown(
  WidgetTester tester,
  String key,
  String label,
) async {
  final finder = find.byKey(Key(key));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

Future<void> tapSave(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Speichern'));
  await tester.pump();
}

void main() {
  // Die Funktionen im Test sind hier sichtbar, damit sie geprüft bleiben.
  setUp(() => AppConfig.testFunctions = true);
  tearDown(() => AppConfig.testFunctions = false);

  group('Routing', () {
    test('alte PWA-Adressen werden auf Routen abgebildet', () {
      expect(Routes.normalize('/pages/ereignis'), Routes.ereignis);
      expect(Routes.normalize('/pages/links.html'), Routes.links);
      expect(Routes.normalize('/pages/uebersicht.html'), Routes.overview);
      expect(Routes.normalize('/erfolg.html'), Routes.success);
      expect(Routes.normalize('/index.html'), Routes.login);
      expect(Routes.normalize('/links/'), Routes.links);
      expect(Routes.normalize('/pages/lager.html'), Routes.lager);
      expect(Routes.normalize('/gibt-es-nicht'), Routes.login);
    });

    testWidgets('ohne Login landet jede Seite beim Login', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester, loggedIn: false, initialLocation: '/strike');
      expect(find.byKey(const Key('pin-field')), findsOneWidget);
    });

    testWidgets('nach dem Login geht es zur ursprünglich gewünschten Seite', (
      tester,
    ) async {
      final env = TestEnv();
      await env.pumpApp(tester, loggedIn: false, initialLocation: '/strike');
      expect(find.byKey(const Key('pin-field')), findsOneWidget);
      await enter(tester, 'pin-field', '1234');
      await tapKey(tester, 'login-button');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('pin-field')), findsNothing);
      expect(find.byType(StrikeScreen), findsOneWidget);
    });

    test('returnTarget lässt nur bekannte Seiten zu', () {
      expect(Routes.returnTarget('/strike'), Routes.strike);
      expect(Routes.returnTarget(null), Routes.overview);
      expect(Routes.returnTarget('/'), Routes.overview);
      expect(Routes.returnTarget('https://evil.example'), Routes.overview);
      expect(
        Routes.returnTarget('/einkauf?vorlage=7'),
        '/einkauf?vorlage=7',
      );
      expect(Routes.returnTarget('//evil.example/einkauf'), Routes.overview);
      expect(Routes.returnTarget('/gibt-es-nicht?x=1'), Routes.overview);
    });

    testWidgets(
      'mit Login führt der Login-Link zur Übersicht, alte Adresse funktioniert',
      (tester) async {
        final env = TestEnv();
        await env.pumpApp(tester, initialLocation: '/pages/links.html');
        expect(find.text('Notfall & Krise'), findsOneWidget);
      },
    );
  });

  group('Login', () {
    testWidgets('zu viele Fehlversuche (429) zeigen eine eigene Meldung', (
      tester,
    ) async {
      final env = TestEnv(loginRateLimited: true);
      await env.pumpApp(tester, loggedIn: false);
      await enter(tester, 'pin-field', '9999');
      await tapKey(tester, 'login-button');
      await tester.pumpAndSettle();
      expect(
        find.text('Zu viele Fehlversuche. Bitte in 15 Minuten erneut versuchen.'),
        findsOneWidget,
      );
      expect(env.auth.loggedIn, isFalse);
    });

    testWidgets('falscher PIN zeigt Fehler und bleibt auf Login', (
      tester,
    ) async {
      final env = TestEnv();
      await env.pumpApp(tester, loggedIn: false);
      await enter(tester, 'pin-field', '9999');
      await tapKey(tester, 'login-button');
      await tester.pumpAndSettle();
      expect(find.text('Falscher PIN.'), findsOneWidget);
      expect(find.byKey(const Key('pin-field')), findsOneWidget);
      expect(env.auth.loggedIn, isFalse);
    });

    testWidgets('Handbuch-Link: nach dem Login wird das Handbuch geöffnet', (
      tester,
    ) async {
      final env = TestEnv();
      await env.pumpApp(tester, loggedIn: false);
      await tester.ensureVisible(find.byKey(const Key('login-link-handbook')));
      await tester.tap(find.byKey(const Key('login-link-handbook')));
      await tester.pump();
      // Vor der Anmeldung wird noch nichts geöffnet, nur ein Hinweis gezeigt.
      expect(env.opener.opened, isEmpty);
      expect(find.byKey(const Key('login-pending-hint')), findsOneWidget);

      await enter(tester, 'pin-field', '1234');
      await tapKey(tester, 'login-button');
      await tester.pumpAndSettle();
      expect(env.opener.opened.single.path, '/handbuch/');
    });

    testWidgets('Datenschutz-Link: Auswahl lässt sich zurücknehmen', (
      tester,
    ) async {
      final env = TestEnv();
      await env.pumpApp(tester, loggedIn: false);
      await tester.ensureVisible(find.byKey(const Key('login-link-privacy')));
      await tester.tap(find.byKey(const Key('login-link-privacy')));
      await tester.pump();
      expect(find.byKey(const Key('login-pending-hint')), findsOneWidget);
      await tester.tap(find.byKey(const Key('login-pending-clear')));
      await tester.pump();
      expect(find.byKey(const Key('login-pending-hint')), findsNothing);

      await tester.tap(find.byKey(const Key('login-link-privacy')));
      await tester.pump();
      await enter(tester, 'pin-field', '1234');
      await tapKey(tester, 'login-button');
      await tester.pumpAndSettle();
      expect(env.opener.opened.single.path, '/handbuch/datenschutz/');
    });

    testWidgets('richtiger PIN: Cookie wird gespeichert und mitgesendet', (
      tester,
    ) async {
      final env = TestEnv();
      await env.pumpApp(tester, loggedIn: false);
      await enter(tester, 'pin-field', '1234');
      await tapKey(tester, 'login-button');
      await tester.pumpAndSettle();

      expect(find.textContaining('Übersicht'), findsOneWidget);
      expect(env.auth.loggedIn, isTrue);
      expect(env.prefs.getString('auth_token'), env.token);
      expect(env.where('/api/login').single.form['pin'], '1234');

      // Folgeanfrage trägt das Cookie.
      await tester.tap(find.text('Links'));
      await tester.pumpAndSettle();
      expect(
        env.where('/api/config').single.headers['Cookie'],
        'auth=${env.token}',
      );
    });

    testWidgets('Logout ruft /api/logout auf und löscht die Sitzung', (
      tester,
    ) async {
      final env = TestEnv();
      await env.pumpApp(tester);
      await tester.tap(find.byTooltip('Abmelden'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('logout-dialog')), findsOneWidget);
      await tester.tap(find.byKey(const Key('logout-confirm')));
      await tester.pumpAndSettle();
      expect(env.where('/api/logout'), hasLength(1));
      expect(env.prefs.getString('auth_token'), isNull);
      expect(find.byKey(const Key('pin-field')), findsOneWidget);
    });

    testWidgets('Abbrechen im Logout-Dialog behält die Sitzung', (
      tester,
    ) async {
      final env = TestEnv();
      await env.pumpApp(tester);
      await tester.tap(find.byTooltip('Abmelden'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('logout-cancel')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('logout-dialog')), findsNothing);
      expect(env.where('/api/logout'), isEmpty);
      expect(env.prefs.getString('auth_token'), isNotNull);
      expect(find.byKey(const Key('pin-field')), findsNothing);
    });

    testWidgets('abgelaufene Sitzung (401) führt zurück zum Login', (
      tester,
    ) async {
      final env = TestEnv(strikeStatus: 401);
      await env.pumpApp(tester, initialLocation: '/strike');
      await enter(tester, 'strike-leader', 'Flo');
      await enter(tester, 'strike-name-1', 'Max');
      await enter(tester, 'strike-count-1', '1');
      await tapSave(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('pin-field')), findsOneWidget);
      expect(env.auth.loggedIn, isFalse);
    });
  });

  group('Navigation', () {
    testWidgets(
      'Übersicht → Gruppenstunde → Strike/Ereignis/Wetter und zurück',
      (tester) async {
        final env = TestEnv();
        await env.pumpApp(tester);
        await tester.tap(find.text('Gruppenstunde'));
        await tester.pumpAndSettle();
        for (final entry in {
          'Strike': 'Strike-Verwaltung',
          'Ereignis melden': 'Ereignis melden',
          'Meldung': 'Meldung',
          'Wetter (Beta)': 'Wetter (Beta)',
        }.entries) {
          await tester.tap(find.text(entry.key));
          await tester.pumpAndSettle();
          expect(find.textContaining(entry.value), findsWidgets);
          await tester.tap(find.byTooltip('Schliessen'));
          await tester.pumpAndSettle();
          expect(find.textContaining('Gruppenstunde'), findsWidgets);
        }
      },
    );
  });

  group('Strike', () {
    testWidgets(
      'ohne Leiter:in erscheint die Fehlermeldung, nichts wird gesendet',
      (tester) async {
        final env = TestEnv();
        await env.pumpApp(tester, initialLocation: '/strike');
        await tapSave(tester);
        expect(find.text('Bitte Leiter:in angeben.'), findsOneWidget);
        expect(env.where('/api/strikes'), isEmpty);
      },
    );

    testWidgets('mit + lassen sich weitere Kinder hinzufügen', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/strike');
      expect(find.byKey(const Key('strike-name-5')), findsNothing);
      await tester.ensureVisible(find.byKey(const Key('strike-add-child')));
      await tester.tap(find.byKey(const Key('strike-add-child')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('strike-name-5')), findsOneWidget);

      await enter(tester, 'strike-leader', 'Flo');
      await enter(tester, 'strike-name-5', 'Lea');
      await enter(tester, 'strike-count-5', '2');
      await enter(tester, 'strike-reason-5', ' hat gestört ');
      await tapSave(tester);
      await tester.pump();
      final body = env.where('/api/strikes').single.json;
      expect(body['child_name_5'], 'Lea');
      expect(body['child_strikes_5'], '2');
      // Begründung ist optional und wird getrimmt mitgeschickt.
      expect(body['child_reason_5'], 'hat gestört');
      expect(body['child_reason_1'], '');
    });

    testWidgets('ohne Kind erscheint eine Meldung, nichts wird gesendet', (
      tester,
    ) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/strike');
      await enter(tester, 'strike-leader', 'Flo');
      await tapSave(tester);
      expect(find.text('Bitte mindestens ein Kind erfassen.'), findsOneWidget);
      expect(env.where('/api/strikes'), isEmpty);
    });

    testWidgets('unvollständige Kinderzeilen werden am Feld markiert', (
      tester,
    ) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/strike');
      await enter(tester, 'strike-leader', 'Flo');
      await enter(tester, 'strike-name-1', 'Max'); // Anzahl fehlt
      await enter(tester, 'strike-count-2', '2'); // Name fehlt
      await tapSave(tester);
      expect(find.text('Bitte Anzahl (0–3) angeben.'), findsOneWidget);
      expect(find.text('Bitte Namen angeben.'), findsOneWidget);
      expect(find.text('Bitte prüfe die markierten Felder.'), findsOneWidget);
      expect(env.where('/api/strikes'), isEmpty);
    });

    testWidgets(
      'speichert Strikes, zeigt Alarm und wechselt zur Erfolgsseite',
      (tester) async {
        final env = TestEnv(
          alarms: [
            {
              'name': 'Max',
              'strikes': 3,
              'reasons': ['x'],
            },
          ],
        );
        await env.pumpApp(tester, initialLocation: '/strike');
        await enter(tester, 'strike-leader', 'Flo');
        await enter(tester, 'strike-name-1', 'Max');
        await enter(tester, 'strike-count-1', '3');
        await enter(tester, 'strike-count-2', '9'); // nur 0–3 zulässig
        await tapSave(tester);
        await tester.pump();
        expect(
          find.text('Gespeichert. Alarm ausgelöst für: Max'),
          findsOneWidget,
        );
        await settle(tester);

        final body = env.where('/api/strikes').single.json;
        expect(body['leiterName'], 'Flo');
        expect(body['child_name_1'], 'Max');
        expect(body['child_strikes_1'], '3');
        expect(body['child_strikes_2'], '');
        expect(body['datetime'], matches(r'^\d{2}\.\d{2}\.\d{4}$'));
        expect(find.text('Erfolgreich übermittelt'), findsOneWidget);

        await tester.tap(find.byKey(const Key('back-to-overview')));
        await tester.pumpAndSettle();
        expect(find.text('Gruppenstunde'), findsOneWidget);
      },
    );

    testWidgets('Serverfehler wird angezeigt', (tester) async {
      final env = TestEnv(strikeStatus: 500);
      await env.pumpApp(tester, initialLocation: '/strike');
      await enter(tester, 'strike-leader', 'Flo');
      await enter(tester, 'strike-name-1', 'Max');
      await enter(tester, 'strike-count-1', '1');
      await tapSave(tester);
      await tester.pumpAndSettle();
      expect(find.text('Fehler beim Speichern: Boom'), findsOneWidget);
    });
  });

  group('Meldung im Test', () {
    testWidgets('ist ohne Testschalter ausgeblendet', (tester) async {
      AppConfig.testFunctions = false;
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/praesident');
      expect(find.byKey(const Key('praesident-subject')), findsNothing);
      expect(find.text('Rapport'), findsOneWidget);
      expect(find.text('Meldung'), findsNothing);

      await env.pumpApp(tester, initialLocation: '/ereignis');
      expect(find.textContaining('als Meldung'), findsNothing);
    });
  });

  group('Leiterplanung im Test', () {
    testWidgets('ist ohne Testschalter ausgeblendet', (tester) async {
      AppConfig.testFunctions = false;
      final env = TestEnv();
      for (final route in ['/leiterplanung', '/leiterplanung/verwalten']) {
        await env.pumpApp(tester, initialLocation: route);
        expect(find.text('Rapport'), findsOneWidget, reason: route);
        expect(find.text('Leiterplanung'), findsNothing, reason: route);
      }
      expect(env.where('/api/planung'), isEmpty);
    });
  });

  group('Hinweise in den Formularen', () {
    testWidgets('Ereignis, Rapport und Meldung zeigen zuoberst, wofür sie sind', (
      tester,
    ) async {
      final env = TestEnv();
      for (final (route, key, text) in [
        ('/ereignis', 'ereignis-hint', 'Für Unfälle, Verletzungen'),
        ('/rapport', 'rapport-hint', 'Nach jeder Gruppenstunde'),
        ('/praesident', 'praesident-hint', 'kein Ereignis und kein Rapport'),
      ]) {
        await env.pumpApp(tester, initialLocation: route);
        final hint = find.byKey(Key(key));
        expect(hint, findsOneWidget, reason: route);
        expect(
          find.descendant(of: hint, matching: find.textContaining(text)),
          findsOneWidget,
          reason: route,
        );
        // Der Hinweis steht über dem ersten Eingabefeld.
        expect(
          tester.getTopLeft(hint).dy,
          lessThan(tester.getTopLeft(find.byType(TextField).first).dy),
          reason: route,
        );
      }
    });
  });

  group('Rapport', () {
    testWidgets('ist über die Gruppenstunde erreichbar', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/gruppenstunde');
      await tester.tap(find.text('Rapport'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('rapport-program')), findsOneWidget);
    });

    testWidgets('fehlende Angaben werden markiert, nichts wird gesendet', (
      tester,
    ) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/rapport');
      await tapSave(tester);
      expect(find.text('Bitte Gruppe angeben.'), findsOneWidget);
      expect(find.text('Bitte Hauptleitung angeben.'), findsOneWidget);
      expect(find.text('Bitte Gruppendynamik wählen.'), findsOneWidget);
      expect(find.text('Bitte Anzahl Kinder angeben.'), findsOneWidget);
      expect(find.text('Bitte Programm beschreiben.'), findsOneWidget);
      expect(env.where('/api/rapport'), isEmpty);
    });

    testWidgets('sendet den Rapport und wechselt zur Erfolgsseite', (
      tester,
    ) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/rapport');
      await enter(tester, 'rapport-group', 'Wölfe');
      await enter(tester, 'rapport-main-leader', 'Anna');
      await enter(tester, 'rapport-leaders', 'Ben, Chiara');
      await enter(tester, 'rapport-kids', '12');
      await chooseDropdown(tester, 'rapport-dynamics', '2 – gut');
      await enter(tester, 'rapport-program', 'Geländespiel');
      await enter(tester, 'rapport-notes', 'Regen');
      await tapSave(tester);
      await tester.pump();
      final body = env.where('/api/rapport').single.json;
      expect(body['gruppe'], 'Wölfe');
      expect(body['hauptleitung'], 'Anna');
      expect(body['leitende'], 'Ben, Chiara');
      expect(body['anzahlKinder'], 12);
      expect(body['dynamik'], 2);
      expect(body['programm'], 'Geländespiel');
      expect(body['bemerkungen'], 'Regen');
      expect(body['datum'], matches(RegExp(r'^\d{2}\.\d{2}\.\d{4}$')));
      expect(find.text('Rapport gespeichert.'), findsOneWidget);
      await settle(tester);
      expect(find.byKey(const Key('back-to-overview')), findsOneWidget);
    });

    testWidgets('Serverfehler wird angezeigt, Formular bleibt', (tester) async {
      final env = TestEnv(rapportStatus: 500);
      await env.pumpApp(tester, initialLocation: '/rapport');
      await enter(tester, 'rapport-group', 'Wölfe');
      await enter(tester, 'rapport-main-leader', 'Anna');
      await enter(tester, 'rapport-kids', '3');
      await chooseDropdown(tester, 'rapport-dynamics', '1 – sehr gut');
      await enter(tester, 'rapport-program', 'Spiele');
      await tapSave(tester);
      await tester.pumpAndSettle();
      expect(find.text('Fehler beim Speichern: save_failed'), findsOneWidget);
      expect(find.byKey(const Key('rapport-program')), findsOneWidget);
    });
  });

  group('Ereignis', () {
    testWidgets('Pflichtfelder werden der Reihe nach geprüft', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/ereignis');
      await tapSave(tester);
      expect(
        find.text('Bitte Name der meldenden Person eintragen.'),
        findsOneWidget,
      );

      await enter(tester, 'ereignis-melder', 'Anna Muster');
      await tapSave(tester);
      expect(
        find.text('Bitte Funktion der meldenden Person angeben.'),
        findsOneWidget,
      );

      await chooseDropdown(tester, 'ereignis-funktion', 'Hauptleitung');
      await tapSave(tester);
      expect(
        find.text('Bitte Art des Ereignisses als Stichwort eintragen.'),
        findsOneWidget,
      );
      expect(env.where('/forms.html'), isEmpty);
    });

    testWidgets('sendet vollständiges Formular samt Fotos als Netlify-Form', (
      tester,
    ) async {
      final env = TestEnv();
      await env.pumpApp(tester, lang: 'en', initialLocation: '/ereignis');
      await enter(tester, 'ereignis-melder', 'Anna Muster');
      await chooseDropdown(tester, 'ereignis-funktion', 'Main Leader');
      await chooseDropdown(tester, 'ereignis-kategorie', 'Property damage');
      await enter(tester, 'ereignis-art', 'Sturz');
      await chooseDropdown(tester, 'ereignis-schweregrad', 'Medium');
      await enter(tester, 'ereignis-ort', 'Wald');
      await enter(tester, 'ereignis-beschreibung', 'Ausgerutscht');
      await tapKey(tester, 'photo-gallery');
      await tapKey(tester, 'photo-camera');
      expect(find.byType(Image), findsNWidgets(2));

      await tester.tap(find.byTooltip('Save'));
      await tester.pump();
      await settle(tester);

      final request = env.where('/forms.html').single;
      expect(request.headers['Cookie'], 'auth=${env.token}');
      expect(
        request.headers['content-type'],
        startsWith('multipart/form-data'),
      );
      final body = request.body;
      // Werte werden unabhängig von der UI-Sprache auf Deutsch gespeichert.
      for (final expected in [
        'name="form-name"',
        'ereignis',
        'name="melder_funktion"',
        'Hauptleitung',
        'name="kategorie"',
        'Sachschaden',
        'name="schweregrad"',
        'Mittel',
        'name="art"',
        'Sturz',
        'name="ort"',
        'name="beschreibung"',
        'name="foto_1"; filename="ereignis_1.png"',
        'name="foto_2"; filename="ereignis_2.jpg"',
        'name="bot-field"',
        'name="weiteres_vorgehen"',
      ]) {
        expect(body, contains(expected));
      }
      expect(
        body,
        matches(RegExp(r'name="datum"\r?\n\r?\n\d{4}-\d{2}-\d{2}T\d{2}:\d{2}')),
      );
      expect(find.text('Successfully submitted'), findsOneWidget);
    });

    testWidgets('mehr als 10 Fotos werden abgewiesen', (tester) async {
      final env = TestEnv();
      env.photos.gallery = List.generate(
        12,
        (i) =>
            PickedPhoto(name: 'p$i.png', bytes: tinyPng, mimeType: 'image/png'),
      );
      await env.pumpApp(tester, initialLocation: '/ereignis');
      await tapKey(tester, 'photo-gallery');
      expect(find.text('Maximal 10 Fotos möglich.'), findsOneWidget);
      expect(find.byType(Image), findsNWidgets(10));
    });
  });

  group('Präsident-Meldung', () {
    testWidgets('Pflichtfelder werden der Reihe nach geprüft', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/praesident');
      await tapSave(tester);
      expect(find.text('Bitte deinen Namen eintragen.'), findsOneWidget);

      await enter(tester, 'praesident-name', 'Anna Muster');
      await tapSave(tester);
      expect(find.text('Bitte einen Betreff eintragen.'), findsOneWidget);

      await enter(tester, 'praesident-subject', 'Elternbrief');
      await tapSave(tester);
      expect(find.text('Bitte eine Nachricht eintragen.'), findsOneWidget);
      expect(env.where('/forms.html'), isEmpty);
    });

    testWidgets('sendet die Meldung als Netlify-Form praesident', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/praesident');
      await enter(tester, 'praesident-name', 'Anna Muster');
      await enter(tester, 'praesident-subject', 'Elternbrief');
      await enter(tester, 'praesident-message', 'Bitte kurz melden.');
      await tapSave(tester);
      await settle(tester);

      final request = env.where('/forms.html').single;
      expect(request.headers['Cookie'], 'auth=${env.token}');
      final form = request.form;
      expect(form['form-name'], 'praesident');
      expect(form['bot-field'], '');
      expect(form['anonym'], 'nein');
      expect(form['melder_name'], 'Anna Muster');
      expect(form['betreff'], 'Elternbrief');
      expect(form['nachricht'], 'Bitte kurz melden.');
      expect(form['timestamp'], isNotEmpty);
      expect(find.text('Erfolgreich übermittelt'), findsOneWidget);
    });

    testWidgets('anonym: ohne Name sendbar, Name wird nicht mitgesendet', (
      tester,
    ) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/praesident');
      await tester.tap(find.byKey(const Key('praesident-anonymous')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('praesident-name')), findsNothing);
      await enter(tester, 'praesident-subject', 'Idee');
      await enter(tester, 'praesident-message', 'Hallo');
      await tapSave(tester);
      await settle(tester);

      final form = env.where('/forms.html').single.form;
      expect(form['form-name'], 'praesident');
      expect(form['anonym'], 'ja');
      expect(form['melder_name'], '');
      expect(form['timestamp'], isNotEmpty);
    });

    testWidgets('Fehler beim Senden lässt erneutes Senden zu', (tester) async {
      final env = TestEnv(formStatus: 500);
      await env.pumpApp(tester, initialLocation: '/praesident');
      await enter(tester, 'praesident-name', 'Anna');
      await enter(tester, 'praesident-subject', 'Test');
      await enter(tester, 'praesident-message', 'Hallo');
      await tapSave(tester);
      await tester.pumpAndSettle();
      expect(
        find.text('Fehler beim Senden. Bitte versuche es nochmals.'),
        findsOneWidget,
      );
      env.formStatus = 200;
      await tapSave(tester);
      await settle(tester);
      expect(find.text('Erfolgreich übermittelt'), findsOneWidget);
    });
  });

  group('Feedback', () {
    testWidgets(
      'leere Beschreibung wird abgelehnt, sonst url-encoded gesendet',
      (tester) async {
        final env = TestEnv();
        await env.pumpApp(tester, initialLocation: '/feedback');
        await tapSave(tester);
        expect(find.text('Bitte Beschreibung eingeben.'), findsOneWidget);

        await enter(tester, 'feedback-email', 'a@b.ch');
        await enter(tester, 'feedback-message', 'Super App');
        await tapSave(tester);
        await settle(tester);

        final form = env.where('/forms.html').single.form;
        expect(form['form-name'], 'feedback-form');
        expect(form['type'], 'Bug Report');
        expect(form['email'], 'a@b.ch');
        expect(form['message'], 'Super App');
        expect(
          form['timestamp'],
          matches(r'^\d{2}\.\d{2}\.\d{4} \d{2}:\d{2}$'),
        );
        expect(find.text('Erfolgreich übermittelt'), findsOneWidget);
      },
    );

    testWidgets('Fehler beim Senden lässt erneutes Senden zu', (tester) async {
      final env = TestEnv(formStatus: 500);
      await env.pumpApp(tester, initialLocation: '/feedback');
      await enter(tester, 'feedback-message', 'Hallo');
      await tapSave(tester);
      await tester.pumpAndSettle();
      expect(
        find.text('Fehler beim Senden. Bitte versuche es nochmals.'),
        findsOneWidget,
      );
      env.formStatus = 200;
      await tapSave(tester);
      await settle(tester);
      expect(find.text('Erfolgreich übermittelt'), findsOneWidget);
    });
  });

  group('Wetter', () {
    testWidgets('lädt und zeigt aktuelle Werte, Stunden und Tage', (
      tester,
    ) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/wetter');
      expect(
        tester.widget<Text>(find.byKey(const Key('weather-temp'))).data,
        '12°',
      );
      expect(find.text('Mässiger Regen'), findsOneWidget);
      expect(find.text('7 km/h'), findsOneWidget);
      expect(find.text('81%'), findsOneWidget);
      expect(find.text('0 mm'), findsWidgets);
      expect(find.text('Datenstand: 30.10.2026, 10:00 Uhr'), findsOneWidget);
      expect(find.text('Heute'), findsOneWidget);
      // 30.10.2026 ist ein Freitag → 31.10. Samstag.
      expect(find.text('Sa'), findsOneWidget);
      expect(find.text('10:00'), findsOneWidget);
      expect(
        env.where('/v1/forecast').single.url.queryParameters['timezone'],
        'Europe/Zurich',
      );
    });

    testWidgets(
      'Fehler beim Laden wird angezeigt und Aktualisieren funktioniert',
      (tester) async {
        final env = TestEnv(weatherFails: true);
        await env.pumpApp(tester, initialLocation: '/wetter');
        expect(find.text('Fehler beim Laden'), findsOneWidget);
        env.weatherFails = false;
        await tester.tap(
          find.byWidgetPredicate(
            (w) =>
                w is FaIcon && w.icon == FontAwesomeIcons.rotateRight.data,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Mässiger Regen'), findsOneWidget);
      },
    );
  });

  group('Links', () {
    testWidgets('zeigt Schar-E-Mail aus /api/config und öffnet mailto', (
      tester,
    ) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/links');
      expect(find.text('schar@example.ch'), findsOneWidget);
      await tester.tap(find.text('Schar E-Mail'));
      await tester.pumpAndSettle();
      expect(env.opener.opened.single.toString(), 'mailto:schar@example.ch');
    });

    testWidgets('nicht konfigurierte E-Mail wird gemeldet', (tester) async {
      final env = TestEnv(scharEmail: '');
      await env.pumpApp(tester, initialLocation: '/links');
      expect(find.text('Nicht konfiguriert'), findsOneWidget);
    });

    testWidgets('Notfallnummer: Bestätigung, dann Anruf', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/links');
      expect(find.byKey(const Key('call-zh')), findsNothing);
      await tapKey(tester, 'emergency-toggle');
      await tapKey(tester, 'call-zh');
      expect(find.text('Krisentelefon anrufen?'), findsOneWidget);

      await tapKey(tester, 'call-cancel');
      expect(env.opener.opened, isEmpty);

      await tapKey(tester, 'call-national');
      await tapKey(tester, 'call-confirm');
      expect(env.opener.opened.single.toString(), 'tel:+41792597690');
    });

    testWidgets('ohne Telefon-App wird die Nummer kopiert', (tester) async {
      final env = TestEnv();
      env.opener.result = false;
      String? clipboard;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboard = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await env.pumpApp(tester, initialLocation: '/links');
      await tapKey(tester, 'emergency-toggle');
      await tapKey(tester, 'call-zh');
      await tapKey(tester, 'call-confirm');
      expect(clipboard, '0800 505 202');
      expect(find.text('Nummer kopiert: 0800 505 202'), findsOneWidget);
    });

    testWidgets('Websites und Handbuch werden geöffnet, Feedback navigiert', (
      tester,
    ) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/links');
      await tester.tap(find.text('eCamp3'));
      await tester.pumpAndSettle();
      expect(env.opener.opened.last.toString(), 'https://app.ecamp3.ch/');
      await tester.tap(find.text('Handbuch'));
      await tester.pumpAndSettle();
      expect(env.opener.opened.last.path, '/handbuch/');
      await tester.tap(find.text('Datenschutz'));
      await tester.pumpAndSettle();
      expect(env.opener.opened.last.path, '/handbuch/datenschutz/');
      await tester.tap(find.text('Feedback & Bugreports'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('feedback-message')), findsOneWidget);
    });
  });

  group('Lager', () {
    Future<void> tapTitle(WidgetTester tester, int times) async {
      for (var i = 0; i < times; i++) {
        await tester.tap(find.byKey(const Key('page-title')));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();
    }

    testWidgets('zeigt nur aufgeschaltete Lager, Tipp öffnet das Padlet', (
      tester,
    ) async {
      final env = TestEnv();
      await env.pumpApp(tester);
      await tester.tap(find.text('Lager'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('lager-item-1')), findsOneWidget);
      expect(find.text('Sola 26'), findsOneWidget);
      expect(find.text('Pfila 26'), findsNothing);
      await tester.tap(find.byKey(const Key('lager-item-1')));
      await tester.pumpAndSettle();
      expect(
        env.opener.opened.single.toString(),
        'https://padlet.com/embed/sola',
      );
      await tester.tap(find.byTooltip('Schliessen'));
      await tester.pumpAndSettle();
      expect(find.text('Gruppenstunde'), findsOneWidget);
    });

    testWidgets('ohne aufgeschaltetes Lager erscheint ein Hinweis', (
      tester,
    ) async {
      final env = TestEnv(lager: []);
      await env.pumpApp(tester, initialLocation: '/lager');
      expect(find.byKey(const Key('lager-empty')), findsOneWidget);
    });

    testWidgets('Ladefehler lässt sich erneut versuchen', (tester) async {
      final env = TestEnv()..lagerFails = true;
      await env.pumpApp(tester, initialLocation: '/lager');
      expect(find.byKey(const Key('lager-retry')), findsOneWidget);
      expect(find.text('Fehlercode: TestFehler'), findsOneWidget);
      env.lagerFails = false;
      await tester.tap(find.byKey(const Key('lager-retry')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('lager-item-1')), findsOneWidget);
    });

    testWidgets('weniger als fünf Tipps auf den Titel tun nichts', (
      tester,
    ) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/lager');
      await tapTitle(tester, 4);
      expect(find.byKey(const Key('admin-login-dialog')), findsNothing);
    });

    testWidgets('fünf Tipps öffnen die Admin-Anmeldung, falsches Passwort', (
      tester,
    ) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/lager');
      await tapTitle(tester, 5);
      expect(find.byKey(const Key('admin-login-dialog')), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('admin-email')),
        'admin@example.ch',
      );
      await tester.enterText(find.byKey(const Key('admin-password')), 'falsch');
      await tester.tap(find.byKey(const Key('admin-submit')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('admin-login-error')), findsOneWidget);
      expect(find.byKey(const Key('lager-add')), findsNothing);
    });

    testWidgets('Admin-Anmeldung funktioniert mit Passwort-Managern', (
      tester,
    ) async {
      final calls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.textInput,
        (call) async {
          calls.add(call.method);
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.textInput,
          null,
        ),
      );
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/lager');
      await tapTitle(tester, 5);
      // E-Mail und Passwort stecken in derselben Autofill-Gruppe.
      for (final key in ['admin-email', 'admin-password']) {
        expect(
          find.ancestor(
            of: find.byKey(Key(key)),
            matching: find.byType(AutofillGroup),
          ),
          findsOneWidget,
          reason: key,
        );
      }
      final email = tester.widget<TextField>(find.byKey(const Key('admin-email')));
      expect(email.autofillHints, contains(AutofillHints.username));
      final password = tester.widget<TextField>(
        find.byKey(const Key('admin-password')),
      );
      expect(password.autofillHints, [AutofillHints.password]);

      await tester.enterText(
        find.byKey(const Key('admin-email')),
        'admin@example.ch',
      );
      await tester.enterText(find.byKey(const Key('admin-password')), 'geheim');
      await tester.tap(find.byKey(const Key('admin-submit')));
      await tester.pumpAndSettle();
      // Nach der Anmeldung bietet der Passwort-Manager das Speichern an.
      expect(calls, contains('TextInput.finishAutofillContext'));
    });

    testWidgets('Admin schaltet Lager auf, legt an und löscht', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/lager');
      await tapTitle(tester, 5);
      await tester.enterText(
        find.byKey(const Key('admin-email')),
        'admin@example.ch',
      );
      await tester.enterText(
        find.byKey(const Key('admin-password')),
        'geheim',
      );
      await tester.tap(find.byKey(const Key('admin-submit')));
      await tester.pumpAndSettle();
      // Verwaltung zeigt auch nicht aufgeschaltete Lager.
      expect(find.byKey(const Key('lager-row-2')), findsOneWidget);

      await tester.tap(find.byKey(const Key('lager-switch-2')));
      await tester.pumpAndSettle();
      expect(env.lager.last['aktiv'], true);
      final put = env.where('/api/lager').lastWhere((r) => r.method == 'PUT');
      expect(put.headers['Authorization'], 'Bearer jwt-admin');
      expect(put.json, {'aktiv': true});

      await tester.tap(find.byKey(const Key('lager-add')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('lager-name')), 'Hela 27');
      await tester.enterText(
        find.byKey(const Key('lager-url')),
        'https://evil.example/x',
      );
      await tester.tap(find.byKey(const Key('lager-save')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('lager-form-error')), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('lager-url')),
        'https://padlet.com/embed/hela',
      );
      await tester.tap(find.byKey(const Key('lager-save')));
      await tester.pumpAndSettle();
      expect(env.lager.map((l) => l['name']), contains('Hela 27'));

      await tester.tap(find.byKey(const Key('lager-delete-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('lager-delete-confirm')));
      await tester.pumpAndSettle();
      expect(env.lager.map((l) => l['id']), isNot(contains(1)));

      // Abmelden führt zur Lager-Seite, die ihre Liste neu vom Server lädt:
      // Lager 2 ist jetzt aufgeschaltet, Lager 1 gelöscht.
      final before = env.where('/api/lager').length;
      await tester.ensureVisible(find.byKey(const Key('admin-logout')));
      await tester.tap(find.byKey(const Key('admin-logout')));
      await tester.pumpAndSettle();
      expect(env.where('/api/lager').length, greaterThan(before));
      expect(find.byKey(const Key('lager-item-2')), findsOneWidget);
      expect(find.byKey(const Key('lager-item-1')), findsNothing);
    });
  });

  group('Einkaufsliste', () {
    testWidgets('ist über die Gruppenstunde erreichbar und zeigt die Artikel', (
      tester,
    ) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/uebersicht');
      expect(find.text('Einkaufsliste'), findsNothing);
      await tester.tap(find.text('Gruppenstunde'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Einkaufsliste'));
      await tester.pumpAndSettle();
      expect(find.text('Milch'), findsOneWidget);
      expect(find.text('2 l'), findsOneWidget);
      expect(find.text('Brot'), findsOneWidget);
    });

    testWidgets('Artikel hinzufügen sendet Artikel und Menge', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/einkauf');
      await enter(tester, 'einkauf-artikel', 'Äpfel');
      await enter(tester, 'einkauf-menge', '1 kg');
      await tapKey(tester, 'einkauf-add');
      final post = env
          .where('/api/einkauf')
          .singleWhere((r) => r.method == 'POST');
      expect(post.json, {'artikel': 'Äpfel', 'menge': '1 kg'});
      expect(find.text('Äpfel'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('einkauf-artikel')))
            .controller!
            .text,
        isEmpty,
      );
    });

    testWidgets('ohne Artikel wird nichts gesendet', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/einkauf');
      await tapKey(tester, 'einkauf-add');
      expect(find.text('Bitte Artikel angeben.'), findsOneWidget);
      expect(env.where('/api/einkauf').where((r) => r.method == 'POST'), isEmpty);
    });

    testWidgets('abhaken und löschen, kein Sammel-Entfernen mehr', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/einkauf');
      await tapKey(tester, 'einkauf-item-1');
      final put = env.where('/api/einkauf').singleWhere((r) => r.method == 'PUT');
      expect(put.url.queryParameters['id'], '1');
      expect(put.json, {'erledigt': true});

      await tapKey(tester, 'einkauf-delete-2');
      expect(env.einkauf.map((a) => a['id']), [1]);

      expect(find.byTooltip('Erledigte entfernen'), findsNothing);

      await tapKey(tester, 'einkauf-delete-1');
      expect(env.einkauf, isEmpty);
      expect(find.byKey(const Key('einkauf-empty')), findsOneWidget);
    });

    testWidgets('Ladefehler zeigt Code und lässt sich erneut versuchen', (
      tester,
    ) async {
      final env = TestEnv(einkaufFails: true);
      await env.pumpApp(tester, initialLocation: '/einkauf');
      expect(find.text('Fehlercode: TestFehler'), findsOneWidget);
      env.einkaufFails = false;
      await tapKey(tester, 'einkauf-retry');
      expect(find.text('Milch'), findsOneWidget);
    });
  });

  group('Schubladen-Codes', () {
    Future<void> tapTitle(WidgetTester tester, int times) async {
      for (var i = 0; i < times; i++) {
        await tester.tap(find.byKey(const Key('page-title')));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();
    }

    testWidgets('Scan fragt nach und setzt den Artikel auf die Liste', (
      tester,
    ) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/einkauf?vorlage=8');
      expect(find.byKey(const Key('einkauf-scan-dialog')), findsOneWidget);
      expect(
        find.text('Zucker auf die Einkaufsliste setzen?'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('einkauf-scan-already')), findsNothing);
      expect(env.where('/api/schublade').where((r) => r.method == 'POST'), isEmpty);
      // Ohne "Menge frei" gibt es kein Mengenfeld.
      expect(find.byKey(const Key('einkauf-scan-menge')), findsNothing);
      await tester.tap(find.byKey(const Key('einkauf-scan-add')));
      await tester.pumpAndSettle();
      final post = env
          .where('/api/schublade')
          .singleWhere((r) => r.method == 'POST');
      expect(post.url.queryParameters['id'], '8');
      expect(post.json, isEmpty);
      expect(env.einkauf.last['artikel'], 'Zucker');
      expect(find.text('Zucker steht jetzt auf der Einkaufsliste.'), findsOneWidget);
      expect(find.text('Zucker'), findsOneWidget);
    });

    testWidgets('Abbrechen fügt nichts hinzu, Hinweis bei offenem Artikel', (
      tester,
    ) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/einkauf?vorlage=7');
      expect(
        find.text('Milch (2 l) auf die Einkaufsliste setzen?'),
        findsOneWidget,
      );
      // Milch steht in der Testliste schon offen.
      expect(find.byKey(const Key('einkauf-scan-already')), findsOneWidget);
      await tester.tap(find.text('Abbrechen'));
      await tester.pumpAndSettle();
      expect(env.where('/api/schublade').where((r) => r.method == 'POST'), isEmpty);
    });

    testWidgets('Menge frei: angemeldet die Menge selbst eingeben', (
      tester,
    ) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/einkauf?vorlage=9');
      expect(find.text('Eier auf die Einkaufsliste setzen?'), findsOneWidget);
      final field = tester.widget<TextField>(
        find.byKey(const Key('einkauf-scan-menge')),
      );
      expect(field.controller!.text, '6 Stück');
      await tester.enterText(find.byKey(const Key('einkauf-scan-menge')), '12');
      await tester.tap(find.byKey(const Key('einkauf-scan-add')));
      await tester.pumpAndSettle();
      final post = env
          .where('/api/schublade')
          .singleWhere((r) => r.method == 'POST');
      expect(post.json, {'menge': '12'});
      expect(env.einkauf.last['menge'], '12');
    });

    testWidgets('ohne Anmeldung: Code ohne PIN hinzufügen, Erfolgsmeldung', (
      tester,
    ) async {
      final env = TestEnv();
      await env.pumpApp(
        tester,
        loggedIn: false,
        initialLocation: '/einkauf?vorlage=9',
      );
      expect(find.byKey(const Key('pin-field')), findsNothing);
      expect(find.byKey(const Key('einkauf-scan-dialog')), findsOneWidget);
      await tester.enterText(find.byKey(const Key('einkauf-scan-menge')), '10');
      await tester.tap(find.byKey(const Key('einkauf-scan-add')));
      await tester.pumpAndSettle();
      expect(
        find.text('Eier steht jetzt auf der Einkaufsliste. Danke!'),
        findsOneWidget,
      );
      expect(env.einkauf.last, containsPair('menge', '10'));
      // Kein Einblick in die Liste ohne Anmeldung.
      expect(find.text('Milch'), findsNothing);
      expect(env.where('/api/einkauf'), isEmpty);
    });

    testWidgets('ohne Anmeldung: Abbrechen fügt nichts hinzu', (tester) async {
      final env = TestEnv();
      await env.pumpApp(
        tester,
        loggedIn: false,
        initialLocation: '/einkauf?vorlage=9',
      );
      await tester.tap(find.text('Abbrechen'));
      await tester.pumpAndSettle();
      expect(find.text('Nichts hinzugefügt.'), findsOneWidget);
      expect(env.where('/api/schublade').where((r) => r.method == 'POST'), isEmpty);
    });

    testWidgets('gelöschter Code wird gemeldet', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/einkauf?vorlage=99');
      expect(find.byKey(const Key('einkauf-scan-dialog')), findsNothing);
      expect(
        find.text('Diesen Schubladen-Code gibt es nicht mehr.'),
        findsOneWidget,
      );
    });

    testWidgets('ohne Login: nach dem PIN geht es mit dem Code weiter', (
      tester,
    ) async {
      final env = TestEnv();
      await env.pumpApp(
        tester,
        loggedIn: false,
        initialLocation: '/einkauf?vorlage=8',
      );
      expect(find.byKey(const Key('pin-field')), findsOneWidget);
      await enter(tester, 'pin-field', '1234');
      await tapKey(tester, 'login-button');
      await settle(tester);
      expect(find.byKey(const Key('einkauf-scan-dialog')), findsOneWidget);
      expect(
        find.text('Zucker auf die Einkaufsliste setzen?'),
        findsOneWidget,
      );
    });

    testWidgets('Admin legt Code an, sieht QR-Code und Link, löscht', (
      tester,
    ) async {
      String? clipboard;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboard = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/einkauf');
      await tapTitle(tester, 5);
      await tester.enterText(
        find.byKey(const Key('admin-email')),
        'admin@example.ch',
      );
      await tester.enterText(
        find.byKey(const Key('admin-password')),
        'geheim',
      );
      await tester.tap(find.byKey(const Key('admin-submit')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('vorlage-add')), findsOneWidget);
      expect(find.byKey(const Key('vorlage-row-7')), findsOneWidget);

      await tapKey(tester, 'vorlage-add');
      await tester.tap(find.byKey(const Key('vorlage-save')));
      await tester.pumpAndSettle();
      expect(find.text('Bitte gib einen Artikel ein.'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('vorlage-artikel')), 'Mehl');
      await tester.enterText(find.byKey(const Key('vorlage-menge')), '1 kg');
      await tester.tap(find.byKey(const Key('vorlage-save')));
      await tester.pumpAndSettle();
      final post = env
          .where('/api/einkauf-vorlage')
          .singleWhere((r) => r.method == 'POST');
      expect(post.headers['Authorization'], 'Bearer jwt-admin');
      expect(post.json, {
        'artikel': 'Mehl',
        'menge': '1 kg',
        'ohneLogin': false,
        'mengeFrei': false,
      });
      expect(find.text('Mehl'), findsOneWidget);

      await tapKey(tester, 'vorlage-qr-7');
      expect(find.byKey(const Key('vorlage-qr-image')), findsOneWidget);
      const link = 'https://jubla-wald-reporting.netlify.app/einkauf?vorlage=7';
      expect(find.text(link), findsOneWidget);
      await tester.tap(find.byKey(const Key('vorlage-copy-link')));
      await tester.pumpAndSettle();
      expect(clipboard, link);
      expect(find.text('Link kopiert.'), findsOneWidget);
      await tester.tap(find.text('Schliessen').last);
      await tester.pumpAndSettle();

      await tapKey(tester, 'vorlage-delete-8');
      await tester.tap(find.byKey(const Key('vorlage-delete-confirm')));
      await tester.pumpAndSettle();
      expect(env.vorlagen.map((v) => v['id']), isNot(contains(8)));
      expect(find.byKey(const Key('vorlage-row-8')), findsNothing);
    });

    Future<void> adminLogin(WidgetTester tester) async {
      await tapTitle(tester, 5);
      await tester.enterText(
        find.byKey(const Key('admin-email')),
        'admin@example.ch',
      );
      await tester.enterText(
        find.byKey(const Key('admin-password')),
        'geheim',
      );
      await tester.tap(find.byKey(const Key('admin-submit')));
      await tester.pumpAndSettle();
    }

    testWidgets('Admin schaltet ohne Anmeldung und Menge frei ein', (
      tester,
    ) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/einkauf');
      await adminLogin(tester);
      expect(find.text('6 Stück · ohne Anmeldung · Menge frei'), findsOneWidget);
      await tapKey(tester, 'vorlage-edit-7');
      await tester.tap(find.byKey(const Key('vorlage-ohne-login')));
      await tester.tap(find.byKey(const Key('vorlage-menge-frei')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('vorlage-save')));
      await tester.pumpAndSettle();
      final put = env
          .where('/api/einkauf-vorlage')
          .singleWhere((r) => r.method == 'PUT');
      expect(put.json, {
        'artikel': 'Milch',
        'menge': '2 l',
        'ohneLogin': true,
        'mengeFrei': true,
      });
    });

    testWidgets('QR-Code als Bild herunterladen', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/einkauf');
      await adminLogin(tester);
      await tapKey(tester, 'vorlage-qr-7');
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const Key('vorlage-download')));
        // PNG erzeugen braucht echte Zeit (Bild-Kodierung).
        for (var i = 0; i < 50 && env.files.saved.isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      });
      await tester.pumpAndSettle();
      expect(env.files.saved, hasLength(1));
      final (name, bytes, mime) = env.files.saved.single;
      expect(name, 'schublade-milch.png');
      expect(mime, 'image/png');
      // PNG-Signatur
      expect(bytes.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
      expect(find.text('Gespeichert: schublade-milch.png'), findsOneWidget);
    });

    testWidgets('ohne Speichern (Android) erscheint ein Hinweis', (
      tester,
    ) async {
      final env = TestEnv();
      env.files.supported = false;
      await env.pumpApp(tester, initialLocation: '/einkauf');
      await adminLogin(tester);
      await tapKey(tester, 'vorlage-qr-7');
      expect(find.byKey(const Key('vorlage-download')), findsNothing);
      expect(
        find.textContaining('Herunterladen geht im Browser'),
        findsOneWidget,
      );
    });

    testWidgets('Verwaltung ohne Admin-Anmeldung geht zurück', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/einkauf/verwalten');
      expect(find.byKey(const Key('vorlage-add')), findsNothing);
      expect(find.byKey(const Key('einkauf-artikel')), findsOneWidget);
      expect(env.where('/api/einkauf-vorlage'), isEmpty);
    });
  });

  group('Leiterplanung', () {
    testWidgets('zeigt Gruppenstunden, offene Stellen und Hinweise', (
      tester,
    ) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/gruppenstunde');
      await tester.tap(find.text('Leiterplanung'));
      await tester.pumpAndSettle();
      expect(find.text('Fr 04.12.2026'), findsOneWidget);
      expect(find.text('Ferien'), findsOneWidget);
      expect(find.byKey(const Key('planung-eintragen-2-haupt')), findsNothing);
      expect(find.text('Sa 05.12.2026'), findsOneWidget);
      expect(find.text('Vorbereitung Weihnachtsfeier'), findsOneWidget);
      expect(find.text('Es fehlt noch die Hilfsleitung'), findsOneWidget);
      expect(find.text('Besetzt'), findsOneWidget);
      expect(find.text('Anna'), findsOneWidget);
      expect(
        find.byKey(const Key('planung-eintragen-3-hilfs')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('planung-eintragen-3-haupt')), findsNothing);
    });

    testWidgets('Semester wechseln', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/leiterplanung');
      expect(find.text('Vorbereitung Weihnachtsfeier'), findsOneWidget);
      expect(find.text('Biberstunde'), findsNothing);
      await tapKey(tester, 'planung-semester-1');
      expect(find.text('Biberstunde'), findsOneWidget);
      expect(find.text('Vorbereitung Weihnachtsfeier'), findsNothing);
      expect(
        env.where('/api/planung').last.url.queryParameters['semester'],
        '1',
      );
    });

    testWidgets('eintragen und austragen', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/leiterplanung');
      await tapKey(tester, 'planung-eintragen-3-hilfs');
      await tester.enterText(find.byKey(const Key('planung-name')), 'Chiara');
      await tester.tap(find.byKey(const Key('planung-name-ok')));
      await tester.pumpAndSettle();
      final post = env
          .where('/api/planung')
          .singleWhere((r) => r.method == 'POST');
      expect(post.url.queryParameters['semester'], '2');
      expect(post.json, {
        'aktion': 'eintragen',
        'zeile': 3,
        'rolle': 'hilfs',
        'name': 'Chiara',
      });
      expect(find.text('Chiara'), findsOneWidget);
      expect(find.text('Besetzt'), findsNWidgets(2));

      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('planung-person-3-haupt')),
          matching: find.byTooltip('Entfernen'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Austragen?'), findsOneWidget);
      // Der Grund ist Pflicht.
      await tester.enterText(find.byKey(const Key('planung-field-von')), 'Ben');
      await tester.tap(find.byKey(const Key('planung-form-ok')));
      await tester.pumpAndSettle();
      expect(find.text('Bitte einen Grund angeben.'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('planung-field-grund')),
        'krank',
      );
      await tester.tap(find.byKey(const Key('planung-form-ok')));
      await tester.pumpAndSettle();
      final delete = env
          .where('/api/planung')
          .where((r) => r.method == 'POST')
          .last;
      expect(delete.json['aktion'], 'austragen');
      expect(delete.json['rolle'], 'haupt');
      expect(delete.json['name'], 'Anna');
      expect(delete.json['von'], 'Ben');
      expect(delete.json['grund'], 'krank');
      expect(find.text('Anna'), findsNothing);
      expect(
        find.byKey(const Key('planung-eintragen-3-haupt')),
        findsOneWidget,
      );
    });

    testWidgets('Leitung wechseln mit Grund', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/leiterplanung');
      await tester.tap(find.byKey(const Key('planung-person-3-haupt')));
      await tester.pumpAndSettle();
      expect(find.text('Leitung wechseln'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('planung-field-neu')),
        'Tobias',
      );
      await tester.enterText(find.byKey(const Key('planung-field-von')), 'Ben');
      await tester.enterText(
        find.byKey(const Key('planung-field-grund')),
        'Tausch',
      );
      await tester.tap(find.byKey(const Key('planung-form-ok')));
      await tester.pumpAndSettle();
      final post = env
          .where('/api/planung')
          .where((r) => r.method == 'POST')
          .last;
      expect(post.json['aktion'], 'wechseln');
      expect(post.json['alt'], 'Anna');
      expect(post.json['neu'], 'Tobias');
      expect(find.text('Tobias'), findsOneWidget);
      expect(find.text('Anna'), findsNothing);
      // Der Verlauf lässt sich aufklappen.
      await tapKey(tester, 'planung-history-3');
      expect(find.textContaining('Gewechselt von Ben: Tausch'), findsOneWidget);
    });

    testWidgets('Wechsel meldet, wenn inzwischen jemand anderes drin steht', (
      tester,
    ) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/leiterplanung');
      env.termine[2]!.firstWhere((t) => t['id'] == 3)['haupt'] = 'Dora';
      await tester.tap(find.byKey(const Key('planung-person-3-haupt')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('planung-field-neu')),
        'Tobias',
      );
      await tester.enterText(find.byKey(const Key('planung-field-von')), 'Ben');
      await tester.enterText(find.byKey(const Key('planung-field-grund')), 'x');
      await tester.tap(find.byKey(const Key('planung-form-ok')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Hier hat inzwischen jemand anderes'),
        findsOneWidget,
      );
      expect(find.text('Dora'), findsOneWidget);
    });

    testWidgets('Bemerkung ändern', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/leiterplanung');
      await tapKey(tester, 'planung-edit-3');
      expect(find.text('Vorbereitung Weihnachtsfeier'), findsWidgets);
      await tester.enterText(
        find.byKey(const Key('planung-field-bemerkung')),
        'Treffpunkt Bahnhof',
      );
      await tester.enterText(find.byKey(const Key('planung-field-von')), 'Ben');
      await tester.enterText(
        find.byKey(const Key('planung-field-grund')),
        'Ort geändert',
      );
      await tester.tap(find.byKey(const Key('planung-form-ok')));
      await tester.pumpAndSettle();
      final post = env
          .where('/api/planung')
          .where((r) => r.method == 'POST')
          .last;
      expect(post.json['aktion'], 'bemerkung');
      expect(post.json.containsKey('titel'), isFalse);
      expect(find.text('Treffpunkt Bahnhof'), findsOneWidget);
    });

    testWidgets('Text eines Hinweises ändern', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/leiterplanung');
      await tapKey(tester, 'planung-edit-2');
      await tester.enterText(
        find.byKey(const Key('planung-field-titel')),
        'Weihnachtsferien',
      );
      await tester.enterText(find.byKey(const Key('planung-field-von')), 'Ben');
      await tester.enterText(
        find.byKey(const Key('planung-field-grund')),
        'genauer',
      );
      await tester.tap(find.byKey(const Key('planung-form-ok')));
      await tester.pumpAndSettle();
      expect(find.text('Weihnachtsferien'), findsOneWidget);
    });

    testWidgets('Gruppenstunde fällt aus und findet wieder statt', (
      tester,
    ) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/leiterplanung');
      await tapKey(tester, 'planung-ausfall-3');
      await tester.tap(find.byKey(const Key('planung-form-ok')));
      await tester.pumpAndSettle();
      expect(find.text('Bitte einen Grund angeben.'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('planung-field-grund')),
        'Ferien',
      );
      await tester.enterText(find.byKey(const Key('planung-field-von')), 'Ben');
      await tester.tap(find.byKey(const Key('planung-form-ok')));
      await tester.pumpAndSettle();
      final post = env
          .where('/api/planung')
          .where((r) => r.method == 'POST')
          .last;
      expect(post.json['aktion'], 'ausfall');
      expect(post.json['ausfall'], true);
      expect(post.json['grund'], 'Ferien');
      // Die Karte bleibt sichtbar, rot durchgestrichen, ohne Eintragen.
      expect(find.text('Fällt aus: Ferien'), findsOneWidget);
      expect(find.byKey(const Key('planung-eintragen-3-hilfs')), findsNothing);
      expect(find.byKey(const Key('planung-ausfall-3')), findsNothing);
      final datum = tester.widget<Text>(find.text('Sa 05.12.2026'));
      expect(datum.style?.decoration, TextDecoration.lineThrough);
      expect(datum.style?.color, isNotNull);

      await tapKey(tester, 'planung-restore-3');
      await tester.enterText(find.byKey(const Key('planung-field-von')), 'Ben');
      await tester.enterText(
        find.byKey(const Key('planung-field-grund')),
        'doch genug Leitende',
      );
      await tester.tap(find.byKey(const Key('planung-form-ok')));
      await tester.pumpAndSettle();
      expect(find.text('Fällt aus: Ferien'), findsNothing);
      expect(find.byKey(const Key('planung-eintragen-3-hilfs')), findsOneWidget);
    });

    testWidgets('Eintragen bei ausgefallener Gruppenstunde wird gemeldet', (
      tester,
    ) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/leiterplanung');
      env.termine[2]!.firstWhere((t) => t['id'] == 3)['ausfall'] = 'Ferien';
      await tapKey(tester, 'planung-eintragen-3-hilfs');
      await tester.enterText(find.byKey(const Key('planung-name')), 'Eva');
      await tester.tap(find.byKey(const Key('planung-name-ok')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Diese Gruppenstunde fällt aus'),
        findsOneWidget,
      );
      expect(find.text('Fällt aus: Ferien'), findsOneWidget);
    });

    testWidgets('neuen Termin anlegen', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/leiterplanung');
      await tapKey(tester, 'planung-add-termin');
      await tester.tap(find.byKey(const Key('planung-termin-ok')));
      await tester.pumpAndSettle();
      expect(find.text('Bitte Datum wählen.'), findsOneWidget);
      expect(find.text('Bitte einen Namen angeben.'), findsOneWidget);

      await tester.tap(find.byKey(const Key('planung-termin-date')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('planung-kind-note')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('planung-termin-ok')));
      await tester.pumpAndSettle();
      expect(find.text('Bitte einen Text angeben.'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('planung-termin-title')),
        'Kinderfestival',
      );
      await tester.enterText(
        find.byKey(const Key('planung-termin-name')),
        'Ben',
      );
      await tester.tap(find.byKey(const Key('planung-termin-ok')));
      await tester.pumpAndSettle();
      final post = env
          .where('/api/planung')
          .where((r) => r.method == 'POST')
          .last;
      expect(post.json['aktion'], 'termin');
      expect(post.json['typ'], 'hinweis');
      expect(post.json['titel'], 'Kinderfestival');
      expect(post.json['datum'], matches(RegExp(r'^\d{2}\.\d{2}\.\d{4}$')));
      expect(find.text('Kinderfestival'), findsOneWidget);
    });

    testWidgets('doppelter Name wird gemeldet', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/leiterplanung');
      await tapKey(tester, 'planung-eintragen-3-hilfs');
      await tester.enterText(find.byKey(const Key('planung-name')), 'Anna');
      await tester.tap(find.byKey(const Key('planung-name-ok')));
      await tester.pumpAndSettle();
      expect(find.text('Dieser Name ist schon eingetragen.'), findsOneWidget);
    });

    testWidgets('besetzte Stelle wird gemeldet', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/leiterplanung');
      // Jemand anderes war schneller: die Stelle ist beim Absenden besetzt.
      env.termine[2]!.firstWhere((t) => t['id'] == 3)['hilfs'] = 'Dora';
      await tapKey(tester, 'planung-eintragen-3-hilfs');
      await tester.enterText(find.byKey(const Key('planung-name')), 'Eva');
      await tester.tap(find.byKey(const Key('planung-name-ok')));
      await tester.pumpAndSettle();
      expect(find.text('Diese Stelle ist inzwischen besetzt.'), findsOneWidget);
      expect(find.text('Dora'), findsOneWidget);
    });

    Future<void> openAdmin(WidgetTester tester) async {
      for (var i = 0; i < 5; i++) {
        await tester.tap(find.byKey(const Key('page-title')));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('admin-email')),
        'admin@example.ch',
      );
      await tester.enterText(find.byKey(const Key('admin-password')), 'geheim');
      await tester.tap(find.byKey(const Key('admin-submit')));
      await tester.pumpAndSettle();
    }

    Future<void> addSemester(
      WidgetTester tester,
      String name,
      String link,
    ) async {
      await tester.tap(find.byKey(const Key('planung-add-semester')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('planung-semester-name')),
        name,
      );
      await tester.enterText(
        find.byKey(const Key('planung-semester-link')),
        link,
      );
      await tester.tap(find.byKey(const Key('planung-semester-ok')));
      await tester.pumpAndSettle();
    }

    testWidgets('Leitende sehen keine Verwaltung', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/leiterplanung');
      expect(find.byKey(const Key('planung-add-semester')), findsNothing);
      expect(find.byKey(const Key('planung-delete-2')), findsNothing);
    });

    testWidgets('Verwaltung ohne Admin-Anmeldung geht zurück', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/leiterplanung/verwalten');
      expect(find.byKey(const Key('planung-add-semester')), findsNothing);
      expect(
        find.byKey(const Key('planung-eintragen-3-hilfs')),
        findsOneWidget,
      );
    });

    testWidgets('Admin fügt ein Semester hinzu und entfernt es', (
      tester,
    ) async {
      final env = TestEnv(planungSemester: [], termine: {});
      await env.pumpApp(tester, initialLocation: '/leiterplanung');
      expect(find.byKey(const Key('planung-empty')), findsOneWidget);
      await openAdmin(tester);
      expect(find.byKey(const Key('planung-admin-empty')), findsOneWidget);
      expect(
        find.text(
          'Gib jedes Sheet zum Bearbeiten für dieses Konto frei: bot@example.iam',
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('planung-add-semester')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('planung-semester-ok')));
      await tester.pumpAndSettle();
      expect(find.text('Bitte einen Namen angeben.'), findsOneWidget);
      expect(
        find.text('Bitte einen Link zu einem Google Sheet angeben.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Abbrechen'));
      await tester.pumpAndSettle();

      await addSemester(
        tester,
        'Frühling 2027',
        'https://docs.google.com/spreadsheets/d/1AbCdEfGhIjKlMnOpQrStUvWxYz/edit',
      );
      final post = env
          .where('/api/planung')
          .singleWhere((r) => r.method == 'POST');
      expect(post.headers['Authorization'], 'Bearer jwt-admin');
      expect(post.json['name'], 'Frühling 2027');
      expect(post.json['link'], contains('/spreadsheets/d/'));
      expect(find.byKey(const Key('planung-admin-row-10')), findsOneWidget);

      await tapKey(tester, 'planung-delete-10');
      await tester.tap(find.byKey(const Key('planung-admin-confirm')));
      await tester.pumpAndSettle();
      expect(env.planungSemester, isEmpty);
    });

    testWidgets('nicht lesbares Sheet wird gemeldet', (tester) async {
      final env = TestEnv(planungSemester: [], termine: {});
      await env.pumpApp(tester, initialLocation: '/leiterplanung');
      await openAdmin(tester);
      await addSemester(
        tester,
        'FS 27',
        'https://docs.google.com/spreadsheets/d/gesperrt1234567890/edit',
      );
      expect(
        find.text(
          'Das Sheet konnte nicht gelesen werden. Ist es für das Konto der App zum Bearbeiten freigegeben?',
        ),
        findsOneWidget,
      );
      expect(env.planungSemester, isEmpty);
    });

    testWidgets('Ladefehler lässt sich erneut versuchen', (tester) async {
      final env = TestEnv(planungFails: true);
      await env.pumpApp(tester, initialLocation: '/leiterplanung');
      expect(find.text('Fehlercode: TestFehler'), findsOneWidget);
      env.planungFails = false;
      await tapKey(tester, 'planung-retry');
      expect(find.text('Vorbereitung Weihnachtsfeier'), findsOneWidget);
    });
  });

  group('Mehrsprachigkeit', () {
    testWidgets(
      'Sprachwahl auf dem Handy nur bei Anmeldung und Übersicht',
      (tester) async {
        final env = TestEnv();
        await env.pumpApp(tester, loggedIn: false);
        expect(find.byType(LangSwitcher), findsOneWidget);
        await env.pumpApp(tester, initialLocation: '/uebersicht');
        expect(find.byKey(LangSwitcher.menuKey), findsOneWidget);
        for (final route in ['/gruppenstunde', '/strike', '/einkauf', '/links']) {
          await env.pumpApp(tester, initialLocation: route);
          expect(find.byType(LangSwitcher), findsNothing, reason: route);
        }
      },
    );

    testWidgets('Computer-Ansicht: Sprachwahl auf jeder Seite in der Seitenleiste', (
      tester,
    ) async {
      final env = TestEnv();
      for (final route in ['/uebersicht', '/strike', '/einkauf']) {
        await env.pumpApp(
          tester,
          initialLocation: route,
          size: const Size(1280, 900),
        );
        expect(find.byType(LangSwitcher), findsOneWidget, reason: route);
        expect(
          find.descendant(
            of: find.byType(DesktopSidebar),
            matching: find.byType(LangSwitcher),
          ),
          findsOneWidget,
          reason: route,
        );
      }
    });

    testWidgets(
      'Sprachumschalter wirkt sofort auf alle Texte und wird gespeichert',
      (tester) async {
        final env = TestEnv();
        await env.pumpApp(tester);
        expect(find.text('Gruppenstunde'), findsOneWidget);
        for (final (code, label) in [
          ('English', 'Group meeting'),
          ('Français', 'Heure de groupe'),
          ('Italiano', 'Incontro di gruppo'),
          ('Deutsch', 'Gruppenstunde'),
        ]) {
          await tester.tap(find.byKey(LangSwitcher.menuKey));
          await tester.pumpAndSettle();
          await tester.tap(find.text(code));
          await tester.pumpAndSettle();
          expect(find.text(label), findsOneWidget, reason: code);
        }
        await tester.tap(find.byKey(LangSwitcher.menuKey));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Français'));
        await tester.pumpAndSettle();
        expect(env.prefs.getString('lang'), 'fr');
      },
    );

    for (final lang in I18n.supported) {
      testWidgets('Kein Rohschlüssel sichtbar auf irgendeiner Seite ($lang)', (
        tester,
      ) async {
        final env = TestEnv();
        await env.pumpApp(tester, lang: lang, loggedIn: false);
        // Login-Seite
        expect(
          visibleTexts(tester).where(rawKeyPattern.hasMatch),
          isEmpty,
          reason: 'login/$lang',
        );

        for (final route in Routes.all.skip(1)) {
          await env.pumpApp(tester, lang: lang, initialLocation: route);
          if (route == Routes.links) {
            await tapKey(tester, 'emergency-toggle');
            await tapKey(tester, 'call-zh');
          }
          final raw = visibleTexts(
            tester,
          ).where(rawKeyPattern.hasMatch).toList();
          expect(raw, isEmpty, reason: '$route/$lang: $raw');
          expect(
            visibleTexts(tester).where((t) => t.trim().isEmpty).length,
            lessThan(visibleTexts(tester).length),
            reason: '$route/$lang',
          );
        }
      });
    }

    testWidgets('Fehlermeldungen sind in jeder Sprache übersetzt (Strike)', (
      tester,
    ) async {
      final env = TestEnv();
      await env.pumpApp(tester, lang: 'it', initialLocation: '/strike');
      await tester.tap(find.byTooltip('Salva'));
      await tester.pump();
      expect(find.text("Indicare l'animatore/-trice."), findsOneWidget);
    });
  });

  group('ApiClient', () {
    test(
      'Cookie wird nur bei Cookie-Verwaltung gelesen und gesendet',
      () async {
        final env = TestEnv();
        final client = ApiClient(
          client: env.client,
          baseUrl: 'https://x',
          manageCookie: false,
        );
        final r = await client.postFormRaw('/api/login', {'pin': '1234'});
        expect(r.statusCode, 200);
        expect(client.authToken, isNull);
        await client.get('/api/config');
        expect(env.requests.last.headers.containsKey('Cookie'), isFalse);
      },
    );

    test('401/403 lösen UnauthorizedException und Callback aus', () async {
      final env = TestEnv(strikeStatus: 403);
      var called = 0;
      final client = ApiClient(
        client: env.client,
        baseUrl: 'https://x',
        manageCookie: true,
        onUnauthorized: () => called++,
      );
      await expectLater(
        client.postJson('/api/strikes', {}),
        throwsA(isA<UnauthorizedException>()),
      );
      expect(called, 1);
    });
  });

  group('Computer-Ansicht', () {
    testWidgets('breites Fenster zeigt Seitenleiste mit Navigation', (
      tester,
    ) async {
      final env = TestEnv();
      await env.pumpApp(
        tester,
        initialLocation: Routes.overview,
        size: const Size(1280, 900),
      );
      await settle(tester);

      // Seitenleiste: vier Ziele plus Abmelden.
      expect(find.text('Übersicht'), findsWidgets);
      expect(find.text('Abmelden'), findsOneWidget);

      await tester.tap(find.text('Links').first);
      await settle(tester);
      expect(find.text('Notfall & Krise'), findsOneWidget);
      // Sprachwahl nur einmal (in der Seitenleiste).
      expect(find.text('DE'), findsOneWidget);
    });

    testWidgets('Windows-App: Tastenkürzel wechseln den Bereich und zeigen Hilfe', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      try {
        final env = TestEnv();
        await env.pumpApp(
          tester,
          initialLocation: Routes.overview,
          size: const Size(1280, 900),
        );
        await settle(tester);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.digit3);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await settle(tester);
        expect(find.text('Notfall & Krise'), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.f1);
        await settle(tester);
        expect(find.byKey(const Key('shortcuts-dialog')), findsOneWidget);
        expect(find.text('Strg+2'), findsOneWidget);
        await tester.tap(find.text('Schliessen'));
        await settle(tester);

        // Alt allein blendet die Menüleiste ein und wieder aus.
        expect(find.byKey(const Key('app-menu-bar')), findsNothing);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
        await settle(tester);
        expect(find.byKey(const Key('app-menu-bar')), findsOneWidget);
        expect(find.text('Gehe zu'), findsOneWidget);
        // Die Seitenleiste hat keinen Tastenkürzel-Eintrag mehr; das Alt-Menü
        // bietet Version prüfen und Über.
        expect(find.text('Tastenkürzel'), findsNothing);
        await tester.tap(find.text('Hilfe'));
        await settle(tester);
        await tester.tap(find.text('Version prüfen'));
        await settle(tester);
        expect(find.byKey(const Key('app-menu-bar')), findsNothing);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
        await settle(tester);
        await tester.tap(find.text('Hilfe'));
        await settle(tester);
        await tester.tap(find.text('Über die JUBL(A)PP'));
        await settle(tester);
        expect(find.byKey(const Key('about-dialog')), findsOneWidget);
        expect(find.text('Eine App der Jubla Wald/ZH'), findsOneWidget);
        await tester.tap(find.text('Schliessen'));
        await settle(tester);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
        await settle(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);
        expect(find.byKey(const Key('app-menu-bar')), findsNothing);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets('Browser: keine Tastenkürzel in der Seitenleiste', (
      tester,
    ) async {
      final env = TestEnv();
      await env.pumpApp(
        tester,
        initialLocation: Routes.overview,
        size: const Size(1280, 900),
      );
      await settle(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.f1);
      await settle(tester);
      expect(find.byKey(const Key('shortcuts-dialog')), findsNothing);
    });

    testWidgets('schmales Fenster hat keine Seitenleiste', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: Routes.overview);
      await settle(tester);
      expect(find.text('Abmelden'), findsNothing);
      expect(find.text('DE'), findsOneWidget);
    });
  });
}
