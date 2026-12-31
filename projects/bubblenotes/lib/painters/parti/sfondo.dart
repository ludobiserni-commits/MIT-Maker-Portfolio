part of '../canvas_painter.dart';

extension PitturaSfondo on CanvasPainter {
  void _disegnaRighello(Canvas canvas) {
    final a = righelloPuntoA;
    final b = righelloPuntoB;
    if (a == null) return;
    const directColor = Color(0xFF167D8D);
    const xColor = Color(0xFF2878A5);
    const yColor = Color(0xFFB96845);
    final pointPaint = Paint()..color = directColor;
    if (b != null) {
      final delta = b - a;
      final projection = Offset(b.dx, a.dy);
      final scale = document.formato == CanvasFormato.infinito
          ? 1.0 / 40.0
          : 297.0 / NoteDocument.a4Size.longestSide;
      final unit = document.formato == CanvasFormato.infinito ? 'q' : 'mm';

      void drawArrow(
        Offset start,
        Offset end,
        Color color, {
        bool both = false,
      }) {
        final vector = end - start;
        if (vector.distance < 0.5) return;
        final linePaint = Paint()
          ..color = color
          ..strokeWidth = 1.8
          ..style = PaintingStyle.stroke;
        canvas.drawLine(start, end, linePaint);

        void head(Offset tip, Offset direction) {
          final angle = math.atan2(direction.dy, direction.dx);
          const length = 8.0;
          const spread = 0.48;
          final path = Path()
            ..moveTo(tip.dx, tip.dy)
            ..lineTo(
              tip.dx - length * math.cos(angle - spread),
              tip.dy - length * math.sin(angle - spread),
            )
            ..moveTo(tip.dx, tip.dy)
            ..lineTo(
              tip.dx - length * math.cos(angle + spread),
              tip.dy - length * math.sin(angle + spread),
            );
          canvas.drawPath(path, linePaint);
        }

        head(end, vector);
        if (both) head(start, -vector);
      }

      final placedBoxes = <Rect>[];

      void drawLabel(String label, Offset center, Color color) {
        final text = TextPainter(
          text: TextSpan(
            text: label,
            style: const TextStyle(
              color: Color(0xFF20272B),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final w = text.width + 12;
        final h = text.height + 8;
        var box = Rect.fromCenter(center: center, width: w, height: h);
        for (int attempt = 0; attempt < 16; attempt++) {
          final hit = placedBoxes.cast<Rect?>().firstWhere(
            (b) => b!.inflate(4).overlaps(box),
            orElse: () => null,
          );
          if (hit == null) break;
          final dx = box.center.dx - hit.center.dx;
          final dy = box.center.dy - hit.center.dy;
          if (dy.abs() >= dx.abs()) {
            final dir = dy >= 0 ? 1.0 : -1.0;
            box = box.shift(
              Offset(
                0,
                dir * (hit.height / 2 + h / 2 + 6 - dy.abs()).clamp(8.0, 40.0),
              ),
            );
          } else {
            final dir = dx >= 0 ? 1.0 : -1.0;
            box = box.shift(
              Offset(
                dir * (hit.width / 2 + w / 2 + 6 - dx.abs()).clamp(8.0, 60.0),
                0,
              ),
            );
          }
        }
        placedBoxes.add(box);
        canvas.drawRRect(
          RRect.fromRectAndRadius(box, const Radius.circular(4)),
          Paint()..color = Colors.white.withValues(alpha: 0.94),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(box, const Radius.circular(4)),
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1,
        );
        text.paint(canvas, Offset(box.left + 6, box.top + 4));
      }

      final directDistance = delta.distance * scale;
      drawArrow(a, b, directColor);
      final normal = delta.distance == 0
          ? const Offset(0, -18)
          : Offset(-delta.dy / delta.distance, delta.dx / delta.distance) * 18;
      drawLabel(
        'D ${directDistance.toStringAsFixed(1)} $unit',
        (a + b) / 2 + normal,
        directColor,
      );

      const offset = 20.0;
      final outsideY = a.dy - delta.dy.sign * offset;
      final outsideX = b.dx + delta.dx.sign * offset;
      if (delta.dx.abs() > 0.5) {
        final y = outsideY;
        final start = Offset(a.dx, y);
        final end = Offset(b.dx, y);
        canvas.drawLine(
          a,
          start,
          Paint()..color = xColor.withValues(alpha: 0.65),
        );
        canvas.drawLine(
          projection,
          end,
          Paint()..color = xColor.withValues(alpha: 0.65),
        );
        drawArrow(start, end, xColor, both: true);
      }
      if (delta.dy.abs() > 0.5) {
        final x = outsideX;
        final start = Offset(x, a.dy);
        final end = Offset(x, b.dy);
        canvas.drawLine(
          projection,
          start,
          Paint()..color = yColor.withValues(alpha: 0.65),
        );
        canvas.drawLine(
          b,
          end,
          Paint()..color = yColor.withValues(alpha: 0.65),
        );
        drawArrow(start, end, yColor, both: true);
      }
      drawLabel(
        'X ${(delta.dx.abs() * scale).toStringAsFixed(1)} $unit',
        Offset((a.dx + b.dx) / 2, outsideY - delta.dy.sign * 14),
        xColor,
      );
      drawLabel(
        'Y ${(delta.dy.abs() * scale).toStringAsFixed(1)} $unit',
        Offset(outsideX + delta.dx.sign * 24, (a.dy + b.dy) / 2),
        yColor,
      );
      canvas.drawCircle(a, 4, pointPaint);
      canvas.drawCircle(b, 4, pointPaint);
    } else {
      canvas.drawCircle(a, 5, pointPaint);
    }
  }

  void _disegnaGriglia(Canvas canvas, Size viewportSize) {
    if (document.sfondo == SfondoDocumento.bianco) return;

    final color = _getLuminanceContrast(
      Colors.black,
    ).withValues(alpha: formatoFinito ? 0.35 : 0.2);
    final pennelloFill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final pennelloStroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    const passo = 40.0;
    const raggioPunto = 1.5;

    void disegnaPattern(Rect bounds) {
      if (document.sfondo == SfondoDocumento.puntini) {
        final points = <Offset>[];
        for (double x = bounds.left; x <= bounds.right; x += passo) {
          for (double y = bounds.top; y <= bounds.bottom; y += passo) {
            points.add(Offset(x, y));
          }
        }
        if (points.isNotEmpty) {
          canvas.drawPoints(
            ui.PointMode.points,
            points,
            pennelloFill
              ..strokeWidth = raggioPunto * 2
              ..strokeCap = StrokeCap.round,
          );
        }
      } else if (document.sfondo == SfondoDocumento.quadretti) {
        for (double x = bounds.left; x <= bounds.right; x += passo) {
          canvas.drawLine(
            Offset(x, bounds.top),
            Offset(x, bounds.bottom),
            pennelloStroke,
          );
        }
        for (double y = bounds.top; y <= bounds.bottom; y += passo) {
          canvas.drawLine(
            Offset(bounds.left, y),
            Offset(bounds.right, y),
            pennelloStroke,
          );
        }
      } else if (document.sfondo == SfondoDocumento.righe) {
        for (double y = bounds.top; y <= bounds.bottom; y += passo) {
          canvas.drawLine(
            Offset(bounds.left, y),
            Offset(bounds.right, y),
            pennelloStroke,
          );
        }
      }
    }

    if (formatoFinito) {
      final baseSize = document.pageSize;
      final gap = NoteDocument.gapPagine;
      for (final p in document.pagine) {
        final bounds = Rect.fromLTWH(
          p.dx * (baseSize.width + gap),
          p.dy * (baseSize.height + gap),
          baseSize.width,
          baseSize.height,
        );
        disegnaPattern(bounds);

        canvas.drawRect(
          bounds,
          Paint()
            ..color = Colors.grey.withValues(alpha: 0.3)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0,
        );
      }
      return;
    }

    final inversa = Matrix4.inverted(transform);
    final topLeft = MatrixUtils.transformPoint(inversa, Offset.zero);
    final bottomRight = MatrixUtils.transformPoint(
      inversa,
      Offset(viewportSize.width, viewportSize.height),
    );

    final startX = (topLeft.dx / passo).floor() * passo;
    final endX = (bottomRight.dx / passo).ceil() * passo;
    final startY = (topLeft.dy / passo).floor() * passo;
    final endY = (bottomRight.dy / passo).ceil() * passo;

    disegnaPattern(Rect.fromLTRB(startX, startY, endX, endY));
  }

  void _disegnaSfondiMedia(
    Canvas canvas, {
    bool includeBackgrounds = true,
    bool includeObjects = true,
    String? onlyMediaId,
  }) {
    if (includeBackgrounds &&
        document.backgroundPdfPath != null &&
        cachedPdfPages.isNotEmpty) {
      final baseSize = document.pageSize;
      final gap = NoteDocument.gapPagine;

      for (int i = 0; i < document.pagine.length; i++) {
        final p = document.pagine[i];
        final pageNum = i + 1;
        if (cachedPdfPages.containsKey(pageNum)) {
          final img = cachedPdfPages[pageNum]!;
          final targetRect = Rect.fromLTWH(
            p.dx * (baseSize.width + gap),
            p.dy * (baseSize.height + gap),
            baseSize.width,
            baseSize.height,
          );
          paintImage(
            canvas: canvas,
            rect: targetRect,
            image: img,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
          );
        }
      }
    }

    if (includeBackgrounds &&
        document.backgroundImagePath != null &&
        cachedImages.containsKey(document.backgroundImagePath)) {
      final img = cachedImages[document.backgroundImagePath]!;
      final baseSize = document.pageSize;
      final gap = NoteDocument.gapPagine;
      final src =
          document.backgroundImageCrop ??
          Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble());
      for (final p in document.pagine) {
        final rect = Rect.fromLTWH(
          p.dx * (baseSize.width + gap),
          p.dy * (baseSize.height + gap),
          baseSize.width,
          baseSize.height,
        );
        canvas.drawImageRect(
          img,
          src,
          rect,
          Paint()..filterQuality = FilterQuality.high,
        );
        if (document.backgroundImageGrain > 0) {
          _disegnaGrana(canvas, rect, document.backgroundImageGrain);
        }
      }
    }

    if (!includeObjects) return;
    final bubbleIds = {for (final bubble in bolle) bubble.id};
    for (final m in document.media) {
      if (onlyMediaId != null && m.id != onlyMediaId) continue;
      if (m.id == excludedMediaId) continue;
      if (excludedBubbleId != null && m.parentBubbleId == excludedBubbleId) {
        continue;
      }
      if (bubbleIds.contains(m.parentBubbleId)) continue;
      canvas.save();
      if (m.rotationRadians != 0.0) {
        final center = Offset(
          m.posizione.dx + m.larghezza / 2,
          m.posizione.dy + m.altezza / 2,
        );
        canvas.translate(center.dx, center.dy);
        canvas.rotate(m.rotationRadians);
        canvas.translate(-center.dx, -center.dy);
      }
      if (m.imagePath.isNotEmpty && cachedImages.containsKey(m.imagePath)) {
        final img = cachedImages[m.imagePath]!;
        final rect = Rect.fromLTWH(
          m.posizione.dx,
          m.posizione.dy,
          m.larghezza,
          m.altezza,
        );
        if (m.cropRect != null && !m.cropRect!.isEmpty) {
          if (m.inCropMode) {
            final scaleX = rect.width / m.cropRect!.width;
            final scaleY = rect.height / m.cropRect!.height;
            final fullRect = Rect.fromLTWH(
              rect.left - m.cropRect!.left * scaleX,
              rect.top - m.cropRect!.top * scaleY,
              img.width * scaleX,
              img.height * scaleY,
            );
            canvas.drawImageRect(
              img,
              Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
              fullRect,
              Paint()
                ..filterQuality = FilterQuality.high
                ..colorFilter = ColorFilter.mode(
                  Colors.white.withValues(alpha: 0.4),
                  BlendMode.modulate,
                ),
            );
          }

          canvas.drawImageRect(
            img,
            m.cropRect!,
            rect,
            Paint()..filterQuality = FilterQuality.high,
          );

          if (m.inCropMode) {
            canvas.drawRect(
              rect,
              Paint()
                ..color = Colors.red
                ..style = PaintingStyle.stroke
                ..strokeWidth = 2.5,
            );
            final gridPaint = Paint()
              ..color = Colors.white70
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.0;
            canvas.drawLine(
              Offset(rect.left + rect.width / 3, rect.top),
              Offset(rect.left + rect.width / 3, rect.bottom),
              gridPaint,
            );
            canvas.drawLine(
              Offset(rect.left + rect.width * 2 / 3, rect.top),
              Offset(rect.left + rect.width * 2 / 3, rect.bottom),
              gridPaint,
            );
            canvas.drawLine(
              Offset(rect.left, rect.top + rect.height / 3),
              Offset(rect.right, rect.top + rect.height / 3),
              gridPaint,
            );
            canvas.drawLine(
              Offset(rect.left, rect.top + rect.height * 2 / 3),
              Offset(rect.right, rect.top + rect.height * 2 / 3),
              gridPaint,
            );
          }
        } else {
          paintImage(
            canvas: canvas,
            rect: rect,
            image: img,
            fit: BoxFit.fill,
            filterQuality: FilterQuality.high,
          );
        }
        if (m.grain > 0) {
          _disegnaGrana(
            canvas,
            m.cropRect != null && !m.cropRect!.isEmpty
                ? m.cropRect!.shift(m.posizione)
                : rect,
            m.grain,
          );
        }
      } else {
        _disegnaFormaMedia(canvas, m);
      }
      canvas.restore();
    }
  }
}
