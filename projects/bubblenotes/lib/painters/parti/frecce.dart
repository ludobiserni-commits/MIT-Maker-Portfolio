part of '../canvas_painter.dart';

extension PitturaFrecce on CanvasPainter {
  void _disegnaConnessioni(
    Canvas canvas, {
    String? onlyBubbleId,
    String? excludedBubbleId,
    String? movingBubbleId,
    Offset movingBubbleOffset = Offset.zero,
  }) {
    final mappa = {for (final b in bolle) b.id: b};

    final exitCounts = <String, Map<LatoBolla, int>>{};
    final exitIndices = <String, Map<LatoBolla, int>>{};

    for (final b in bolle) {
      exitCounts[b.id] = {for (final l in LatoBolla.values) l: 0};
      exitIndices[b.id] = {for (final l in LatoBolla.values) l: 0};
    }

    for (final b in bolle) {
      for (final conn in b.connessioni) {
        final target = mappa[conn.idDestinazione];
        if (target != null) {
          final lp = b.latoVerso(target.centro);
          exitCounts[b.id]![lp] = exitCounts[b.id]![lp]! + 1;
          final la = target.latoVerso(b.centro);
          exitCounts[target.id]![la] = exitCounts[target.id]![la]! + 1;
        }
      }
    }

    for (final bolla in bolle) {
      final depthBolla = _profonditaBolla(bolla);
      if (depthBolla > profonditaVisibile && !bolla.sempreVisibile) continue;

      for (final conn in bolla.connessioni) {
        final figlia = mappa[conn.idDestinazione];
        if (figlia != null) {
          if (onlyBubbleId != null &&
              bolla.id != onlyBubbleId &&
              figlia.id != onlyBubbleId) {
            continue;
          }
          if (excludedBubbleId != null &&
              (bolla.id == excludedBubbleId || figlia.id == excludedBubbleId)) {
            continue;
          }
          final depthFiglia = _profonditaBolla(figlia);
          if (depthFiglia > profonditaVisibile && !figlia.sempreVisibile) {
            continue;
          }

          final lp = bolla.latoVerso(figlia.centro);
          final la = figlia.latoVerso(bolla.centro);

          final outIdx = exitIndices[bolla.id]![lp]!;
          final outTotal = exitCounts[bolla.id]![lp]!;
          exitIndices[bolla.id]![lp] = outIdx + 1;

          final inIdx = exitIndices[figlia.id]![la]!;
          final inTotal = exitCounts[figlia.id]![la]!;
          exitIndices[figlia.id]![la] = inIdx + 1;

          var startPt = conn.spilloPartenzaIndex != null
              ? bolla.puntoConnessione(
                  lp,
                  spilloIndex: conn.spilloPartenzaIndex,
                )
              : _puntoSpaziato(bolla, lp, outIdx, outTotal);
          var endPt = conn.spilloArrivoIndex != null
              ? figlia.puntoConnessione(la, spilloIndex: conn.spilloArrivoIndex)
              : _puntoSpaziato(figlia, la, inIdx, inTotal);
          if (bolla.id == movingBubbleId) startPt += movingBubbleOffset;
          if (figlia.id == movingBubbleId) endPt += movingBubbleOffset;

          _disegnaFreccia(
            canvas,
            startPt,
            endPt,
            latoPartenza: lp,
            latoArrivo: la,
            tipo: conn.tipo,
            laneOffset: outTotal > 1
                ? (outIdx - (outTotal - 1) / 2) * 12.0
                : 0.0,
          );
        }
      }
    }
  }

  Offset _puntoSpaziato(Bolla b, LatoBolla lato, int idx, int total) {
    if (total <= 1) return b.puntoConnessione(lato);
    final factor = (idx + 1) / (total + 1);
    switch (lato) {
      case LatoBolla.sopra:
        return Offset(b.posizione.dx + b.larghezza * factor, b.posizione.dy);
      case LatoBolla.basso:
        return Offset(
          b.posizione.dx + b.larghezza * factor,
          b.posizione.dy + b.altezza,
        );
      case LatoBolla.sinistro:
        return Offset(b.posizione.dx, b.posizione.dy + b.altezza * factor);
      case LatoBolla.destro:
        return Offset(
          b.posizione.dx + b.larghezza,
          b.posizione.dy + b.altezza * factor,
        );
    }
  }

