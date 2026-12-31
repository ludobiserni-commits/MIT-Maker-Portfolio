part of '../canvas_gestures.dart';

extension Collegamenti on CanvasGestures {
  void _handleEliminaConnessioneTap(Offset mondoPos) {
    final bolla = bollaContenente(mondoPos);
    if (bolla == null) {
      if (state.bollaSorgenteConnessione != null) {
        state.bollaSorgenteConnessione = null;
        state.spilloSorgenteConnessioneIndex = null;
        onChanged();
      }
      return;
    }
    if (state.bollaSorgenteConnessione == null) {
      state.bollaSorgenteConnessione = bolla;
      onChanged();
      return;
    }
    final sorgente = state.bollaSorgenteConnessione!;
    state.recordHistory();
    if (sorgente.id == bolla.id) {
      // doppio click sulla stessa bolla
      bolla.connessioni.clear();
      for (final other in state.bolle) {
        other.connessioni.removeWhere((c) => c.idDestinazione == bolla.id);
      }
    } else {
      sorgente.connessioni.removeWhere((c) => c.idDestinazione == bolla.id);
      bolla.connessioni.removeWhere((c) => c.idDestinazione == sorgente.id);
    }
    state.bollaSorgenteConnessione = null;
    state.spilloSorgenteConnessioneIndex = null;
    onChanged();
  }

  void _handleCreaConnessioneTap(Offset mondoPos) {
    final bolla = bollaContenente(mondoPos);
    if (state.bollaSorgenteConnessione == null) {
      if (bolla == null) return;
      state.bollaSorgenteConnessione = bolla;
      state.spilloSorgenteConnessioneIndex = _pinIndexAt(bolla, mondoPos);
    } else {
      final source = state.bollaSorgenteConnessione!;
      final sourcePin = state.spilloSorgenteConnessioneIndex;
      final targetPin = bolla == null ? null : _pinIndexAt(bolla, mondoPos);
      if (bolla != null && state.bollaSorgenteConnessione!.id != bolla.id) {
        state.recordHistory();
        // Se si parte da un pin e si termina sulla bolla, il pin è il
        // terminale di arrivo: registra il collegamento nella direzione inversa.
        final from = sourcePin != null && targetPin == null ? bolla : source;
        final to = identical(from, source) ? bolla : source;
        final fromPin = identical(from, source) ? sourcePin : null;
        final toPin = identical(to, source) ? sourcePin : targetPin;
        final forwardConnection = from.connessioni
            .where(
              (c) =>
                  c.idDestinazione == to.id &&
                  c.spilloPartenzaIndex == fromPin &&
                  c.spilloArrivoIndex == toPin,
            )
            .firstOrNull;
        final reverseConnection = to.connessioni
            .where(
              (c) =>
                  c.idDestinazione == from.id &&
                  c.spilloPartenzaIndex == toPin &&
                  c.spilloArrivoIndex == fromPin,
            )
            .firstOrNull;
        if (forwardConnection == null && reverseConnection == null) {
          from.connessioni.add(
            Connessione(
              to.id,
              latoPartenza: from.latoVerso(to.centro),
              latoArrivo: to.latoVerso(from.centro),
              spilloPartenzaIndex: fromPin,
              spilloArrivoIndex: toPin,
            ),
          );
        }
      } else if (bolla == null && sourcePin == null) {
        state.recordHistory();
        Offset bp = Offset(mondoPos.dx - 110, mondoPos.dy - 65);
        if (state.document.formato != CanvasFormato.infinito) {
          final rectPage = rectPagina(state.paginaAttiva);
          bp = Offset(
            bp.dx.clamp(
              rectPage.left,
              math.max(rectPage.left, rectPage.right - 220),
            ),
            bp.dy.clamp(
              rectPage.top,
              math.max(rectPage.top, rectPage.bottom - 130),
            ),
          );
        }
        final nuova = Bolla(
          id: const Uuid().v4(),
          posizione: bp,
          hasCrown: state.bolle.isEmpty,
        );
        state.bolle.add(nuova);
        final lp = state.bollaSorgenteConnessione!.latoVerso(nuova.centro);
        final la = nuova.latoVerso(state.bollaSorgenteConnessione!.centro);
        source.connessioni.add(
          Connessione(
            nuova.id,
            latoPartenza: lp,
            latoArrivo: la,
            spilloPartenzaIndex: sourcePin,
          ),
        );
        animator.registerSpawn(nuova);
      }
      state.bollaSorgenteConnessione = null;
      state.spilloSorgenteConnessioneIndex = null;
    }
    onChanged();
  }

