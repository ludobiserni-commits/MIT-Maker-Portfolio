part of '../canvas_painter.dart';

extension PitturaTratti on CanvasPainter {
  void _disegnaAnteprimaGomma(Canvas canvas, Offset centro, double raggio) {
    canvas.drawCircle(
      centro,
      raggio,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.18)
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      centro,
      raggio,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  void _disegnaTrattoGomma(Canvas canvas, Stroke eraser) {
    final pts = eraser.punti;
    if (pts.isEmpty) return;
    final paint = Paint()
      ..blendMode = BlendMode.clear
      ..style = PaintingStyle.stroke
      ..strokeWidth = eraser.spessoreBase
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (pts.length == 1) {
      canvas.drawCircle(
        pts.first.posizione,
        eraser.spessoreBase * 0.5,
        Paint()
          ..blendMode = BlendMode.clear
          ..style = PaintingStyle.fill,
      );
      return;
    }
    final path = Path()..moveTo(pts.first.posizione.dx, pts.first.posizione.dy);
    for (int i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].posizione.dx, pts[i].posizione.dy);
    }
    canvas.drawPath(path, paint);
  }

  Rect? _boundsOfStrokes(List<Stroke> strokes) {
    double minX = double.infinity, minY = double.infinity;
    double maxX = -double.infinity, maxY = -double.infinity;
    for (final s in strokes) {
      final pad = s.spessoreBase + 8.0;
      for (final p in s.punti) {
        if (p.posizione.dx - pad < minX) minX = p.posizione.dx - pad;
        if (p.posizione.dy - pad < minY) minY = p.posizione.dy - pad;
        if (p.posizione.dx + pad > maxX) maxX = p.posizione.dx + pad;
        if (p.posizione.dy + pad > maxY) maxY = p.posizione.dy + pad;
      }
    }
    if (!minX.isFinite || !minY.isFinite) return null;
    return Rect.fromLTRB(minX, minY, maxX, maxY);
  }

  void _disegnaListaStrokesConGomma(
    Canvas canvas,
    List<Stroke> strokes, {
    Rect? layerBounds,
  }) {
    if (strokes.isEmpty) return;
    final hasEraser = strokes.any((s) => s.isEraser);

    if (!hasEraser) {
      final perId = <String, List<Stroke>>{};
      for (final stroke in strokes) {
        (perId[stroke.id] ??= <Stroke>[]).add(stroke);
      }
      for (final passHighlighter in const [true, false]) {
        for (final segmenti in perId.values) {
          final s = segmenti.first;
          if (s.evidenziatore != passHighlighter) continue;
          _disegnaGruppoTratti(
            canvas,
            segmenti.map((x) => x.punti).toList(),
            colore: s.colore,
            opacita: s.opacita,
            spessoreBase: s.spessoreBase,
            sensibilitaPressione: sensibilitaPressione,
            filled: s.filled,
            tipoPenna: s.evidenziatore ? TipoPenna.pennarello : s.tipoPenna,
          );
        }
      }
      return;
    }

    final bounds = layerBounds ?? _boundsOfStrokes(strokes);
    if (bounds == null) return;

    final hasHighlighter = strokes.any((s) => !s.isEraser && s.evidenziatore);
    if (hasHighlighter) {
      canvas.saveLayer(bounds, Paint());
      for (final s in strokes) {
        if (s.isEraser) {
          _disegnaTrattoGomma(canvas, s);
        } else if (s.evidenziatore) {
          _disegnaGruppoTratti(
            canvas,
            [s.punti],
            colore: s.colore,
            opacita: s.opacita,
            spessoreBase: s.spessoreBase,
            sensibilitaPressione: sensibilitaPressione,
            filled: s.filled,
            tipoPenna: TipoPenna.pennarello,
          );
        }
      }
      canvas.restore();
    }

    final hasPen = strokes.any((s) => !s.isEraser && !s.evidenziatore);
    if (hasPen) {
      canvas.saveLayer(bounds, Paint());
      for (final s in strokes) {
        if (s.isEraser && !s.evidenziatore) {
          _disegnaTrattoGomma(canvas, s);
        } else if (!s.isEraser && !s.evidenziatore) {
          _disegnaGruppoTratti(
            canvas,
            [s.punti],
            colore: s.colore,
            opacita: s.opacita,
            spessoreBase: s.spessoreBase,
            sensibilitaPressione: sensibilitaPressione,
            filled: s.filled,
            tipoPenna: s.tipoPenna,
          );
        }
      }
      canvas.restore();
    }
  }

  void _disegnaTratti(
    Canvas canvas,
    List<PuntoInk> puntiRaw, {
    Color colore = Colors.black,
    double opacita = 1.0,
    double spessoreBase = 2.0,
    double sensibilitaPressione = 1.5,
    bool filled = false,
    TipoPenna tipoPenna = TipoPenna.biro,
  }) => CanvasPainter.drawStrokePoints(
    canvas,
    puntiRaw,
    colore: colore,
    opacita: opacita,
    spessoreBase: spessoreBase,
    sensibilitaPressione: sensibilitaPressione,
    densitaMatita: densitaMatita,
    filled: filled,
    tipoPenna: tipoPenna,
  );
}
