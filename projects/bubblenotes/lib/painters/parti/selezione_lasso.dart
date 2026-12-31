part of '../canvas_painter.dart';

extension PitturaSelezione on CanvasPainter {
  void _disegnaLasso(Canvas canvas) {
    final path = Path();
    if (lassoPercorso.length == 2) {
      path.addRect(Rect.fromPoints(lassoPercorso[0], lassoPercorso[1]));
    } else {
      path.moveTo(lassoPercorso.first.dx, lassoPercorso.first.dy);
      for (final p in lassoPercorso.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      if (!lassoAttivo) path.close();
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF1F6FEB).withValues(alpha: 0.15)
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF1F6FEB)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..shader = null,
    );
  }

  void _disegnaSelezioneStroke(Canvas canvas, Stroke stroke) {
    if (stroke.punti.length < 2) return;
    final path = Path();
    path.moveTo(stroke.punti[0].posizione.dx, stroke.punti[0].posizione.dy);
    const double tensione = 1.0 / 3.0;
    for (int i = 0; i < stroke.punti.length - 1; i++) {
      final p0 = stroke.punti[i == 0 ? 0 : i - 1].posizione;
      final p1 = stroke.punti[i].posizione;
      final p2 = stroke.punti[i + 1].posizione;
      final p3 =
          stroke.punti[i + 2 < stroke.punti.length ? i + 2 : i + 1].posizione;
      final cp1 = Offset(
        p1.dx + (p2.dx - p0.dx) * tensione,
        p1.dy + (p2.dy - p0.dy) * tensione,
      );
      final cp2 = Offset(
        p2.dx - (p3.dx - p1.dx) * tensione,
        p2.dy - (p3.dy - p1.dy) * tensione,
      );
      path.cubicTo(cp1.dx, cp1.dy, cp2.dx, cp2.dy, p2.dx, p2.dy);
    }

    final glowColor = const Color(0xFF007AFF);
    final glowWidth =
        (stroke.spessoreBase + 6.0) * (lassoProntoAlDrag ? 1.25 : 1.0);

    canvas.drawPath(
      path,
      Paint()
        ..color = glowColor.withValues(alpha: lassoProntoAlDrag ? 0.22 : 0.16)
        ..strokeWidth = glowWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke
        ..maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          lassoProntoAlDrag ? 7.0 : 5.0,
        ),
    );
  }

  void _disegnaSelezioneStrokeInBolla(
    Canvas canvas,
    Bolla bolla,
    Stroke stroke,
  ) {
    if (stroke.punti.length < 2) return;
    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          bolla.posizione.dx,
          bolla.posizione.dy,
          bolla.larghezza,
          bolla.altezza,
        ),
        Radius.circular(stileBolla.raggioBordo),
      ),
    );
    canvas.translate(bolla.posizione.dx, bolla.posizione.dy);
    _disegnaSelezioneStroke(canvas, stroke);
    canvas.restore();
  }

  void _disegnaSelezioneBolla(Canvas canvas, Bolla bolla) {
    final extra = lassoProntoAlDrag ? 6.0 : 3.0;
    final area = Rect.fromLTWH(
      bolla.posizione.dx - extra,
      bolla.posizione.dy - extra,
      bolla.larghezza + extra * 2,
      bolla.altezza + extra * 2,
    );
    final rrect = RRect.fromRectAndRadius(area, const Radius.circular(22));

    const mainColor = Color(0xFF00C7BE);

    canvas.drawRRect(
      rrect,
      Paint()
        ..color = mainColor.withValues(alpha: lassoProntoAlDrag ? 0.65 : 0.48)
        ..style = PaintingStyle.stroke
        ..strokeWidth = lassoProntoAlDrag ? 14.0 : 10.0
        ..maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          lassoProntoAlDrag ? 16.0 : 12.0,
        ),
    );
  }
}
