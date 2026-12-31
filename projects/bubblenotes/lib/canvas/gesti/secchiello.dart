part of '../canvas_gestures.dart';

extension Secchiello on CanvasGestures {
  Color? _sampleColorAt(Offset mondoPos) {
    // media object sotto il tocco
    final media = mediaContenente(mondoPos);
    if (media != null) {
      if (media.filled && media.fillColor != null) return media.fillColor;
      return media.strokeColor;
    }

    final scale = state.transformation.value.getMaxScaleOnAxis();
    final raggio = (28.0 / scale).clamp(14.0, 200.0);
    final cercaEvidenziatore = state.strumentoAttivo == Strumento.evidenziatore;

    double distStroke(Stroke s, Offset origine) {
      double minD = double.infinity;
      for (var i = 0; i < s.punti.length; i++) {
        final d = (s.punti[i].posizione - origine).distance;
        if (d < minD) minD = d;
        if (i < s.punti.length - 1) {
          final d2 = distanzaPuntoSegmento(
            origine,
            s.punti[i].posizione,
            s.punti[i + 1].posizione,
          );
          if (d2 < minD) minD = d2;
        }
      }
      return minD;
    }

    Color? vicino(List<Stroke> tratti, Offset p) {
      Stroke? best;
      var bestD = double.infinity;
      void cerca(bool soloTipo) {
        for (final s in tratti.reversed) {
          if (soloTipo && s.evidenziatore != cercaEvidenziatore) continue;
          final d = distStroke(s, p);
          if (d < bestD) {
            bestD = d;
            best = s;
          }
        }
      }

      cerca(true);
      if (best == null) cerca(false);
      return bestD < raggio ? best?.colore : null;
    }

    // prima la bolla sotto il dito, poi il foglio
    final bolla = bollaContenente(mondoPos);
    if (bolla != null) {
      final c = vicino(bolla.strokes, mondoPos - bolla.posizione);
      if (c != null) return c;
    }
    return vicino(state.strokeGlobali, mondoPos);
  }

  Future<void> _applyPipetteSample(Offset globalPos, Offset worldPos) async {
    Color? color;
    final image = await ScreenCapture.captureFullScreen(pixelRatio: 1.0);
    if (image != null) {
      try {
        final renderObject = ScreenCapture.boundaryKey.currentContext
            ?.findRenderObject();
        final samplePos = renderObject is RenderBox
            ? renderObject.globalToLocal(globalPos)
            : globalPos;
        final bytes = await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        if (bytes != null) {
          color = ScreenCapture.colorAt(image, bytes, samplePos);
        }
      } finally {
        image.dispose();
      }
    }
    if (_disposed) return;
    color ??= _sampleColorAt(worldPos);
    if (color != null) {
      switch (state.pipetteTarget) {
        case PipetteTarget.pennaColore:
          state.coloreCorrente = color;
        case PipetteTarget.evidenziatoreColore:
          state.coloreEvidenziatore = color;
        case PipetteTarget.sfondoBolla:
          final target = state.bollaPipetteTarget ?? bollaContenente(worldPos);
          if (target != null) target.coloreSfondo = color;
      }
    }
    state.bollaPipetteTarget = null;
    onChanged();
  }

  void _riempiSecchiello(Offset mondoPos) {
    final fill = state.coloreSecchiello;
    final bolla = bollaContenente(mondoPos);

    if (bolla == null && !state.secchielloFuoriBolle) {
      return;
    }

    final listaStrokes = bolla != null ? bolla.strokes : state.strokeGlobali;
    final puntoLocale = bolla != null ? (mondoPos - bolla.posizione) : mondoPos;

    final contorno = _floodFillContorno(listaStrokes, puntoLocale);
    if (contorno != null && contorno.length >= 3) {
      listaStrokes.insert(
        0,
        Stroke(
          contorno.map((pt) => PuntoInk(pt, 0.5)).toList(),
          colore: fill,
          opacita: 1.0,
          spessoreBase: 1.0,
          filled: true,
        ),
      );
      return;
    }

    for (final s in listaStrokes.reversed) {
      if (s.filled || s.evidenziatore || s.punti.length < 3) continue;
      final path = Path()
        ..moveTo(s.punti.first.posizione.dx, s.punti.first.posizione.dy);
      for (final p in s.punti.skip(1)) {
        path.lineTo(p.posizione.dx, p.posizione.dy);
      }
      path.close();
      if (path.contains(puntoLocale)) {
        listaStrokes.insert(
          0,
          Stroke(
            List<PuntoInk>.from(s.punti),
            colore: fill,
            opacita: 1.0,
            spessoreBase: 1.0,
            filled: true,
          ),
        );
        return;
      }
    }

    // colora lo sfondo della bolla SOLO se non ci sono tratti vicini
    if (bolla != null) {
      final haTrattiVicini = listaStrokes.any((s) {
        if (s.filled) return false;
        return s.punti.any((p) => (p.posizione - puntoLocale).distance < 70.0);
      });
      if (!haTrattiVicini) {
        bolla.coloreSfondo = fill;
      }
    }
  }

