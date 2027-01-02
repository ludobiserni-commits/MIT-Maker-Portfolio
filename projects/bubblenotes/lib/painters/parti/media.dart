part of '../canvas_painter.dart';

extension PitturaMedia on CanvasPainter {
  void _disegnaCorona(Canvas canvas, Bolla bolla) {
    final c = Offset(bolla.posizione.dx + 12, bolla.posizione.dy - 12);
    final paint = Paint()
      ..color = const Color(0xFFFFC107)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;
    final path = Path()
      ..moveTo(c.dx - 8, c.dy - 4)
      ..lineTo(c.dx - 4, c.dy - 10)
      ..lineTo(c.dx, c.dy - 4)
      ..lineTo(c.dx + 4, c.dy - 10)
      ..lineTo(c.dx + 8, c.dy - 4);
    canvas.drawPath(path, paint);
  }

  void _disegnaGrana(Canvas canvas, Rect rect, double strength) {
    final dots = Paint()
      ..color = Colors.black.withValues(
        alpha: (0.10 * strength).clamp(0.0, 0.12),
      );
    final dots2 = Paint()
      ..color = Colors.white.withValues(
        alpha: (0.08 * strength).clamp(0.0, 0.10),
      );
    const step = 14.0;
    for (double x = rect.left; x < rect.right; x += step) {
      for (double y = rect.top; y < rect.bottom; y += step) {
        final v = (math.sin(x * 12.9898 + y * 78.233) * 43758.5453).abs();
        if (v % 1.0 < 0.5) {
          canvas.drawRect(Rect.fromLTWH(x, y, 1.2, 1.2), dots);
        } else {
          canvas.drawRect(Rect.fromLTWH(x, y, 1.2, 1.2), dots2);
        }
      }
    }
  }

  void _disegnaFormaMedia(Canvas canvas, MediaObject m) {
    final rect = Rect.fromLTWH(
      m.posizione.dx,
      m.posizione.dy,
      m.larghezza,
      m.altezza,
    );
    if (rect.isEmpty) return;
    final fillColor = m.fillColor ?? m.strokeColor.withValues(alpha: 0.18);
    final strokePaint = Paint()
      ..color = m.strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    switch (m.kind) {
      case MediaObjectKind.rect:
        final r = RRect.fromRectAndRadius(rect, const Radius.circular(8));
        if (m.filled) {
          canvas.drawRRect(r, Paint()..color = fillColor);
        }
        canvas.drawRRect(r, strokePaint);
        break;
      case MediaObjectKind.circle:
      case MediaObjectKind.oval:
        if (m.filled) {
          canvas.drawOval(rect, Paint()..color = fillColor);
        }
        canvas.drawOval(rect, strokePaint);
        break;
      case MediaObjectKind.line:
        final p0 = m.pathPoints.isNotEmpty
            ? rect.topLeft + m.pathPoints.first
            : rect.topLeft;
        final p1 = m.pathPoints.length > 1
            ? rect.topLeft + m.pathPoints[1]
            : rect.bottomRight;
        canvas.drawLine(p0, p1, strokePaint);
        break;
      case MediaObjectKind.curve:
        final pts = m.pathPoints.isNotEmpty
            ? m.pathPoints.map((p) => rect.topLeft + p).toList()
            : [rect.topLeft, rect.center, rect.bottomRight];
        final path = Path()..moveTo(pts.first.dx, pts.first.dy);
        for (int i = 1; i < pts.length; i++) {
          path.lineTo(pts[i].dx, pts[i].dy);
        }
        canvas.drawPath(path, strokePaint);
        break;
      case MediaObjectKind.polygon:
      case MediaObjectKind.polyline:
        if (m.pathPoints.length >= 2) {
          final pts = m.pathPoints.map((p) => rect.topLeft + p).toList();
          final path = Path()..moveTo(pts.first.dx, pts.first.dy);
          for (final p in pts.skip(1)) {
            path.lineTo(p.dx, p.dy);
          }
          if (m.kind == MediaObjectKind.polygon) path.close();
          if (m.kind == MediaObjectKind.polygon && m.filled) {
            canvas.drawPath(path, Paint()..color = fillColor);
          }
          canvas.drawPath(path, strokePaint);
        }
        break;
      case MediaObjectKind.image:
        break;
      case MediaObjectKind.testo:
        _disegnaCasellaTesto(canvas, m, rect);
        break;
      case MediaObjectKind.tabella:
        _disegnaTabella(canvas, m, rect);
        break;
    }
  }

