part of '../canvas_gestures.dart';

extension LassoGesti on CanvasGestures {
  bool _lassoResizeHandleHit(Offset point, Rect bounds) {
    final zoom = state.transformation.value.getMaxScaleOnAxis().clamp(
      0.05,
      50.0,
    );
    final radius = 24.0 / zoom;
    final padding = 12.0 / zoom;
    return (point - bounds.inflate(padding).bottomRight).distance <= radius;
  }

  bool _lassoCanRotate() =>
      state.bolleSelezionate.isEmpty &&
      (state.strokeSelezionati.isNotEmpty ||
          state.strokeSelezionatiInBolla.isNotEmpty ||
          state.mediaSelezionati.isNotEmpty);

  Offset _lassoRotateHandleCenter(Rect bounds) {
    final zoom = state.transformation.value.getMaxScaleOnAxis().clamp(
      0.05,
      50.0,
    );
    final padding = 12.0 / zoom;
    return Offset(bounds.center.dx, bounds.top - padding - 30.0 / zoom);
  }

  bool _lassoRotateHandleHit(Offset point, Rect bounds) {
    if (!_lassoCanRotate()) return false;
    final zoom = state.transformation.value.getMaxScaleOnAxis().clamp(
      0.05,
      50.0,
    );
    return (point - _lassoRotateHandleCenter(bounds)).distance <= 24.0 / zoom;
  }

  Stroke _copyStroke(Stroke stroke) => Stroke(
    stroke.punti.map((p) => PuntoInk(p.posizione, p.pressione)).toList(),
    colore: stroke.colore,
    opacita: stroke.opacita,
    spessoreBase: stroke.spessoreBase,
    evidenziatore: stroke.evidenziatore,
    filled: stroke.filled,
    tipoPenna: stroke.tipoPenna,
    id: stroke.id,
  );

  void _beginLassoResize(int pointer, Offset pos, Rect bounds) {
    state.recordHistory();
    _historyRecordedForActiveGesture = true;
    _lassoResizePointer = pointer;
    state.modoDito = ModoDito.ridimensionaLasso;
    state.lassoResizeOriginalBounds = bounds;
    state.lassoDragStart = pos;
    state.lassoResizeOriginalBolle = {
      for (final id in state.bolleSelezionate)
        for (final b in state.bolle.where((b) => b.id == id))
          id: (
            pos: b.posizione,
            size: Size(b.larghezza, b.altezza),
            strokes: b.strokes.map(_copyStroke).toList(),
          ),
    };
    state.lassoResizeOriginalMedia = {
      for (final m in state.mediaSelezionati)
        m.id: (
          pos: m.posizione,
          size: Size(m.larghezza, m.altezza),
          pathPoints: List<Offset>.from(m.pathPoints),
          fontSize: m.fontSize,
        ),
    };
    state.lassoResizeOriginalStrokes = state.strokeSelezionati
        .map(_copyStroke)
        .toList();
    state.lassoResizeOriginalStrokesInBolla = {
      for (final e in state.strokeSelezionatiInBolla.entries)
        e.key: e.value.map(_copyStroke).toList(),
    };
    state.lassoMenuAperto = false;
    onChanged();
  }

  void _beginLassoMove(int pointer, Offset pos) {
    state.recordHistory();
    _historyRecordedForActiveGesture = true;
    _lassoMovePointer = pointer;
    _mainTouchPointer = pointer;
    state.modoDito = ModoDito.spostaLasso;
    state.lassoDragStart = pos;
    state.lassoProntoAlDrag = true;
    state.lassoDragOriginalPos = {
      for (final id in state.bolleSelezionate)
        for (final b in state.bolle.where((b) => b.id == id)) id: b.posizione,
    };
    state.mediaOriginalPositions = {
      for (final m in state.mediaSelezionati) m.id: m.posizione,
    };
    _snapshotLassoBubbleMediaPositions();
    _lassoMoveOriginalBounds = _lassoMoveBounds();
    state.lassoDragOriginalStrokes = state.strokeSelezionati
        .map(_copyStroke)
        .toList();
    state.lassoDragOriginalStrokesInBolla = {
      for (final e in state.strokeSelezionatiInBolla.entries)
        e.key: e.value.map(_copyStroke).toList(),
    };
    state.lassoMenuAperto = false;
    onChanged();
  }

  void _snapshotLassoBubbleMediaPositions() {
    if (state.bolleSelezionate.isEmpty) return;
    for (final media in state.media) {
      if (media.parentBubbleId != null &&
          state.bolleSelezionate.contains(media.parentBubbleId)) {
        state.mediaOriginalPositions.putIfAbsent(
          media.id,
          () => media.posizione,
        );
      }
    }
  }