  List<Offset>? _floodFillContorno(List<Stroke> strokes, Offset p) {
    const double half = 1200.0;
    const double cell = 1.0;
    const int n = 2400;
    final origin = p - const Offset(half, half);
    final window = Rect.fromLTWH(origin.dx, origin.dy, half * 2, half * 2);

    final segs = <(Offset, Offset, double)>[];
    double maxHalf = 1.0;
    for (final s in strokes) {
      if (s.filled || s.evidenziatore || s.punti.length < 2) continue;
      final hw = (s.spessoreBase / 2.0).clamp(0.5, 8.0);
      for (int i = 0; i < s.punti.length - 1; i++) {
        final a = s.punti[i].posizione;
        final b = s.punti[i + 1].posizione;
        if (!Rect.fromPoints(a, b).inflate(hw + 12).overlaps(window)) continue;
        segs.add((a, b, hw));
        if (hw > maxHalf) maxHalf = hw;
      }
    }
    if (segs.isEmpty) return null;

    final diskCache = <int, List<int>>{};
    List<int> disk(int r) => diskCache.putIfAbsent(r, () {
      final out = <int>[];
      for (int dy = -r; dy <= r; dy++) {
        for (int dx = -r; dx <= r; dx++) {
          if (dx * dx + dy * dy <= r * r) {
            out
              ..add(dx)
              ..add(dy);
          }
        }
      }
      return out;
    });

    for (final gap in const [2.5, 7.0]) {
      final blocked = Uint8List(n * n);

      for (final seg in segs) {
        final rc = ((seg.$3 + gap) / cell).ceil();
        final d = disk(rc);
        final len = (seg.$2 - seg.$1).distance;
        final steps = math.max(1, (len / (cell * 0.5)).ceil());
        for (int k = 0; k <= steps; k++) {
          final t = k / steps;
          final pt = seg.$1 + (seg.$2 - seg.$1) * t;
          final cx = ((pt.dx - origin.dx) / cell).floor();
          final cy = ((pt.dy - origin.dy) / cell).floor();
          if (cx < -rc || cy < -rc || cx > n + rc || cy > n + rc) continue;
          for (int j = 0; j < d.length; j += 2) {
            final x = cx + d[j];
            final y = cy + d[j + 1];
            if (x >= 0 && y >= 0 && x < n && y < n) blocked[y * n + x] = 1;
          }
        }
      }

      int sx = n ~/ 2;
      int sy = n ~/ 2;
      if (blocked[sy * n + sx] == 1) {
        bool trovata = false;
        for (int r = 1; r <= 6 && !trovata; r++) {
          for (int dy = -r; dy <= r && !trovata; dy++) {
            for (int dx = -r; dx <= r && !trovata; dx++) {
              final x = sx + dx;
              final y = sy + dy;
              if (blocked[y * n + x] == 0) {
                sx = x;
                sy = y;
                trovata = true;
              }
            }
          }
        }
        if (!trovata) continue;
      }

      final visited = Uint8List(n * n);
      final queue = Int32List(n * n);
      int head = 0;
      int tail = 0;
      queue[tail++] = sy * n + sx;
      visited[sy * n + sx] = 1;
      bool aperta = false;
      while (head < tail) {
        final idx = queue[head++];
        final x = idx % n;
        final y = idx ~/ n;
        if (x == 0 || y == 0 || x == n - 1 || y == n - 1) {
          aperta = true;
          break;
        }
        final vicini = [idx - 1, idx + 1, idx - n, idx + n];
        for (final v in vicini) {
          if (visited[v] == 0 && blocked[v] == 0) {
            visited[v] = 1;
            queue[tail++] = v;
          }
        }
      }
      if (aperta) continue;

      // ridilata la regione per tornare fino alla linea centrale dei tratti
      final dr = ((gap + maxHalf) / cell).ceil();
      final dd = disk(dr);
      final mask = Uint8List.fromList(visited);
      for (int y = 0; y < n; y++) {
        for (int x = 0; x < n; x++) {
          if (visited[y * n + x] == 0) continue;
          final bordo =
              x == 0 ||
              x == n - 1 ||
              y == 0 ||
              y == n - 1 ||
              visited[y * n + x - 1] == 0 ||
              visited[y * n + x + 1] == 0 ||
              visited[(y - 1) * n + x] == 0 ||
              visited[(y + 1) * n + x] == 0;
          if (!bordo) continue;
          for (int j = 0; j < dd.length; j += 2) {
            final xx = x + dd[j];
            final yy = y + dd[j + 1];
            if (xx >= 0 && yy >= 0 && xx < n && yy < n) mask[yy * n + xx] = 1;
          }
        }
      }

      // traccia il lato libero del bordo dilatato
      final bordoVisibile = Uint8List(n * n);
      for (int y = 0; y < n; y++) {
        for (int x = 0; x < n; x++) {
          final idx = y * n + x;
          if (mask[idx] == 0) continue;
          if (x == 0 ||
              x == n - 1 ||
              y == 0 ||
              y == n - 1 ||
              mask[idx - 1] == 0 ||
              mask[idx + 1] == 0 ||
              mask[idx - n] == 0 ||
              mask[idx + n] == 0) {
            bordoVisibile[idx] = 1;
          }
        }
      }
      final pts = _tracciaContorno(bordoVisibile, n)
          .map((c) => origin + Offset((c.dx + 0.5) * cell, (c.dy + 0.5) * cell))
          .toList();
      if (pts.length < 3) continue;
      return _semplificaRdp(pts, 1.2);
    }
    return null;
  }

