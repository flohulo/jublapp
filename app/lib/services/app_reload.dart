// Lädt die Web-App neu (nach einem Update). Auf Android/Windows ohne Wirkung;
// dort öffnet das Update-Banner stattdessen die Release-Seite.
export 'app_reload_stub.dart' if (dart.library.js_interop) 'app_reload_web.dart';
