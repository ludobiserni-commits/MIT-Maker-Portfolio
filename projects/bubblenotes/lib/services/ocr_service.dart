import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import '../models/stroke.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

class OcrService {
  // dimensione massima dell'immagine per lato - oltre si rischia OOM
  static const double _maxPx = 1400.0;

  static Future<String?> riconosciStrokes({
    required List<Stroke> strokes,
    required Size bollaSize,
  }) async {
    if (strokes.isEmpty) return null;
    // bolla troppo piccola per produrre un'immagine utile
    if (bollaSize.width < 20 || bollaSize.height < 20) return null;

    TextRecognizer? recognizer;
    ui.Image? image;
    ui.Picture? picture;
    File? tempFile;

    try {
      final rawScale = _maxPx / bollaSize.longestSide;
      final scale = rawScale.clamp(1.0, 4.0);

      final w = (bollaSize.width * scale).clamp(1.0, _maxPx).roundToDouble();
      final h = (bollaSize.height * scale).clamp(1.0, _maxPx).roundToDouble();

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);

      // sfondo bianco - ML Kit lavora meglio su nero-su-bianco
      canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = Colors.white);

      for (final stroke in strokes) {
        if (stroke.punti.length < 2) continue;

        final path = Path();
        final pts = stroke.punti;
        path.moveTo(pts[0].posizione.dx * scale, pts[0].posizione.dy * scale);

        for (int i = 0; i < pts.length - 1; i++) {
          final p0 = pts[i == 0 ? 0 : i - 1].posizione;
          final p1 = pts[i].posizione;
          final p2 = pts[i + 1].posizione;
          final p3 = pts[i + 2 < pts.length ? i + 2 : i + 1].posizione;
          const t = 1.0 / 3.0;
          final cp1 = Offset(
            p1.dx + (p2.dx - p0.dx) * t,
            p1.dy + (p2.dy - p0.dy) * t,
          );
          final cp2 = Offset(
            p2.dx - (p3.dx - p1.dx) * t,
            p2.dy - (p3.dy - p1.dy) * t,
          );
          path.cubicTo(
            cp1.dx * scale,
            cp1.dy * scale,
            cp2.dx * scale,
            cp2.dy * scale,
            p2.dx * scale,
            p2.dy * scale,
          );
        }

        final sw = (stroke.spessoreBase * scale).clamp(2.0, 8.0);
        canvas.drawPath(
          path,
          Paint()
            ..color = Colors.black
            ..strokeWidth = sw
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
      }

      picture = recorder.endRecording();
      image = await picture.toImage(w.toInt(), h.toInt());

      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      // disponi subito l'immagine GPU per liberare memoria
      image.dispose();
      image = null;

      if (byteData == null) return null;

      final tempDir = await getTemporaryDirectory();
      tempFile = File('${tempDir.path}/ocr_${const Uuid().v4()}.png');
      await tempFile.writeAsBytes(byteData.buffer.asUint8List());

      final inputImage = InputImage.fromFile(tempFile);
      recognizer = TextRecognizer(script: TextRecognitionScript.latin);
      final result = await recognizer.processImage(inputImage);

      try {
        await tempFile.delete();
      } catch (_) {}

      final testo = result.text.trim();
      return testo.isEmpty ? null : testo;
    } catch (_) {
      return null;
    } finally {
      image?.dispose();
      picture?.dispose();
      try {
        await tempFile?.delete();
      } catch (_) {}
      try {
        await recognizer?.close();
      } catch (_) {}
    }
  }
}