  // tracciamento del contorno esterno di una maschera
  List<Offset> _tracciaContorno(Uint8List m, int n) {
    int startX = -1;
    int startY = -1;
    for (int y = 0; y < n && startX < 0; y++) {
      for (int x = 0; x < n; x++) {
        if (m[y * n + x] == 1) {
          startX = x;
          startY = y;
          break;
        }
      }
    }
    if (startX < 0) return const [];

    const dxs = [-1, -1, 0, 1, 1, 1, 0, -1];
    const dys = [0, -1, -1, -1, 0, 1, 1, 1];
    bool set(int x, int y) =>
        x >= 0 && y >= 0 && x < n && y < n && m[y * n + x] == 1;

    final out = <Offset>[Offset(startX.toDouble(), startY.toDouble())];
    int cx = startX;
    int cy = startY;
    int b = 0; // direzione del pixel di background da cui "arriviamo"
    int? secondX;
    int? secondY;

    for (int iter = 0; iter < n * n * 2; iter++) {
      int found = -1;
      for (int k = 1; k <= 8; k++) {
        final d = (b + k) % 8;
        if (set(cx + dxs[d], cy + dys[d])) {
          found = d;
          break;
        }
      }
      if (found < 0) break; // pixel isolato
      final nx = cx + dxs[found];
      final ny = cy + dys[found];
      if (secondX == null) {
        secondX = nx;
        secondY = ny;
      } else if (cx == startX &&
          cy == startY &&
          nx == secondX &&
          ny == secondY) {
        break;
      }
      // nuova direzione verso l'ultimo vicino di background scansionato
      final prev = (found + 7) % 8;
      final vx = (cx + dxs[prev]) - nx;
      final vy = (cy + dys[prev]) - ny;
      int nb = 0;
      for (int d = 0; d < 8; d++) {
        if (dxs[d] == vx && dys[d] == vy) {
          nb = d;
          break;
        }
      }
      b = nb;
      cx = nx;
      cy = ny;
      out.add(Offset(cx.toDouble(), cy.toDouble()));
    }
    return out;
  }

  List<Offset> _semplificaRdp(List<Offset> pts, double eps) {
    if (pts.length < 4) return pts;
    final keep = List<bool>.filled(pts.length, false);
    keep[0] = true;
    keep[pts.length - 1] = true;
    final stack = <(int, int)>[(0, pts.length - 1)];
    while (stack.isNotEmpty) {
      final (s, e) = stack.removeLast();
      double dmax = 0;
      int idx = -1;
      for (int i = s + 1; i < e; i++) {
        final d = distanzaPuntoSegmento(pts[i], pts[s], pts[e]);
        if (d > dmax) {
          dmax = d;
          idx = i;
        }
      }
      if (idx >= 0 && dmax > eps) {
        keep[idx] = true;
        stack.add((s, idx));
        stack.add((idx, e));
      }
    }
    return [
      for (int i = 0; i < pts.length; i++)
        if (keep[i]) pts[i],
    ];
  }
}
