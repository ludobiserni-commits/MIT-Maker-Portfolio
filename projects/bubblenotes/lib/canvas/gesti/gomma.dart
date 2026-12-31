part of '../canvas_gestures.dart';

extension Gomma on CanvasGestures {
  bool strokeCancellabile(Stroke s) =>
      state.strumentoAttivo != Strumento.gommaEvidenziatore || s.evidenziatore;

  double distanzaPuntoSegmento(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final ap = p - a;
    final l2 = ab.dx * ab.dx + ab.dy * ab.dy;
    if (l2 == 0) return (p - a).distance;
    final t = ((ap.dx * ab.dx + ap.dy * ab.dy) / l2).clamp(0.0, 1.0);
    return (p - (a + ab * t)).distance;
  }

  bool strokeVicinoAllaGomma(Stroke stroke, Offset pos) {
    final r = raggioGomma + stroke.spessoreBase / 2.0;
    if (stroke.punti.any((p) => (p.posizione - pos).distance <= r)) return true;
    for (var i = 0; i < stroke.punti.length - 1; i++) {
      if (distanzaPuntoSegmento(
            pos,
            stroke.punti[i].posizione,
            stroke.punti[i + 1].posizione,
          ) <=
          r) {
        return true;
      }
    }
    return false;
  }

  List<Stroke> cancellaDaListaStroke(List<Stroke> strokes, Offset pos) {
    final result = <Stroke>[];
    for (final s in strokes) {
      if (!strokeCancellabile(s)) {
        result.add(s);
        continue;
      }

      if (!state.gommaPerPunti) {
        if (!strokeVicinoAllaGomma(s, pos)) {
          result.add(s);
        }
        continue;
      }

      final r = raggioGomma + s.spessoreBase * 0.25;
      final r2 = r * r;
      final pts = s.punti;
      if (pts.length < 2) {
        if (pts.isNotEmpty &&
            (pts.first.posizione - pos).distanceSquared > r2) {
          result.add(s);
        }
        continue;
      }

      final segs = <List<PuntoInk>>[];
      List<PuntoInk> current = [];

      void finishCurrent() {
        if (current.length >= 2) segs.add(current);
        current = [];
      }

      for (int i = 0; i < pts.length - 1; i++) {
        final pa = pts[i];
        final pb = pts[i + 1];
        final a = pa.posizione;
        final b = pb.posizione;
        final d = b - a;
        final f = a - pos;

        final aCoef = d.dx * d.dx + d.dy * d.dy;
        final aIn = f.dx * f.dx + f.dy * f.dy <= r2;
        final bOff = b - pos;
        final bIn = bOff.dx * bOff.dx + bOff.dy * bOff.dy <= r2;

        if (aIn && bIn) {
          finishCurrent();
          continue;
        }

        if (aCoef < 1e-6) {
          if (!aIn) {
            if (current.isEmpty) current.add(pa);
          } else {
            finishCurrent();
          }
          continue;
        }

        final bCoef = 2 * (f.dx * d.dx + f.dy * d.dy);
        final cCoef = (f.dx * f.dx + f.dy * f.dy) - r2;
        final disc = bCoef * bCoef - 4 * aCoef * cCoef;

        if (disc <= 0) {
          // segment does not intersect circle
          if (current.isEmpty) current.add(pa);
          current.add(pb);
          continue;
        }

        final sqrtDisc = math.sqrt(disc);
        final t1 = (-bCoef - sqrtDisc) / (2 * aCoef);
        final t2 = (-bCoef + sqrtDisc) / (2 * aCoef);

        PuntoInk lerpPt(double t) => PuntoInk(
          Offset(a.dx + d.dx * t, a.dy + d.dy * t),
          pa.pressione + (pb.pressione - pa.pressione) * t,
        );

        if (!aIn && !bIn) {
          if (t1 > 0 && t2 < 1) {
            // segment passes straight through eraser circle
            if (current.isEmpty) current.add(pa);
            current.add(lerpPt(t1));
            finishCurrent();
            current.add(lerpPt(t2));
            current.add(pb);
          } else {
            if (current.isEmpty) current.add(pa);
            current.add(pb);
          }
        } else if (!aIn && bIn) {
          if (current.isEmpty) current.add(pa);
          if (t1 > 0 && t1 < 1) current.add(lerpPt(t1));
          finishCurrent();
        } else {
          finishCurrent();
          if (t2 > 0 && t2 < 1) current.add(lerpPt(t2));
          current.add(pb);
        }
      }
      finishCurrent();

      if (segs.length == 1 &&
          segs.first.length == pts.length &&
          segs.first.first.posizione == pts.first.posizione &&
          segs.first.last.posizione == pts.last.posizione) {
        result.add(s);
      } else {
        for (int k = 0; k < segs.length; k++) {
          result.add(
            Stroke(
              segs[k],
              colore: s.colore,
              opacita: s.opacita,
              spessoreBase: s.spessoreBase,
              evidenziatore: s.evidenziatore,
              filled: s.filled,
              tipoPenna: s.tipoPenna,
              id: segs.length == 1 ? s.id : '${s.id}_$k',
            ),
          );
        }
      }
    }
    return result;
  }

