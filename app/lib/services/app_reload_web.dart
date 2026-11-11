import 'dart:js_interop';

@JS('location')
external _Location get _location;

extension type _Location._(JSObject _) implements JSObject {
  external void reload();
}

@JS('navigator.serviceWorker')
external _ServiceWorkerContainer? get _serviceWorker;

extension type _ServiceWorkerContainer._(JSObject _) implements JSObject {
  external JSPromise<JSArray<_ServiceWorkerRegistration>> getRegistrations();
}

extension type _ServiceWorkerRegistration._(JSObject _) implements JSObject {
  external JSPromise<JSBoolean> unregister();
}

/// Meldet den Service-Worker ab und lädt die Seite neu. Ohne das würde der
/// alte Worker beim ersten Neuladen noch die veraltete App aus dem Cache
/// liefern.
Future<void> reloadApp() async {
  try {
    final registrations = await _serviceWorker?.getRegistrations().toDart;
    for (final registration in registrations?.toDart ?? const []) {
      await registration.unregister().toDart;
    }
  } catch (_) {
    // Neuladen klappt auch ohne Abmelden des Workers.
  }
  _location.reload();
}
