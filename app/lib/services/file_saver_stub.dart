import 'dart:typed_data';

bool get saveSupported => false;

Future<String> saveFile(String name, Uint8List bytes, String mimeType) =>
    throw UnsupportedError('Speichern wird hier nicht unterstützt.');