  int? _pinIndexAt(Bolla bubble, Offset worldPosition) {
    final hitRadius = _pinHitRadiusWorld();
    final local = worldPosition - bubble.posizione;
    for (var i = 0; i < bubble.spilliRelativi.length; i++) {
      if ((bubble.spilliRelativi[i] - local).distance <= hitRadius) return i;
    }
    return null;
  }

  void _eliminaBollaConContenuto(Bolla b) {
    final removedMediaIds = state.document.media
        .where((m) => m.parentBubbleId == b.id)
        .map((m) => m.id)
        .toSet();
    state.document.media.removeWhere((m) => m.parentBubbleId == b.id);
    if (state.mediaSelezionatoId != null &&
        removedMediaIds.contains(state.mediaSelezionatoId)) {
      state.mediaSelezionatoId = null;
    }
    if (state.mediaInModificaTestoId != null &&
        removedMediaIds.contains(state.mediaInModificaTestoId)) {
      state.mediaInModificaTestoId = null;
    }
    for (final other in state.bolle) {
      other.connessioni.removeWhere((c) => c.idDestinazione == b.id);
    }
    state.bolle.remove(b);
    if (state.lastSelectedBubble?.id == b.id) {
      state.lastSelectedBubble = null;
    }
    if (state.bollaSelezionataTastieraId == b.id) {
      state.bollaSelezionataTastieraId = null;
    }
  }

  void _eliminaElementoConCestino(Offset clampedPos) {
    final b = bollaContenente(clampedPos);
    if (b != null) {
      _eliminaBollaConContenuto(b);
      return;
    }
    final m = mediaContenente(clampedPos);
    if (m != null) {
      state.document.media.removeWhere((x) => x.id == m.id);
      if (state.mediaSelezionatoId == m.id) state.mediaSelezionatoId = null;
      if (state.mediaInModificaTestoId == m.id) {
        state.mediaInModificaTestoId = null;
      }
    }
  }

  void _startPinHoldDelete(Bolla bubble, int pinIndex) {
    _pinHoldTimer?.cancel();
    _pinHoldTimer = Timer(const Duration(milliseconds: 450), () {
      _pinHoldTimer = null;
      if (!_pinMoved &&
          _pinDragBubble == bubble &&
          _pinDragIndex == pinIndex &&
          pinIndex >= 0 &&
          pinIndex < bubble.spilliRelativi.length) {
        bubble.spilliRelativi.removeAt(pinIndex);
        _removeConnectionsForDeletedPin(bubble, pinIndex);
        _pinDragBubble = null;
        _pinDragIndex = null;
        _pinDragPointer = null;
        _pinMoved = false;
        onChanged();
      }
    });
  }

  void _removeConnectionsForDeletedPin(Bolla bubble, int pinIndex) {
    for (final source in state.bolle) {
      source.connessioni.removeWhere(
        (connection) =>
            (source.id == bubble.id &&
                connection.spilloPartenzaIndex == pinIndex) ||
            (connection.idDestinazione == bubble.id &&
                connection.spilloArrivoIndex == pinIndex),
      );
      for (final connection in source.connessioni) {
        if (source.id == bubble.id &&
            connection.spilloPartenzaIndex != null &&
            connection.spilloPartenzaIndex! > pinIndex) {
          connection.spilloPartenzaIndex = connection.spilloPartenzaIndex! - 1;
        }
        if (connection.idDestinazione == bubble.id &&
            connection.spilloArrivoIndex != null &&
            connection.spilloArrivoIndex! > pinIndex) {
          connection.spilloArrivoIndex = connection.spilloArrivoIndex! - 1;
        }
      }
    }
  }
}
