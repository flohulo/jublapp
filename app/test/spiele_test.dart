import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jublapp/services/spiele_service.dart';

import 'helpers.dart';

void main() {
  final spiele = [for (final s in sampleSpiele) Spiel.fromJson(s)];
  List<String> names(SpielFilter f) => [
    for (final s in f.apply(spiele)) s.name,
  ];

  group('SpielFilter', () {
    test('ohne Filter passen alle Spiele', () {
      expect(names(const SpielFilter()), ['Sitzball', 'Fahnenklau', 'Werwolf']);
    });

    test('Textsuche in Name, Beschreibung und Material', () {
      expect(names(const SpielFilter(query: 'sitz')), ['Sitzball']);
      expect(names(const SpielFilter(query: 'KREIS')), ['Werwolf']);
      expect(names(const SpielFilter(query: 'fahnen')), ['Fahnenklau']);
    });

    test('Ort: «beides» passt zu drinnen und draussen', () {
      expect(names(const SpielFilter(ort: SpielOrt.drinnen)), [
        'Sitzball',
        'Werwolf',
      ]);
      expect(names(const SpielFilter(ort: SpielOrt.draussen)), [
        'Fahnenklau',
        'Werwolf',
      ]);
    });

    test('Kinder, Alter und Dauer; fehlende Angaben schliessen nicht aus', () {
      expect(names(const SpielFilter(kinder: 8)), ['Sitzball', 'Werwolf']);
      expect(names(const SpielFilter(alter: 9)), ['Sitzball', 'Fahnenklau']);
      expect(names(const SpielFilter(maxDauer: 30)), ['Sitzball', 'Werwolf']);
      expect(names(const SpielFilter(kategorie: 'Kreisspiel')), ['Werwolf']);
    });

    test('cleared behält die Suche, isActive erkennt Filter', () {
      const f = SpielFilter(query: 'x', kinder: 3);
      expect(f.isActive, isTrue);
      expect(f.cleared().isActive, isFalse);
      expect(f.cleared().query, 'x');
      expect(f.copyWith(kinder: () => null).isActive, isFalse);
    });
  });

  group('Spiele-Seite', () {
    testWidgets('Übersicht öffnet die Spiele, Suche und Filter grenzen ein', (
      tester,
    ) async {
      final env = TestEnv();
      await env.pumpApp(tester);
      await tester.tap(find.text('Spiele'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('spiel-2')), findsOneWidget);
      expect(find.text('3 Spiele'), findsOneWidget);
      // Alphabetisch sortiert.
      final first = tester.getTopLeft(find.text('Fahnenklau')).dy;
      expect(first, lessThan(tester.getTopLeft(find.text('Sitzball')).dy));

      await tester.enterText(find.byKey(const Key('spiele-search')), 'werwolf');
      await tester.pumpAndSettle();
      expect(find.text('1 Spiel'), findsOneWidget);
      expect(find.byKey(const Key('spiel-4')), findsOneWidget);

      await tester.enterText(find.byKey(const Key('spiele-search')), 'xyz');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('spiele-empty')), findsOneWidget);

      await tester.enterText(find.byKey(const Key('spiele-search')), '');
      await tester.tap(find.byKey(const Key('spiele-filter-toggle')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('spiele-ort-draussen')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('spiel-2')), findsNothing);
      expect(find.byKey(const Key('spiel-3')), findsOneWidget);

      await tester.tap(find.byKey(const Key('spiele-filter-reset')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('spiel-2')), findsOneWidget);

      for (final text in visibleTexts(tester)) {
        expect(rawKeyPattern.hasMatch(text), isFalse, reason: text);
      }
    });

    testWidgets(
      'Tipp auf ein Spiel öffnet die Karten, Wischen zeigt das nächste',
      (tester) async {
        final env = TestEnv();
        await env.pumpApp(tester, initialLocation: '/spiele');
        await tester.tap(find.byKey(const Key('spiel-3')));
        await tester.pumpAndSettle();

        expect(find.text('1 von 3'), findsOneWidget);
        expect(find.text('Zwei Teams, zwei Fahnen.'), findsOneWidget);
        expect(find.text('2 Fahnen'), findsOneWidget);
        expect(find.text('ab 10 Kindern'), findsOneWidget);

        await tester.drag(
          find.byKey(const Key('spiele-pageview')),
          const Offset(-250, 0),
        );
        await tester.pumpAndSettle();
        expect(find.text('2 von 3'), findsOneWidget);
        expect(find.text('Sitzball'), findsOneWidget);
        expect(find.text('8 bis 16 Jahre'), findsOneWidget);

        await tester.tap(find.byKey(const Key('spiele-next')));
        await tester.pumpAndSettle();
        expect(find.text('3 von 3'), findsOneWidget);

        await tester.tap(find.byTooltip('Zurück zur Spieleliste'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('spiele-search')), findsOneWidget);

        await tester.tap(find.byKey(const Key('spiele-shuffle')));
        await tester.pumpAndSettle();
        expect(find.text('1 von 3'), findsOneWidget);
      },
    );

    testWidgets('Fehler beim Laden zeigt Fehlercode und erneuten Versuch', (
      tester,
    ) async {
      final env = TestEnv(spieleFails: true);
      await env.pumpApp(tester, initialLocation: '/spiele');
      expect(find.text('Fehlercode: SheetFehler'), findsOneWidget);
      env.spieleFails = false;
      await tester.tap(find.byKey(const Key('spiele-retry')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('spiel-2')), findsOneWidget);
    });

    testWidgets('ohne Spiele erscheint ein Hinweis', (tester) async {
      final env = TestEnv(spiele: []);
      await env.pumpApp(tester, initialLocation: '/spiele');
      expect(find.byKey(const Key('spiele-none')), findsOneWidget);
    });

    testWidgets('neues Spiel anlegen: Pflichtfeld, Speichern, Liste lädt neu', (
      tester,
    ) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/spiele');
      await tester.ensureVisible(find.byKey(const Key('spiele-add')));
      await tester.tap(find.byKey(const Key('spiele-add')));
      await tester.pumpAndSettle();
      expect(find.text('JUBL(A)PP\nSpiel hinzufügen'), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('spiel-save')));
      await tester.tap(find.byKey(const Key('spiel-save')));
      await tester.pumpAndSettle();
      expect(find.text('Bitte gib einen Namen ein.'), findsOneWidget);
      expect(
        env.where('/api/spiele').where((r) => r.method == 'POST'),
        isEmpty,
      );

      await tester.enterText(
        find.byKey(const Key('spiel-name')),
        'Schoggispiel',
      );
      await tester.enterText(find.byKey(const Key('spiel-kinder-min')), '12');
      await tester.enterText(find.byKey(const Key('spiel-kinder-max')), '4');
      await tester.ensureVisible(find.byKey(const Key('spiel-save')));
      await tester.tap(find.byKey(const Key('spiel-save')));
      await tester.pumpAndSettle();
      expect(
        find.text('Der erste Wert darf nicht grösser sein als der zweite.'),
        findsOneWidget,
      );

      await tester.enterText(find.byKey(const Key('spiel-kinder-max')), '');
      await tester.ensureVisible(find.byKey(const Key('spiel-ort-drinnen')));
      await tester.tap(find.byKey(const Key('spiel-ort-drinnen')));
      await tester.enterText(find.byKey(const Key('spiel-dauer')), '15');
      await tester.enterText(
        find.byKey(const Key('spiel-beschreibung')),
        'Würfeln, dann Schokolade essen.',
      );
      await tester.ensureVisible(find.byKey(const Key('spiel-save')));
      await tester.tap(find.byKey(const Key('spiel-save')));
      await tester.pumpAndSettle();

      final post = env
          .where('/api/spiele')
          .lastWhere((r) => r.method == 'POST');
      expect(post.json['name'], 'Schoggispiel');
      expect(post.json['kinderMin'], 12);
      expect(post.json['kinderMax'], isNull);
      expect(post.json['ort'], 'drinnen');
      expect(post.json['dauer'], 15);
      expect(find.text('Spiel gespeichert.'), findsOneWidget);
      expect(find.text('Schoggispiel'), findsOneWidget);
      expect(find.text('4 Spiele'), findsOneWidget);
    });

    testWidgets('Spiel in der Karte bearbeiten', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/spiele');
      await tester.tap(find.byKey(const Key('spiel-2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('spiel-edit-2')));
      await tester.pumpAndSettle();

      expect(find.text('JUBL(A)PP\nSpiel bearbeiten'), findsOneWidget);
      final name = tester.widget<TextField>(
        find.byKey(const Key('spiel-name')),
      );
      expect(name.controller!.text, 'Sitzball');

      await tester.enterText(
        find.byKey(const Key('spiel-name')),
        'Sitzball XL',
      );
      await tester.tap(find.byKey(const Key('spiel-save-header')));
      await tester.pumpAndSettle();

      final put = env.where('/api/spiele').lastWhere((r) => r.method == 'PUT');
      expect(put.url.queryParameters['id'], '2');
      expect(put.json['originalName'], 'Sitzball');
      expect(put.json['name'], 'Sitzball XL');
      expect(put.json['material'], '1 Softball');
      // Zurück in der Liste mit dem geänderten Namen.
      expect(find.byKey(const Key('spiele-search')), findsOneWidget);
      expect(find.text('Sitzball XL'), findsOneWidget);
    });

    testWidgets('Konflikt beim Bearbeiten zeigt einen Hinweis', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester, initialLocation: '/spiele');
      await tester.tap(find.byKey(const Key('spiel-2')));
      await tester.pumpAndSettle();
      // Jemand hat das Spiel im Sheet umbenannt.
      env.spiele.first['name'] = 'Anders';
      await tester.tap(find.byKey(const Key('spiel-edit-2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('spiel-save-header')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('spiel-error')), findsOneWidget);
      expect(find.byKey(const Key('spiel-name')), findsOneWidget);

      for (final text in visibleTexts(tester)) {
        expect(rawKeyPattern.hasMatch(text), isFalse, reason: text);
      }
    });
  });
}
