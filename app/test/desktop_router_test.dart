import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jublapp/router.dart';

import 'helpers.dart';

const _wide = Size(1280, 900);

void main() {
  testWidgets('breit: Abmelden über die Seitenleiste wirft keinen Fehler', (
    tester,
  ) async {
    final env = TestEnv();
    await env.pumpApp(tester, initialLocation: Routes.links, size: _wide);
    await tester.tap(find.text('Abmelden').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('logout-confirm')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('breit: Formular per Navigator geöffnet zeigt die Seitenleiste', (
    tester,
  ) async {
    final env = TestEnv();
    await env.pumpApp(tester, initialLocation: Routes.spiele, size: _wide);
    await tester.tap(find.byKey(const Key('spiele-add')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('spiel-name')), findsOneWidget);
    expect(find.text('Abmelden'), findsOneWidget);
  });
}
