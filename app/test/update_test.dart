import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jublapp/config.dart';
import 'package:jublapp/services/update_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

UpdateService _service(
  http.Client client, {
  bool isWeb = false,
  SharedPreferences? prefs,
}) => UpdateService(
  client: client,
  prefs: prefs,
  currentVersion: '1.2.3',
  baseUrl: 'https://test.local',
  isWeb: isWeb,
);

http.Client _release(String tag, {int status = 200}) => MockClient((_) async {
  return http.Response('{"tag_name":"$tag"}', status);
});

void main() {
  group('Versionsvergleich', () {
    test('höhere Version ist neuer', () {
      expect(UpdateService.isNewer('1.2.4', '1.2.3'), isTrue);
      expect(UpdateService.isNewer('1.3.0', '1.2.9'), isTrue);
      expect(UpdateService.isNewer('2.0.0', '1.9.9'), isTrue);
      expect(UpdateService.isNewer('0.10.0', '0.9.0'), isTrue);
    });

    test('gleiche oder ältere Version ist nicht neuer', () {
      expect(UpdateService.isNewer('1.2.3', '1.2.3'), isFalse);
      expect(UpdateService.isNewer('1.2.2', '1.2.3'), isFalse);
      expect(UpdateService.isNewer('0.9.0', '0.10.0'), isFalse);
    });

    test('ungültige Versionen lösen kein Update aus', () {
      expect(UpdateService.isNewer('abc', '1.2.3'), isFalse);
      expect(UpdateService.isNewer('1.2.4', ''), isFalse);
    });
  });

  group('UpdateService', () {
    test('native: neueres GitHub-Release wird erkannt', () async {
      final service = _service(_release('jubla-reporting-v1.3.0'));
      await service.check();
      expect(service.available?.version, '1.3.0');
      expect(service.reloadsInPlace, isFalse);
    });

    test('native: gleiche Version zeigt nichts an', () async {
      final service = _service(_release('jubla-reporting-v1.2.3'));
      await service.check();
      expect(service.available, isNull);
    });

    test('checkNow meldet neu, aktuell und Fehler', () async {
      final neu = _service(_release('jubla-reporting-v1.3.0'));
      expect(await neu.checkNow(), UpdateCheckResult.available);
      expect(neu.available?.version, '1.3.0');

      final aktuell = _service(_release('jubla-reporting-v1.2.3'));
      expect(await aktuell.checkNow(), UpdateCheckResult.upToDate);
      expect(aktuell.available, isNull);

      final fehler = _service(_release('x', status: 403));
      expect(await fehler.checkNow(), UpdateCheckResult.failed);
      final offline = _service(
        MockClient((_) async => throw http.ClientException('offline')),
      );
      expect(await offline.checkNow(), UpdateCheckResult.failed);
    });

    test('Fehler und unlesbare Antworten bleiben stumm', () async {
      for (final client in [
        _release('x', status: 403),
        _release('kein-versionstag'),
        MockClient((_) async => throw http.ClientException('offline')),
        MockClient((_) async => http.Response('kein json', 200)),
      ]) {
        final service = _service(client);
        await service.check();
        expect(service.available, isNull);
      }
    });

    test('web: version.json wird mit Cache-Buster abgefragt', () async {
      Uri? requested;
      final service = _service(
        MockClient((request) async {
          requested = request.url;
          return http.Response('{"app_name":"jublapp","version":"1.4.0"}', 200);
        }),
        isWeb: true,
      );
      await service.check();
      expect(requested?.path, '/version.json');
      expect(requested?.queryParameters.containsKey('t'), isTrue);
      expect(service.available?.version, '1.4.0');
      expect(service.reloadsInPlace, isTrue);
    });

    test('geprüft wird nur einmal pro Start', () async {
      var calls = 0;
      final service = _service(
        MockClient((_) async {
          calls++;
          return http.Response('{"tag_name":"v1.3.0"}', 200);
        }),
      );
      await service.check();
      await service.check();
      expect(calls, 1);
    });

    test('"Später" gilt für diese Version, nicht für eine noch neuere', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final first = _service(_release('v1.3.0'), prefs: prefs);
      await first.check();
      await first.dismiss();
      expect(first.available, isNull);

      final sameVersion = _service(_release('v1.3.0'), prefs: prefs);
      await sameVersion.check();
      expect(sameVersion.available, isNull);

      final newer = _service(_release('v1.4.0'), prefs: prefs);
      await newer.check();
      expect(newer.available?.version, '1.4.0');
    });
  });

  test('nur die Download-Seiten öffnen im Browser des Geräts', () {
    bool inBrowser(String url) => AppConfig.opensInBrowser(Uri.parse(url));
    expect(inBrowser(AppConfig.latestReleaseUrl), isTrue);
    expect(inBrowser(AppConfig.changelogUrl), isTrue);
    expect(inBrowser(AppConfig.privacyUrl), isFalse);
    expect(inBrowser('https://github.com/flohulo'), isFalse);
  });

  group('Update-Banner', () {
    testWidgets('ohne Update kein Banner', (tester) async {
      await TestEnv().pumpApp(tester);
      expect(find.byKey(const Key('update-banner')), findsNothing);
    });

    testWidgets('Update: Banner mit Version, Download öffnet Release', (
      tester,
    ) async {
      final env = TestEnv(latestReleaseTag: 'jubla-reporting-v99.0.0');
      await env.pumpApp(tester);

      expect(find.byKey(const Key('update-banner')), findsOneWidget);
      expect(
        visibleTexts(tester),
        contains('Neue Version 99.0.0 verfügbar.'),
      );

      await tester.tap(find.byKey(const Key('update-apply')));
      await tester.pumpAndSettle();
      expect(env.opener.opened.map((u) => u.toString()), [
        AppConfig.latestReleaseUrl,
      ]);
    });

    testWidgets('"Später" blendet das Banner aus und merkt sich die Version', (
      tester,
    ) async {
      final env = TestEnv(latestReleaseTag: 'jubla-reporting-v99.0.0');
      await env.pumpApp(tester);

      await tester.tap(find.byKey(const Key('update-later')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('update-banner')), findsNothing);
      expect(env.prefs.getString('update_dismissed'), '99.0.0');
    });
  });
}
