import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

class CropPainter extends CustomPainter {
  final ui.Image image;
  final double zoom;
  final double focusX;
  final double focusY;

  const CropPainter({
    required this.image,
    required this.zoom,
    required this.focusX,
    required this.focusY,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = image.width.toDouble();
    final h = image.height.toDouble();
    final cropSize = (w < h ? w : h) / zoom;
    final left = ((w - cropSize) * focusX).clamp(0.0, w - cropSize);
    final top = ((h - cropSize) * focusY).clamp(0.0, h - cropSize);
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(left, top, cropSize, cropSize),
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..filterQuality = FilterQuality.high,
    );
  }

  @override
  bool shouldRepaint(CropPainter old) =>
      old.image != image ||
      old.zoom != zoom ||
      old.focusX != focusX ||
      old.focusY != focusY;
}