  Rect? _lassoMoveBounds() {
    var bounds = state.lassoSelectionBounds();
    for (final entry in state.mediaOriginalPositions.entries) {
      final media = state.mediaById(entry.key);
      if (media == null) continue;
      final rect = Rect.fromLTWH(
        entry.value.dx,
        entry.value.dy,
        media.larghezza,
        media.altezza,
      );
      bounds = bounds == null ? rect : bounds.expandToInclude(rect);
    }
    return bounds;
  }

  Offset _clampLassoMoveDelta(Offset delta) {
    if (state.document.formato == CanvasFormato.infinito) return delta;
    final bounds = _lassoMoveOriginalBounds;
    if (bounds == null) return delta;
    final page = rectPagina(state.paginaAttiva);
    var dx = delta.dx;
    var dy = delta.dy;
    if (bounds.width <= page.width) {
      dx = dx.clamp(page.left - bounds.left, page.right - bounds.right);
    }
    if (bounds.height <= page.height) {
      dy = dy.clamp(page.top - bounds.top, page.bottom - bounds.bottom);
    }
    return Offset(dx, dy);
  }

  void _beginLassoRotate(int pointer, Offset pos, Rect bounds) {
    state.recordHistory();
    _historyRecordedForActiveGesture = true;
    _lassoRotatePointer = pointer;
    _lassoRotateCenter = bounds.center;
    _lassoRotateStartAngle = math.atan2(
      pos.dy - bounds.center.dy,
      pos.dx - bounds.center.dx,
    );
    _lassoRotateOriginalGlobal = state.strokeSelezionati
        .map(_copyStroke)
        .toList();
    _lassoRotateOriginalInBolla = {
      for (final entry in state.strokeSelezionatiInBolla.entries)
        entry.key: entry.value.map(_copyStroke).toList(),
    };
    _lassoRotateOriginalMedia = {
      for (final m in state.mediaSelezionati)
        m.id: (
          pos: m.posizione,
          size: Size(m.larghezza, m.altezza),
          path: List<Offset>.from(m.pathPoints),
          rotation: m.rotationRadians,
        ),
    };
    state.modoDito = ModoDito.ridimensionaLasso;
    state.lassoMenuAperto = false;
    onChanged();
  }

  void _updateLassoRotate(Offset pos) {
    final center = _lassoRotateCenter;
    final startAngle = _lassoRotateStartAngle;
    if (center == null || startAngle == null) return;
    final angle =
        math.atan2(pos.dy - center.dy, pos.dx - center.dx) - startAngle;
    Offset rotate(Offset point) {
      final delta = point - center;
      final c = math.cos(angle);
      final s = math.sin(angle);
      return center +
          Offset(delta.dx * c - delta.dy * s, delta.dx * s + delta.dy * c);
    }

    for (
      var i = 0;
      i < state.strokeSelezionati.length &&
          i < _lassoRotateOriginalGlobal.length;
      i++
    ) {
      final target = state.strokeSelezionati[i];
      final original = _lassoRotateOriginalGlobal[i];
      for (
        var j = 0;
        j < target.punti.length && j < original.punti.length;
        j++
      ) {
        target.punti[j].posizione = rotate(original.punti[j].posizione);
      }
    }
    _spostaTrattiInBolla(_lassoRotateOriginalInBolla, rotate);
    for (final m in state.mediaSelezionati) {
      final original = _lassoRotateOriginalMedia[m.id];
      if (original == null) continue;
      final rotatedCenter = rotate(
        original.pos +
            Offset(original.size.width / 2, original.size.height / 2),
      );
      if (m.kind == MediaObjectKind.image ||
          m.kind == MediaObjectKind.testo ||
          m.kind == MediaObjectKind.tabella ||
          m.kind == MediaObjectKind.rect ||
          m.kind == MediaObjectKind.circle ||
          m.kind == MediaObjectKind.oval) {
        m.posizione =
            rotatedCenter -
            Offset(original.size.width / 2, original.size.height / 2);
        m.rotationRadians = original.rotation + angle;
        continue;
      }
      if (original.path.isEmpty) continue;
      final localCenter = Offset(
        original.size.width / 2,
        original.size.height / 2,
      );
      final c = math.cos(angle);
      final s = math.sin(angle);
      final rotated = original.path.map((point) {
        final d = point - localCenter;
        return Offset(d.dx * c - d.dy * s, d.dx * s + d.dy * c) + localCenter;
      }).toList();
      final minX = rotated.map((p) => p.dx).reduce(math.min);
      final minY = rotated.map((p) => p.dy).reduce(math.min);
      final maxX = rotated.map((p) => p.dx).reduce(math.max);
      final maxY = rotated.map((p) => p.dy).reduce(math.max);
      m.pathPoints = rotated.map((p) => p - Offset(minX, minY)).toList();
      m.larghezza = math.max(1.0, maxX - minX);
      m.altezza = math.max(1.0, maxY - minY);
      m.posizione = rotatedCenter - Offset(m.larghezza / 2, m.altezza / 2);
    }
    onChanged();
  }

