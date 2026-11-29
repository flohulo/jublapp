import 'dart:io';
import 'dart:typed_data';

/// Nur unter Windows: dort gibt es einen festen Ordner "Downloads".
bool get saveSupported => Platform.isWindows;

Future<String> saveFile(String name, Uint8List bytes, String mimeType) async {
  final home = Platform.environment['USERPROFILE'];
  if (!Platform.isWindows || home == null || home.isEmpty) {
    throw UnsupportedError('Speichern wird hier nicht unterstützt.');
  }
  final dir = Directory('$home${Platform.pathSeparator}Downloads');
  if (!dir.existsSync()) dir.createSync(recursive: true);
  // Vorhandene Datei nicht überschreiben: name (2).png, name (3).png …
  final dot = name.lastIndexOf('.');
  final base = dot > 0 ? name.substring(0, dot) : name;
  final ext = dot > 0 ? name.substring(dot) : '';
  var file = File('${dir.path}${Platform.pathSeparator}$name');
  for (var i = 2; file.existsSync(); i++) {
    file = File('${dir.path}${Platform.pathSeparator}$base ($i)$ext');
  }
  await file.writeAsBytes(bytes, flush: true);
  return file.path;
}
