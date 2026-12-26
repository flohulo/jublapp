import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'config.dart';
import 'screens/einkauf_admin_screen.dart';
import 'screens/einkauf_screen.dart';
import 'screens/ereignis_screen.dart';
import 'screens/feedback_screen.dart';
import 'screens/gruppenstunde_screen.dart';
import 'screens/lager_admin_screen.dart';
import 'screens/lager_screen.dart';
import 'screens/links_screen.dart';
import 'screens/login_screen.dart';
import 'screens/overview_screen.dart';
import 'screens/praesident_screen.dart';
import 'screens/rapport_screen.dart';
import 'screens/planung_admin_screen.dart';
import 'screens/planung_screen.dart';
import 'screens/scan_screen.dart';
import 'screens/strike_screen.dart';
import 'screens/success_screen.dart';
import 'screens/weather_screen.dart';
import 'services/auth_service.dart';

/// Routen der App. Entsprechen den Seiten der früheren PWA.
class Routes {
  Routes._();

  static const login = '/';
  static const overview = '/uebersicht';
  static const groupHour = '/gruppenstunde';
  static const strike = '/strike';
  static const ereignis = '/ereignis';
  static const praesident = '/praesident';
  static const weather = '/wetter';
  static const rapport = '/rapport';
  static const planung = '/leiterplanung';
  static const planungAdmin = '/leiterplanung/verwalten';
  static const success = '/erfolg';
  static const links = '/links';
  static const lager = '/lager';
  static const lagerAdmin = '/lager/verwalten';
  static const einkauf = '/einkauf';
  static const einkaufAdmin = '/einkauf/verwalten';

  /// Query-Parameter mit der Nummer eines Schubladen-Codes (QR/NFC).
  static const vorlageParam = 'vorlage';

  /// Schubladen-Code ohne Anmeldung (öffentlich, siehe ScanScreen).
  static const scan = '/schublade';
  static const feedback = '/feedback';

  static const all = [
    login,
    overview,
    groupHour,
    strike,
    ereignis,
    praesident,
    weather,
    rapport,
    planung,
    planungAdmin,
    success,
    links,
    lager,
    lagerAdmin,
    einkauf,
    einkaufAdmin,
    scan,
    feedback,
  ];

  /// Query-Parameter mit der Seite, zu der nach dem Login zurückgekehrt wird.
  static const fromParam = 'from';

  /// Ziel nach dem Login: nur bekannte App-Seiten (mit ihren
  /// Query-Parametern, z. B. `/einkauf?vorlage=3`), sonst die Übersicht.
  static String returnTarget(String? from) {
    final uri = from == null ? null : Uri.tryParse(from);
    if (uri == null ||
        uri.hasScheme ||
        uri.hasAuthority ||
        uri.path == login ||
        !all.contains(uri.path)) {
      return overview;
    }
    return uri.hasQuery ? '${uri.path}?${uri.query}' : uri.path;
  }

  /// Alte PWA-Adressen (`/pages/ereignis`, `/pages/links.html`,
  /// `/index.html`, `/erfolg.html` …) auf die neuen Routen abbilden, damit
  /// Lesezeichen, installierte PWAs und Handbuch-Links weiter funktionieren.
  static String normalize(String path) {
    var p = path;
    if (p.startsWith('/pages/')) p = p.substring('/pages'.length);
    if (p.endsWith('.html')) p = p.substring(0, p.length - '.html'.length);
    if (p == '/index' || p.isEmpty) p = login;
    if (p.length > 1 && p.endsWith('/')) p = p.substring(0, p.length - 1);
    return all.contains(p) ? p : login;
  }
}

