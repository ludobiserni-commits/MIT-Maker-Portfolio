import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';

class ScreenCapture {
  ScreenCapture._();

  static final GlobalKey boundaryKey = GlobalKey();

  // cattura l'intera schermata corrente come immagine in memoria
  static Future<ui.Image?> captureFullScreen({double pixelRatio = 1.0}) async {
    try {
      final renderObject = boundaryKey.currentContext?.findRenderObject();
      if (renderObject is! RenderRepaintBoundary) return null;
      return await renderObject.toImage(pixelRatio: pixelRatio);
    } catch (_) {
      return null;
    }
  }

  static Color? colorAt(
    ui.Image image,
    ByteData byteData,
    Offset globalPosition, {
    double pixelRatio = 1.0,
  }) {
    final x = (globalPosition.dx * pixelRatio).round();
    final y = (globalPosition.dy * pixelRatio).round();
    if (x < 0 || y < 0 || x >= image.width || y >= image.height) return null;

    final bytes = byteData.buffer.asUint8List();
    final offset = (y * image.width + x) * 4;
    if (offset + 3 >= bytes.length) return null;

    final r = bytes[offset];
    final g = bytes[offset + 1];
    final b = bytes[offset + 2];
    final a = bytes[offset + 3];
    if (a == 0) return null;

    return Color.fromARGB(255, r, g, b);
  }
}
