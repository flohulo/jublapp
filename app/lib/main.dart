import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'config.dart';
import 'i18n/i18n.dart';
import 'services/api_client.dart';
import 'services/auth_service.dart';
import 'services/einkauf_service.dart';
import 'services/error_reporter.dart';
import 'services/file_saver.dart';
import 'services/forms_service.dart';
import 'services/lager_service.dart';
import 'services/planung_service.dart';
import 'services/platform_services.dart';
import 'services/update_service.dart';
import 'services/vorlage_service.dart';
import 'services/weather_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  usePathUrlStrategy();

  final prefs = await SharedPreferences.getInstance();
  final i18n = await I18n.load(prefs: prefs);
  final reporter = ErrorReporter();

  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    reporter.reportUncaught(details.exception, details.stack);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    reporter.reportUncaught(error, stack);
    return true;
  };

  final navigatorKey = GlobalKey<NavigatorState>();
  final api = ApiClient(baseUrl: AppConfig.baseUrl);
  final auth = AuthService(api, prefs, reporter);
  final lager = LagerService(api);

  runApp(
    MultiProvider(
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
        weather: WeatherService(),
        update: UpdateService(prefs: prefs),
        opener: DefaultUrlOpener(navigatorKey: navigatorKey),
        photos: ImagePickerPhotoPicker(),
      ),
      child: JublaApp(navigatorKey: navigatorKey),
    ),
  );
}

/// Alle von den Screens benötigten Abhängigkeiten (in Tests ersetzbar).
List<SingleChildWidget> appProviders({
  required I18n i18n,
  required ApiClient api,
  required AuthService auth,
  required ErrorReporter reporter,
  required FormsService forms,
  required ConfigService config,
  required LagerService lager,
  required EinkaufService einkauf,
  required PlanungService planung,
  required WeatherService weather,
  required UpdateService update,
  required UrlOpener opener,
  required PhotoPicker photos,
  FileSaver fileSaver = const FileSaver(),
}) => [
  ChangeNotifierProvider<I18n>.value(value: i18n),
  Provider<ApiClient>.value(value: api),
  ChangeNotifierProvider<AuthService>.value(value: auth),
  Provider<ErrorReporter>.value(value: reporter),
  Provider<FormsService>.value(value: forms),
  Provider<ConfigService>.value(value: config),
  Provider<LagerService>.value(value: lager),
  Provider<EinkaufService>.value(value: einkauf),
  // Schubladen-Codes: nutzt die Admin-Anmeldung von [lager].
  Provider<VorlageService>.value(value: VorlageService(api, lager)),
  Provider<PlanungService>.value(value: planung),
  Provider<WeatherService>.value(value: weather),
  ChangeNotifierProvider<UpdateService>.value(value: update),
  Provider<UrlOpener>.value(value: opener),
  Provider<PhotoPicker>.value(value: photos),
  Provider<FileSaver>.value(value: fileSaver),
];