  void cancellaConGomma(Offset mondoPos) {
    if (state.document.formato != CanvasFormato.infinito) {
      if (!rectPagina(state.paginaAttiva).contains(mondoPos)) return;
    }
    // la nuova lista va calcolata prima, altrimenti si svuota quella passata
    final nuoviGlobali = cancellaDaListaStroke(
      List.from(state.strokeGlobali),
      mondoPos,
    );
    state.strokeGlobali
      ..clear()
      ..addAll(nuoviGlobali);
    final b = bollaContenente(mondoPos);
    if (b != null) {
      b.strokes = cancellaDaListaStroke(
        List.from(b.strokes),
        mondoPos - b.posizione,
      );
    }
  }

  void cancellaConnessioniVicino(Offset mondoPos) {
    if (state.document.formato != CanvasFormato.infinito) {
      if (!rectPagina(state.paginaAttiva).contains(mondoPos)) return;
    }
    final mappa = {for (final b in state.bolle) b.id: b};
    var cambiato = false;
    for (final b in state.bolle) {
      if (state.document.formato != CanvasFormato.infinito) {
        if (!rectPagina(state.paginaAttiva).contains(b.centro)) continue;
      }
      final prima = b.connessioni.length;
      b.connessioni.removeWhere((conn) {
        final f = mappa[conn.idDestinazione];
        return f != null &&
            distanzaPuntoSegmento(mondoPos, b.centro, f.centro) < 60.0;
      });
      if (b.connessioni.length != prima) cambiato = true;
    }
    if (cambiato) onChanged();
  }

  ({Bolla sorgente, Connessione conn})? connessioneToccata(Offset mondoPos) {
    final mappa = {for (final b in state.bolle) b.id: b};
    for (final b in state.bolle) {
      for (final conn in b.connessioni) {
        final f = mappa[conn.idDestinazione];
        if (f != null) {
          if (distanzaPuntoSegmento(mondoPos, b.centro, f.centro) < 60.0) {
            return (sorgente: b, conn: conn);
          }
        }
      }
    }
    return null;
  }

  void aggiornaGomma(Offset mondoPos) {
    state.posizioneGomma = mondoPos;
    state.strokeCorrente = [];
    state.bollaAttiva = null;
    if (!state.gommaPerPunti) {
      cancellaConGomma(mondoPos);
      return;
    }
    if (state.document.formato != CanvasFormato.infinito) {
      if (!rectPagina(state.paginaAttiva).contains(mondoPos)) return;
    }
    final isHighlighterOnly =
        state.strumentoAttivo == Strumento.gommaEvidenziatore;
    final diameter = raggioGomma * 2.0;

    // aggiungi punto alla maschera di cancellazione globale
    final hasGlobalTarget = state.strokeGlobali.any(
      (s) => !s.isEraser && (!isHighlighterOnly || s.evidenziatore),
    );
    if (hasGlobalTarget) {
      if (_activeGlobalEraser == null) {
        _activeGlobalEraser = Stroke(
          [PuntoInk(mondoPos, 1.0)],
          spessoreBase: diameter,
          evidenziatore: isHighlighterOnly,
          isEraser: true,
        );
        state.strokeGlobali.add(_activeGlobalEraser!);
      } else {
        final last = _activeGlobalEraser!.punti.last.posizione;
        if ((mondoPos - last).distance >= 1.5) {
          _activeGlobalEraser!.punti.add(PuntoInk(mondoPos, 1.0));
        }
      }
    }

    // aggiungi punto alla maschera di cancellazione della bolla sotto la gomma
    final b = bollaContenente(mondoPos);
    if (b != null) {
      final hasBubbleTarget = b.strokes.any(
        (s) => !s.isEraser && (!isHighlighterOnly || s.evidenziatore),
      );
      if (hasBubbleTarget) {
        final localPos = mondoPos - b.posizione;
        final existing = _activeBubbleErasers[b.id];
        if (existing == null) {
          final eraser = Stroke(
            [PuntoInk(localPos, 1.0)],
            spessoreBase: diameter,
            evidenziatore: isHighlighterOnly,
            isEraser: true,
          );
          _activeBubbleErasers[b.id] = eraser;
          b.strokes.add(eraser);
        } else {
          final last = existing.punti.last.posizione;
          if ((localPos - last).distance >= 1.5) {
            existing.punti.add(PuntoInk(localPos, 1.0));
          }
        }
      }
    }
  }
}