  void _disegnaFrecciaParallela(
    Canvas canvas,
    List<ui.PathMetric> metrics,
    Paint pennello,
    Paint pennelloOmbra,
    Color colore,
  ) {
    const shaftOffset = 4.5;
    const step = 5.0;

    void drawOffsetShaft(double sign) {
      final offsetPath = Path();
      for (final metric in metrics) {
        double d = 0;
        bool moved = false;
        while (d <= metric.length) {
          final tan = metric.getTangentForOffset(math.min(d, metric.length));
          if (tan == null) break;
          final dist = tan.vector.distance;
          if (dist < 0.001) {
            d += step;
            continue;
          }

          double currentOffset = shaftOffset;
          if (metric == metrics.last) {
            final distToEnd = metric.length - d;
            if (distToEnd < 20.0) {
              currentOffset = shaftOffset * (distToEnd / 20.0);
            }
          }

          final nx = -tan.vector.dy / dist * currentOffset * sign;
          final ny = tan.vector.dx / dist * currentOffset * sign;
          final p = Offset(tan.position.dx + nx, tan.position.dy + ny);
          if (!moved) {
            offsetPath.moveTo(p.dx, p.dy);
            moved = true;
          } else {
            offsetPath.lineTo(p.dx, p.dy);
          }
          d += step;
        }
      }
      canvas.drawPath(offsetPath, pennelloOmbra);
      canvas.drawPath(offsetPath, pennello);
    }

    drawOffsetShaft(1);
    drawOffsetShaft(-1);

    final last = metrics.last;
    final endTan = last.getTangentForOffset(last.length);
    if (endTan == null) return;
    final end = endTan.position;
    final dir = endTan.vector;
    final dist = dir.distance;
    if (dist < 0.001) return;
    final ux = dir.dx / dist;
    final uy = dir.dy / dist;
    final angolo = math.atan2(dir.dy, dir.dx);
    const lunghezzaPunta = 14.0;
    const aperturaPunta = 0.42;
    final puntaBase = Offset(end.dx - ux * 2.0, end.dy - uy * 2.0);
    final p1 = Offset(
      puntaBase.dx - lunghezzaPunta * math.cos(angolo - aperturaPunta),
      puntaBase.dy - lunghezzaPunta * math.sin(angolo - aperturaPunta),
    );
    final p2 = Offset(
      puntaBase.dx - lunghezzaPunta * math.cos(angolo + aperturaPunta),
      puntaBase.dy - lunghezzaPunta * math.sin(angolo + aperturaPunta),
    );
    final headPaint = Paint()
      ..color = colore
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(puntaBase.dx, puntaBase.dy)
        ..lineTo(p1.dx, p1.dy)
        ..moveTo(puntaBase.dx, puntaBase.dy)
        ..lineTo(p2.dx, p2.dy),
      pennelloOmbra,
    );
    canvas.drawPath(
      Path()
        ..moveTo(puntaBase.dx, puntaBase.dy)
        ..lineTo(p1.dx, p1.dy)
        ..moveTo(puntaBase.dx, puntaBase.dy)
        ..lineTo(p2.dx, p2.dy),
      headPaint,
    );
  }

  void _disegnaFreccia(
    Canvas canvas,
    Offset da,
    Offset a, {
    required LatoBolla latoPartenza,
    required LatoBolla latoArrivo,
    Color colore = const Color(0xFF4A90D9),
    TipoFreccia tipo = TipoFreccia.freccia,
    double laneOffset = 0.0,
  }) {
    final dxFull = a.dx - da.dx;
    final dyFull = a.dy - da.dy;
    final distFull = math.sqrt(dxFull * dxFull + dyFull * dyFull);
    if (distFull < 1.0) return;

    final backoff = stileBolla.spessoreBordo / 2 + 1.0;
    final aScostata = Offset(
      a.dx - (dxFull / distFull) * backoff,
      a.dy - (dyFull / distFull) * backoff,
    );
    final daScostata = Offset(
      da.dx + (dxFull / distFull) * backoff,
      da.dy + (dyFull / distFull) * backoff,
    );

    final pennelloOmbra = Paint()
      ..color = Colors.black.withValues(alpha: 0.1)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final pennello = Paint()
      ..color = colore
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final pathCurve = Path()..moveTo(daScostata.dx, daScostata.dy);

    if (tema == PacchettoGrafico.ortogonale ||
        tema == PacchettoGrafico.minimalista) {
      if (latoPartenza == LatoBolla.destro ||
          latoPartenza == LatoBolla.sinistro) {
        final midX = (daScostata.dx + aScostata.dx) / 2 + laneOffset;
        pathCurve.lineTo(midX, daScostata.dy);
        pathCurve.lineTo(midX, aScostata.dy);
      } else {
        final midY = (daScostata.dy + aScostata.dy) / 2 + laneOffset;
        pathCurve.lineTo(daScostata.dx, midY);
        pathCurve.lineTo(aScostata.dx, midY);
      }
      pathCurve.lineTo(aScostata.dx, aScostata.dy);
    } else {
      final dx = aScostata.dx - daScostata.dx;
      final dy = aScostata.dy - daScostata.dy;
      final distanza = math.sqrt(dx * dx + dy * dy);

      final curveMult = 0.3;
      final controlPointOffset = math.max(20.0, distanza * curveMult);

      Offset cp1 = daScostata;
      if (latoPartenza == LatoBolla.destro) {
        cp1 = Offset(daScostata.dx + controlPointOffset, daScostata.dy);
      } else if (latoPartenza == LatoBolla.sinistro) {
        cp1 = Offset(daScostata.dx - controlPointOffset, daScostata.dy);
      } else if (latoPartenza == LatoBolla.sopra) {
        cp1 = Offset(daScostata.dx, daScostata.dy - controlPointOffset);
      } else if (latoPartenza == LatoBolla.basso) {
        cp1 = Offset(daScostata.dx, daScostata.dy + controlPointOffset);
      }

      Offset cp2 = aScostata;
      if (latoArrivo == LatoBolla.destro) {
        cp2 = Offset(aScostata.dx + controlPointOffset, aScostata.dy);
      } else if (latoArrivo == LatoBolla.sinistro) {
        cp2 = Offset(aScostata.dx - controlPointOffset, aScostata.dy);
      } else if (latoArrivo == LatoBolla.sopra) {
        cp2 = Offset(aScostata.dx, aScostata.dy - controlPointOffset);
      } else if (latoArrivo == LatoBolla.basso) {
        cp2 = Offset(aScostata.dx, aScostata.dy + controlPointOffset);
      }

      pathCurve.cubicTo(
        cp1.dx,
        cp1.dy,
        cp2.dx,
        cp2.dy,
        aScostata.dx,
        aScostata.dy,
      );
    }

    final metrics = pathCurve.computeMetrics().toList();
    if (metrics.isEmpty) return;

    if (tipo == TipoFreccia.zigrinata ||
        tipo == TipoFreccia.tratteggiataLarga) {
      final dashLen = tipo == TipoFreccia.tratteggiataLarga ? 20.0 : 10.0;
      final gapLen = tipo == TipoFreccia.tratteggiataLarga ? 15.0 : 10.0;
      for (final metric in metrics) {
        var d = 0.0;
        while (d < metric.length) {
          final pathDash = metric.extractPath(
            d,
            math.min(d + dashLen, metric.length),
          );
          canvas.drawPath(pathDash, pennelloOmbra);
          canvas.drawPath(pathDash, pennello);
          d += dashLen + gapLen;
        }
      }
    } else if (tipo == TipoFreccia.parallela) {
      _disegnaFrecciaParallela(
        canvas,
        metrics,
        pennello,
        pennelloOmbra,
        colore,
      );
      return;
    } else {
      canvas.drawPath(pathCurve, pennelloOmbra);
      canvas.drawPath(pathCurve, pennello);
    }

    void disegnaPunta(Offset pos, Offset dir) {
      final angolo = math.atan2(dir.dy, dir.dx);
      const lunghezzaPunta = 14.0;
      const aperturaPunta = 0.4;

      final p1 = Offset(
        pos.dx - lunghezzaPunta * math.cos(angolo - aperturaPunta),
        pos.dy - lunghezzaPunta * math.sin(angolo - aperturaPunta),
      );
      final p2 = Offset(
        pos.dx - lunghezzaPunta * math.cos(angolo + aperturaPunta),
        pos.dy - lunghezzaPunta * math.sin(angolo + aperturaPunta),
      );

      Path pathPunta = Path();
      if (tipo == TipoFreccia.frecciaPiena) {
        pathPunta
          ..moveTo(pos.dx, pos.dy)
          ..lineTo(p1.dx, p1.dy)
          ..lineTo(p2.dx, p2.dy)
          ..close();
        canvas.drawPath(pathPunta, pennelloOmbra);
        canvas.drawPath(
          pathPunta,
          Paint()
            ..color = colore
            ..style = PaintingStyle.fill,
        );
      } else if (tipo == TipoFreccia.puntaTonda) {
        canvas.drawCircle(pos, 6.0, pennelloOmbra);
        canvas.drawCircle(
          pos,
          6.0,
          Paint()
            ..color = colore
            ..style = PaintingStyle.fill,
        );
      } else if (tipo == TipoFreccia.diamante) {
        final p3 = Offset(
          pos.dx - (lunghezzaPunta * 1.5) * math.cos(angolo),
          pos.dy - (lunghezzaPunta * 1.5) * math.sin(angolo),
        );
        pathPunta
          ..moveTo(pos.dx, pos.dy)
          ..lineTo(p1.dx, p1.dy)
          ..lineTo(p3.dx, p3.dy)
          ..lineTo(p2.dx, p2.dy)
          ..close();
        canvas.drawPath(pathPunta, pennelloOmbra);
        canvas.drawPath(
          pathPunta,
          Paint()
            ..color = colore
            ..style = PaintingStyle.fill,
        );
      } else {
        pathPunta
          ..moveTo(pos.dx, pos.dy)
          ..lineTo(p1.dx, p1.dy)
          ..moveTo(pos.dx, pos.dy)
          ..lineTo(p2.dx, p2.dy);
        canvas.drawPath(pathPunta, pennelloOmbra);
        canvas.drawPath(pathPunta, pennello);
      }
    }

    final forward =
        tipo == TipoFreccia.freccia ||
        tipo == TipoFreccia.doppiaFreccia ||
        tipo == TipoFreccia.frecciaPiena ||
        tipo == TipoFreccia.puntaTonda ||
        tipo == TipoFreccia.diamante ||
        tipo == TipoFreccia.zigrinata ||
        tipo == TipoFreccia.tratteggiataLarga;

    final backward =
        tipo == TipoFreccia.inversa ||
        tipo == TipoFreccia.doppiaInversa ||
        tipo == TipoFreccia.doppiaFreccia;

    if (forward) {
      final last = metrics.last;
      final tangent = last.getTangentForOffset(
        math.max(0.0, last.length - 1.0),
      );
      if (tangent != null) {
        disegnaPunta(
          last.getTangentForOffset(last.length)?.position ?? tangent.position,
          tangent.vector,
        );
      }
    }

    if (backward) {
      final first = metrics.first;
      final tangent = first.getTangentForOffset(math.min(first.length, 1.0));
      if (tangent != null) {
        disegnaPunta(
          first.getTangentForOffset(0)?.position ?? tangent.position,
          -tangent.vector,
        );
      }
    }
  }
}
