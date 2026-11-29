import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

@JS('document.createElement')
external _Anchor _createElement(String tag);

extension type _Anchor._(JSObject _) implements JSObject {
  external set href(String value);
  external set download(String value);
  external void click();
}

bool get saveSupported => true;

/// Löst im Browser einen Download aus (Link mit data-URL und download-Attribut).
Future<String> saveFile(String name, Uint8List bytes, String mimeType) async {
  final anchor = _createElement('a')
    ..href = 'data:$mimeType;base64,${base64Encode(bytes)}'
    ..download = name;
  anchor.click();
  return name;
}