GoRouter createRouter(
  AuthService auth, {
  String? initialLocation,
  GlobalKey<NavigatorState>? navigatorKey,
}) {
  // Per push() geöffnete Seiten erscheinen auch in der Browser-Adresse
  // (Deep-Links, Zurück-Taste, Reload).
  GoRouter.optionURLReflectsImperativeAPIs = true;
  return GoRouter(
    navigatorKey: navigatorKey,
    initialLocation: initialLocation,
    refreshListenable: auth,
    redirect: (context, state) {
      final path = state.uri.path;
      final normalized = Routes.normalize(path);
      if (normalized != path) return normalized;
      if (path == Routes.login) {
        return auth.loggedIn
            ? Routes.returnTarget(state.uri.queryParameters[Routes.fromParam])
            : null;
      }
      final vorlage = state.uri.queryParameters[Routes.vorlageParam];
      if (path == Routes.scan) {
        // Angemeldet: der Code öffnet direkt die Einkaufsliste.
        return auth.loggedIn
            ? Uri(
                path: Routes.einkauf,
                queryParameters: {Routes.vorlageParam: ?vorlage},
              ).toString()
            : null;
      }
      if (!auth.loggedIn && path == Routes.einkauf && vorlage != null) {
        // Schubladen-Code ohne Anmeldung: die Scan-Seite prüft, ob der Code
        // das erlaubt, und schickt sonst zum PIN.
        return Uri(
          path: Routes.scan,
          queryParameters: {Routes.vorlageParam: vorlage},
        ).toString();
      }
      if (!auth.loggedIn) {
        // Gewünschte Seite merken, damit man nach dem Login dort landet.
        return Uri(
          path: Routes.login,
          queryParameters: {
            Routes.fromParam: state.uri.hasQuery
                ? '$path?${state.uri.query}'
                : path,
          },
        ).toString();
      }
      return null;
    },
    errorBuilder: (context, state) => const SizedBox.shrink(),
    routes: [
      GoRoute(path: Routes.login, builder: (_, _) => const LoginScreen()),
      GoRoute(path: Routes.overview, builder: (_, _) => const OverviewScreen()),
      GoRoute(
        path: Routes.groupHour,
        builder: (_, _) => const GruppenstundeScreen(),
      ),
      GoRoute(path: Routes.strike, builder: (_, _) => const StrikeScreen()),
      GoRoute(path: Routes.ereignis, builder: (_, _) => const EreignisScreen()),
      GoRoute(
        path: Routes.praesident,
        redirect: (_, _) => AppConfig.testFunctions ? null : Routes.groupHour,
        builder: (_, _) => const PraesidentdentScreen(),
      ),
      GoRoute(path: Routes.weather, builder: (_, _) => const WeatherScreen()),
      GoRoute(path: Routes.rapport, builder: (_, _) => const RapportScreen()),
      GoRoute(
        path: Routes.planung,
        redirect: (_, _) => AppConfig.testFunctions ? null : Routes.groupHour,
        builder: (_, _) => const PlanungScreen(),
      ),
      GoRoute(
        path: Routes.planungAdmin,
        redirect: (_, _) => AppConfig.testFunctions ? null : Routes.groupHour,
        builder: (_, _) => const PlanungAdminScreen(),
      ),
      GoRoute(path: Routes.success, builder: (_, _) => const SuccessScreen()),
      GoRoute(path: Routes.links, builder: (_, _) => const LinksScreen()),
      GoRoute(path: Routes.lager, builder: (_, _) => const LagerScreen()),
      GoRoute(
        path: Routes.lagerAdmin,
        builder: (_, _) => const LagerAdminScreen(),
      ),
      GoRoute(
        path: Routes.einkauf,
        builder: (_, state) => EinkaufScreen(
          vorlageId: int.tryParse(
            state.uri.queryParameters[Routes.vorlageParam] ?? '',
          ),
        ),
      ),
      GoRoute(
        path: Routes.scan,
        builder: (_, state) => ScanScreen(
          vorlageId: int.tryParse(
            state.uri.queryParameters[Routes.vorlageParam] ?? '',
          ),
        ),
      ),
      GoRoute(
        path: Routes.einkaufAdmin,
        builder: (_, _) => const EinkaufAdminScreen(),
      ),
      GoRoute(path: Routes.feedback, builder: (_, _) => const FeedbackScreen()),
    ],
  );
}