  void _updateLassoResize(Offset pos) {
    final bounds = state.lassoResizeOriginalBounds;
    if (bounds == null) return;
    final zoom = state.transformation.value.getMaxScaleOnAxis().clamp(
      0.05,
      50.0,
    );
    final padding = 6.0 / zoom;
    final oldW = math.max(1.0, bounds.width);
    final oldH = math.max(1.0, bounds.height);
    var sx = ((pos.dx - bounds.left - padding) / oldW).clamp(0.15, 8.0);
    var sy = ((pos.dy - bounds.top - padding) / oldH).clamp(0.15, 8.0);
    const minSnapPixels = 14.0;
    final axisSnap = minSnapPixels / zoom;
    final deltaW = (oldW * sx - oldW).abs();
    final deltaH = (oldH * sy - oldH).abs();
    if (deltaH < axisSnap && deltaW >= axisSnap) {
      sy = 1.0;
    } else if (deltaW < axisSnap && deltaH >= axisSnap) {
      sx = 1.0;
    } else {
      final uniformScale = (sx + sy) / 2;
      final uniformW = oldW * uniformScale;
      final uniformH = oldH * uniformScale;
      final diagonalTolerance = 18.0 / zoom;
      if ((oldW * sx - uniformW).abs() < diagonalTolerance &&
          (oldH * sy - uniformH).abs() < diagonalTolerance) {
        sx = uniformScale;
        sy = uniformScale;
      }
    }
    Offset mapPoint(Offset p) => Offset(
      bounds.left + (p.dx - bounds.left) * sx,
      bounds.top + (p.dy - bounds.top) * sy,
    );
    void scaleStroke(
      Stroke target,
      Stroke original, {
      Offset offset = Offset.zero,
    }) {
      for (
        var i = 0;
        i < target.punti.length && i < original.punti.length;
        i++
      ) {
        target.punti[i].posizione =
            mapPoint(original.punti[i].posizione + offset) - offset;
      }
    }

    for (final entry in state.lassoResizeOriginalBolle.entries) {
      final b = state.bolle.where((b) => b.id == entry.key).firstOrNull;
      if (b == null) continue;
      final original = entry.value;
      var newPos = mapPoint(original.pos);
      var newWidth = math.max(30.0, original.size.width * sx);
      var newHeight = math.max(30.0, original.size.height * sy);
      if (state.document.formato != CanvasFormato.infinito) {
        final originalCenter =
            original.pos +
            Offset(original.size.width / 2, original.size.height / 2);
        final page = paginaContenente(originalCenter) ?? state.paginaAttiva;
        final pageRect = rectPagina(page);
        newWidth = math.min(newWidth, pageRect.width);
        newHeight = math.min(newHeight, pageRect.height);
        newPos = Offset(
          newPos.dx.clamp(pageRect.left, pageRect.right - newWidth),
          newPos.dy.clamp(pageRect.top, pageRect.bottom - newHeight),
        );
      }
      b.posizione = newPos;
      b.larghezza = newWidth;
      b.altezza = newHeight;
      for (
        var i = 0;
        i < b.strokes.length && i < original.strokes.length;
        i++
      ) {
        final s = b.strokes[i];
        final os = original.strokes[i];
        for (var j = 0; j < s.punti.length && j < os.punti.length; j++) {
          final global = original.pos + os.punti[j].posizione;
          s.punti[j].posizione = mapPoint(global) - b.posizione;
        }
      }
    }
    for (final m in state.mediaSelezionati) {
      final original = state.lassoResizeOriginalMedia[m.id];
      if (original == null) continue;
      m.posizione = mapPoint(original.pos);
      m.larghezza = math.max(20.0, original.size.width * sx);
      m.altezza = math.max(20.0, original.size.height * sy);
      m.fontSize = original.fontSize * math.sqrt(sx * sy);
      if (original.pathPoints.isNotEmpty) {
        m.pathPoints = original.pathPoints
            .map((p) => Offset(p.dx * sx, p.dy * sy))
            .toList();
      }
    }
    for (
      var i = 0;
      i < state.strokeSelezionati.length &&
          i < state.lassoResizeOriginalStrokes.length;
      i++
    ) {
      scaleStroke(
        state.strokeSelezionati[i],
        state.lassoResizeOriginalStrokes[i],
      );
    }
    _spostaTrattiInBolla(state.lassoResizeOriginalStrokesInBolla, mapPoint);
    if (state.bolleSelezionate.isNotEmpty) state.markManualBubbleLayoutEdit();
    onChanged();
  }
}
