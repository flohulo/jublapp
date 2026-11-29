import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// Erzeugt ein druckfertiges PNG: QR-Code mit weissem Rand und darunter die
/// Beschriftung (z. B. „Milch (2 l)“), damit man beim Aufkleben weiss, welcher
/// Code an welche Schublade gehört.
Future<Uint8List> qrPng(String data, String label) async {
  const qrSize = 600.0;
  const margin = 60.0;
  const labelHeight = 110.0;
  const width = qrSize + 2 * margin;
  const height = qrSize + 2 * margin + labelHeight;

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, width, height),
    Paint()..color = const Color(0xFFFFFFFF),
  );

  final painter = QrPainter(
    data: data,
    version: QrVersions.auto,
    gapless: true,
    errorCorrectionLevel: QrErrorCorrectLevel.M,
  );
  canvas.save();
  canvas.translate(margin, margin);
  painter.paint(canvas, const Size(qrSize, qrSize));
  canvas.restore();

  final text = TextPainter(
    text: TextSpan(
      text: label,
      style: const TextStyle(
        color: Color(0xFF000000),
        fontSize: 44,
        fontWeight: FontWeight.bold,
      ),
    ),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
    maxLines: 2,
    ellipsis: '…',
  )..layout(maxWidth: width - 2 * margin);
  text.paint(canvas, Offset((width - text.width) / 2, qrSize + margin + 20));

  final image = await recorder.endRecording().toImage(
    width.toInt(),
    height.toInt(),
  );
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return bytes!.buffer.asUint8List();
}

/// Dateiname für das PNG, z. B. `schublade-milch.png`.
String qrFileName(String artikel) {
  final slug = artikel
      .toLowerCase()
      .replaceAll('ä', 'ae')
      .replaceAll('ö', 'oe')
      .replaceAll('ü', 'ue')
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  return 'schublade-${slug.isEmpty ? 'code' : slug}.png';
}
