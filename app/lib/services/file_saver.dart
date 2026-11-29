// Datei (z. B. QR-Code als PNG) auf dem Gerät speichern.
// Web: Download im Browser. Windows: Ordner "Downloads". Android und andere:
// nicht unterstützt (die App zeigt dann einen Hinweis).
import 'dart:typed_data';

import 'file_saver_stub.dart'
    if (dart.library.js_interop) 'file_saver_web.dart'
    if (dart.library.io) 'file_saver_io.dart'
    as impl;

/// Speichert Dateien. In Tests ersetzbar.
class FileSaver {
  const FileSaver();

  /// Ob Speichern auf dieser Plattform geht.
  bool get supported => impl.saveSupported;

  /// Speichert [bytes] unter [name]. Gibt den Speicherort zurück (Windows)
  /// bzw. den Dateinamen (Web); wirft bei einem Fehler.
  Future<String> save(String name, Uint8List bytes, String mimeType) =>
      impl.saveFile(name, bytes, mimeType);
}