  void _disegnaTabella(Canvas canvas, MediaObject m, Rect rect) {
    final righe = m.righeTabella.clamp(1, 100);
    final colonne = m.colonneTabella.clamp(1, 100);
    final bordoPaint = Paint()
      ..color = m.strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    if (m.filled) {
      canvas.drawRect(rect, Paint()..color = m.fillColor ?? Colors.white);
    }
    canvas.drawRect(rect, bordoPaint);

    final larghezzaCella = rect.width / colonne;
    final altezzaCella = rect.height / righe;

    for (var c = 1; c < colonne; c++) {
      final x = rect.left + c * larghezzaCella;
      canvas.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), bordoPaint);
    }
    for (var r = 1; r < righe; r++) {
      final y = rect.top + r * altezzaCella;
      canvas.drawLine(Offset(rect.left, y), Offset(rect.right, y), bordoPaint);
    }

    for (var r = 0; r < righe && r < m.celleTabella.length; r++) {
      for (var c = 0; c < colonne && c < m.celleTabella[r].length; c++) {
        final testoCella = m.celleTabella[r][c];
        if (testoCella.isEmpty) continue;
        final cellaRect = Rect.fromLTWH(
          rect.left + c * larghezzaCella,
          rect.top + r * altezzaCella,
          larghezzaCella,
          altezzaCella,
        );
        final tp = TextPainter(
          text: TextSpan(
            text: testoCella,
            style: TextStyle(color: m.coloreTesto, fontSize: m.fontSize * 0.7),
          ),
          textAlign: TextAlign.left,
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: math.max(1.0, cellaRect.width - 8));
        canvas.save();
        canvas.clipRect(cellaRect);
        tp.paint(canvas, cellaRect.topLeft + const Offset(4, 4));
        canvas.restore();
      }
    }
  }

  void _disegnaCasellaTesto(Canvas canvas, MediaObject m, Rect rect) {
    final inModifica = mediaInModificaTestoId == m.id;
    if (!modalitaStudio) {
      _disegnaRettangoloTratteggiato(
        canvas,
        rect,
        Paint()
          ..color = (inModifica ? const Color(0xFF1F6FEB) : Colors.black26)
          ..style = PaintingStyle.stroke
          ..strokeWidth = inModifica ? 1.2 : 0.8,
      );
    }
    if (inModifica) return;

    if (m.testo.isEmpty) {
      final tp = TextPainter(
        text: const TextSpan(
          text: 'Testo\u2026',
          style: TextStyle(color: Colors.black38, fontSize: 14),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: rect.width);
      tp.paint(canvas, rect.topLeft + const Offset(6, 6));
      return;
    }

    final tp = TextPainter(
      text: TextSpan(
        text: m.testoVisualizzato,
        style: TextStyle(
          color: m.coloreTesto,
          backgroundColor: m.coloreEvidenziazione,
          fontSize: m.fontSize,
          fontFamily: m.fontFamily,
          fontWeight: m.testoGrassetto ? FontWeight.bold : FontWeight.normal,
          fontStyle: m.testoCorsivo ? FontStyle.italic : FontStyle.normal,
          decoration: TextDecoration.combine([
            if (m.testoSottolineato) TextDecoration.underline,
            if (m.testoBarrato) TextDecoration.lineThrough,
          ]),
        ),
      ),
      textAlign: m.testoAllineamento,
      textDirection: TextDirection.ltr,
    )..layout(minWidth: rect.width, maxWidth: rect.width);

    final dy = m.testoAllineamento == TextAlign.center
        ? math.max(0.0, (rect.height - tp.height) / 2)
        : 0.0;

    if (testoSelezioneMediaId == m.id &&
        testoSelezioneStart != null &&
        testoSelezioneEnd != null &&
        testoSelezioneStart != testoSelezioneEnd) {
      final a = testoSelezioneStart!;
      final b = testoSelezioneEnd!;
      final start = math.min(a, b).clamp(0, m.testo.length);
      final end = math.max(a, b).clamp(0, m.testo.length);
      final boxes = tp.getBoxesForSelection(
        TextSelection(baseOffset: start, extentOffset: end),
      );
      final selPaint = Paint()
        ..color = const Color(0xFF1F6FEB).withValues(alpha: 0.28);
      for (final box in boxes) {
        canvas.drawRect(
          box.toRect().shift(rect.topLeft + Offset(0, dy)),
          selPaint,
        );
      }
    }

    tp.paint(canvas, rect.topLeft + Offset(0, dy));
  }

  void _disegnaAnteprimaCreazioneTesto(Canvas canvas) {
    final r = testoCreazionePreview;
    if (r == null || (r.width < 1 && r.height < 1)) return;
    canvas.drawRect(
      r,
      Paint()
        ..color = const Color(0xFF1F6FEB).withValues(alpha: 0.08)
        ..style = PaintingStyle.fill,
    );
    final paint = Paint()
      ..color = const Color(0xFF1F6FEB)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    _disegnaRettangoloTratteggiato(canvas, r, paint);
  }

  void _disegnaRettangoloTratteggiato(Canvas canvas, Rect r, Paint paint) {
    const dash = 6.0;
    const gap = 4.0;
    void tratteggiaSegmento(Offset a, Offset b) {
      final totale = (b - a).distance;
      if (totale == 0) return;
      final dir = (b - a) / totale;
      var d = 0.0;
      while (d < totale) {
        final start = a + dir * d;
        final end = a + dir * math.min(d + dash, totale);
        canvas.drawLine(start, end, paint);
        d += dash + gap;
      }
    }

    tratteggiaSegmento(r.topLeft, r.topRight);
    tratteggiaSegmento(r.topRight, r.bottomRight);
    tratteggiaSegmento(r.bottomRight, r.bottomLeft);
    tratteggiaSegmento(r.bottomLeft, r.topLeft);
  }

  void _disegnaSelezioneMedia(Canvas canvas) {
    if (modalitaStudio) return;
    if (mediaSelezionatoId == null) return;
    MediaObject? m;
    for (final mm in document.media) {
      if (mm.id == mediaSelezionatoId) {
        m = mm;
        break;
      }
    }
    if (m == null) return;
    if (m.id == excludedMediaId) return;

    final r = Rect.fromLTWH(
      m.posizione.dx,
      m.posizione.dy,
      m.larghezza,
      m.altezza,
    );

    canvas.save();
    if (m.rotationRadians != 0.0) {
      canvas.translate(r.center.dx, r.center.dy);
      canvas.rotate(m.rotationRadians);
      canvas.translate(-r.center.dx, -r.center.dy);
    }

    canvas.drawRect(
      r,
      Paint()
        ..color = const Color(0xFF1F6FEB)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    if (m.kind == MediaObjectKind.testo) {
      _disegnaHandle(
        canvas,
        r.topRight,
        CanvasPainter._coloreRidimensiona,
        icon: Icons.crop_square,
        raggio: 14.0,
      );
      _disegnaHandle(
        canvas,
        r.bottomLeft,
        CanvasPainter._coloreRidimensiona,
        icon: Icons.crop_square,
        raggio: 14.0,
      );
      canvas.restore();
      return;
    }

    List<Offset> handles;
    switch (m.kind) {
      case MediaObjectKind.line:
        final p0 = m.pathPoints.isNotEmpty
            ? r.topLeft + m.pathPoints.first
            : r.topLeft;
        final p1 = m.pathPoints.length > 1
            ? r.topLeft + m.pathPoints[1]
            : r.bottomRight;
        handles = [p0, Offset((p0.dx + p1.dx) / 2, (p0.dy + p1.dy) / 2), p1];
        break;
      case MediaObjectKind.curve:
        final pts = m.pathPoints.isNotEmpty
            ? m.pathPoints.map((p) => r.topLeft + p).toList()
            : [r.topLeft, r.center, r.bottomRight];
        handles = [pts.first, pts[pts.length ~/ 2], pts.last];
        break;
      case MediaObjectKind.polygon:
        handles = m.pathPoints.map((p) => r.topLeft + p).toList();
        break;
      case MediaObjectKind.polyline:
        handles = m.pathPoints.map((p) => r.topLeft + p).toList();
        break;
      default:
        if (m.kind == MediaObjectKind.image) {
          handles = [r.topRight, r.bottomLeft];
        } else {
          handles = [r.topLeft, r.topRight, r.bottomLeft, r.bottomRight];
        }
        break;
    }

    for (final h in handles) {
      final isMove =
          (m.kind != MediaObjectKind.image &&
          m.kind != MediaObjectKind.tabella &&
          h == r.center);
      _disegnaHandle(
        canvas,
        h,
        isMove
            ? CanvasPainter._coloreSposta
            : (m.inCropMode ? Colors.red : const Color(0xFFFF9800)),
        icon: isMove ? Icons.open_with : Icons.crop_square,
        raggio: isMove
            ? 18.0
            : (m.kind == MediaObjectKind.tabella)
            ? 18.0
            : 12.0,
      );
    }
    canvas.restore();
  }

  void _paintIsolatedMedia(Canvas canvas, String mediaId) {
    final media = document.media
        .where((item) => item.id == mediaId)
        .firstOrNull;
    if (media == null) return;
    final targetRect = Rect.fromLTWH(
      media.posizione.dx,
      media.posizione.dy,
      media.larghezza,
      media.altezza,
    );
    final visualRect = isolatedMediaRectProvider?.call() ?? targetRect;
    if (targetRect.isEmpty || visualRect.isEmpty) return;

    final parent = media.parentBubbleId == null
        ? null
        : bolle
              .where((bubble) => bubble.id == media.parentBubbleId)
              .firstOrNull;
    canvas.save();
    if (parent != null) {
      canvas.clipRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            parent.posizione.dx,
            parent.posizione.dy,
            parent.larghezza,
            parent.altezza,
          ),
          Radius.circular(stileBolla.raggioBordo),
        ),
      );
    }
    canvas.translate(visualRect.center.dx, visualRect.center.dy);
    canvas.rotate(media.rotationRadians);
    canvas.translate(-visualRect.center.dx, -visualRect.center.dy);
    canvas.translate(visualRect.left, visualRect.top);
    canvas.scale(
      visualRect.width / targetRect.width,
      visualRect.height / targetRect.height,
    );
    canvas.translate(-targetRect.left, -targetRect.top);
    final image = cachedImages[media.imagePath];
    if (image != null) {
      final crop = media.cropRect;
      if (crop != null && !crop.isEmpty && media.inCropMode) {
        final scaleX = targetRect.width / crop.width;
        final scaleY = targetRect.height / crop.height;
        final fullRect = Rect.fromLTWH(
          targetRect.left - crop.left * scaleX,
          targetRect.top - crop.top * scaleY,
          image.width * scaleX,
          image.height * scaleY,
        );
        canvas.drawImageRect(
          image,
          Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
          fullRect,
          Paint()
            ..filterQuality = FilterQuality.low
            ..colorFilter = ColorFilter.mode(
              Colors.white.withValues(alpha: 0.4),
              BlendMode.modulate,
            ),
        );
      }
      canvas.drawImageRect(
        image,
        crop != null && !crop.isEmpty
            ? crop
            : Rect.fromLTWH(
                0,
                0,
                image.width.toDouble(),
                image.height.toDouble(),
              ),
        targetRect,
        Paint()..filterQuality = FilterQuality.medium,
      );
      if (media.inCropMode) {
        final gridPaint = Paint()
          ..color = Colors.white70
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0;
        canvas.drawRect(
          targetRect,
          Paint()
            ..color = Colors.red
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5,
        );
        for (final factor in [1 / 3, 2 / 3]) {
          canvas.drawLine(
            Offset(targetRect.left + targetRect.width * factor, targetRect.top),
            Offset(
              targetRect.left + targetRect.width * factor,
              targetRect.bottom,
            ),
            gridPaint,
          );
          canvas.drawLine(
            Offset(
              targetRect.left,
              targetRect.top + targetRect.height * factor,
            ),
            Offset(
              targetRect.right,
              targetRect.top + targetRect.height * factor,
            ),
            gridPaint,
          );
        }
      }
      if (mediaSelezionatoId == media.id && !media.inCropMode) {
        canvas.drawRect(
          targetRect.inflate(2),
          Paint()
            ..color = const Color(0xFF1F6FEB).withValues(alpha: 0.72)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 7
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
        );
      }
    } else {
      _disegnaFormaMedia(canvas, media);
    }
    _disegnaSelezioneMedia(canvas);
    canvas.restore();
  }
}
