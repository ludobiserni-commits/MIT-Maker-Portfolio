part of '../canvas_gestures.dart';

extension Rilascio on CanvasGestures {
  void handlePointerUp(PointerUpEvent evento) {
    if (_isTouchLike(evento.kind) &&
        !_touchPointerDownPositions.containsKey(evento.pointer)) {
      return;
    }
    _dropPipetteInMultiTouch(evento.pointer);
    if (_mainTouchPointer == evento.pointer &&
        !_isTouchLike(evento.kind) &&
        state.modoDito == ModoDito.ridimensionaMedia &&
        state.mediaGesto?.kind == MediaObjectKind.image) {
      _finishDirectImageResize();
      return;
    }
    if (_manualTouchPan && _manualPanPointers.contains(evento.pointer)) {
      _forgetTouchPointer(evento.pointer);
      _manualPanPointers.remove(evento.pointer);
      if (_manualPanPointers.length >= 2) {
        state.tocchiAttivi
          ..clear()
          ..addAll(_manualPanPointers);
        final positions = _manualPanPointers
            .map((pointer) => _touchPointerPositions[pointer])
            .whereType<Offset>()
            .toList(growable: false);
        _manualPanLastCenter =
            positions.reduce((a, b) => a + b) / positions.length.toDouble();
        _studioFingerPointers
          ..clear()
          ..addAll(_manualPanPointers);
        return;
      }
      _completeMultiFingerTap();
      _stopTouchPan();
      onChanged();
      return;
    }
    if (_pendingAttachedMediaTapPointer == evento.pointer) {
      final mediaId = _pendingAttachedMediaTapId;
      final startedAt = _pendingAttachedMediaTapTime;
      final start = _pendingAttachedMediaTapStart;
      final isQuickTap =
          mediaId != null &&
          startedAt != null &&
          DateTime.now().difference(startedAt) <
              const Duration(milliseconds: 500) &&
          start != null &&
          (evento.localPosition - start).distance <= 8.0;
      _clearPendingAttachedMediaTap();
      if (isQuickTap) {
        state.pennaAttiva = false;
        _pointerDisegnoAttivo = null;
        state.strokeCorrente = [];
        state.bollaAttiva = null;
        state.modoDito = ModoDito.niente;
        state.bollaGesto = null;
        state.offsetDrag = null;
        state.mediaGesto = null;
        state.mediaDragOffset = null;
        _mainTouchPointer = null;
        _movingBubbleMedia = const [];
        _longPressTimer?.cancel();
        _longPressTimer = null;
        _longPressPointer = null;
        _bubbleMenuHoldTimer?.cancel();
        _bubbleMenuHoldTimer = null;
        _bubbleMenuHoldPointer = null;
        _bubbleMenuHoldStart = null;
        _clearMediaSelection();
        state.mediaSelezionati = [];
        state.mediaSelezionatoId = mediaId;
        state.mediaInModificaTestoId = null;
        final tappedMedia = state.mediaById(mediaId);
        _imageTapArmedId = tappedMedia?.kind == MediaObjectKind.image
            ? mediaId
            : null;
        state.tocchiAttivi.remove(evento.pointer);
        _touchStart.remove(evento.pointer);
        _forgetTouchPointer(evento.pointer);
        _studioFingerPointers.remove(evento.pointer);
        if (_studioFingerPointers.isEmpty) _studioFingerPanActive = false;
        _resetTouchTapTracking();
        onChanged();
        return;
      }
    }
    if (_releaseSharedPointer(evento.pointer)) return;
    if (_lassoOutsideTapPointer == evento.pointer) {
      if (!_lassoOutsideTapMoved) {
        state.clearLasso();
        onChanged();
      }
      _lassoOutsideTapPointer = null;
      _lassoOutsideTapStart = null;
      _lassoOutsideTapMoved = false;
    }
    if (_bubbleMenuHoldPointer == evento.pointer) {
      _bubbleMenuHoldTimer?.cancel();
      _bubbleMenuHoldTimer = null;
      _bubbleMenuHoldPointer = null;
      _bubbleMenuHoldStart = null;
    }
    if (_lassoResizePointer == evento.pointer) {
      _lassoResizePointer = null;
      state.modoDito = ModoDito.niente;
      state.lassoResizeOriginalBounds = null;
      state.lassoResizeOriginalBolle.clear();
      state.lassoResizeOriginalMedia.clear();
      state.lassoResizeOriginalStrokes.clear();
      state.lassoResizeOriginalStrokesInBolla.clear();
      state.lassoDragStart = null;
      _historyRecordedForActiveGesture = false;
      onChanged();
      return;
    }
    if (_lassoRotatePointer == evento.pointer) {
      _lassoRotatePointer = null;
      _lassoRotateCenter = null;
      _lassoRotateStartAngle = null;
      _lassoRotateOriginalGlobal = [];
      _lassoRotateOriginalInBolla.clear();
      _lassoRotateOriginalMedia.clear();
      state.modoDito = ModoDito.niente;
      _historyRecordedForActiveGesture = false;
      onChanged();
      return;
    }
    if (_pendingImageCropToggleId != null &&
        evento.pointer == _mainTouchPointer) {
      final imageId = _pendingImageCropToggleId!;
      final start = _touchStart[evento.pointer];
      final dist = start != null
          ? (evento.localPosition - start).distance
          : 0.0;
      if (!_pendingImageCropMoved && dist < 8.0) {
        final m = state.mediaById(imageId);
        if (m != null && m.kind == MediaObjectKind.image) {
          state.recordHistory();
          _toggleCrop(m);
          state.mediaSelezionatoId = m.id;
          _imageTapArmedId = null;
          onChanged();
        }
      } else {
        final m = state.mediaById(imageId);
        if (m != null && m.kind == MediaObjectKind.image && !m.inCropMode) {
          _imageTapArmedId = m.id;
        }
      }
      _pendingImageCropToggleId = null;
      _pendingImageCropMoved = false;
      _pendingImageCropToggleStart = null;
    } else if (state.mediaGesto?.kind == MediaObjectKind.image &&
        !_touchMoved) {
      _imageTapArmedId = state.mediaGesto!.id;
    }
    if (state.laserStudioAttivo && state.modalitaStudio) {
      if (state.laserStudioPosizione != null &&
          (!_isTouchLike(evento.kind) || state.scritturaColDito)) {
        state.laserStudioPosizione = null;
        onChanged();
        return;
      }
    }
    if (_vertexDragPointer == evento.pointer) {
      _vertexDragShape = null;
      _vertexDragIndex = null;
      _vertexDragOrigin = null;
      _vertexDragPointer = null;
      onChanged();
      return;
    }
    if (_pinDragPointer == evento.pointer) {
      _pinHoldTimer?.cancel();
      _pinHoldTimer = null;
      _pinDragBubble = null;
      _pinDragIndex = null;
      _pinDragPointer = null;
      _pinMoved = false;
      if (state.bollaInCreazione != null &&
          state.modoDito != ModoDito.nuovaBolla) {
        state.bollaInCreazione = null;
        state.latoNuovaBolla = null;
        state.spilloPartenzaNuovaBollaIndex = null;
        state.modoDito = ModoDito.niente;
        state.bollaGesto = null;
        state.offsetDrag = null;
      }
      state.tocchiAttivi.remove(evento.pointer);
      _touchStart.remove(evento.pointer);
      if (state.tocchiAttivi.isEmpty) _resetTouchTapTracking();
      onChanged();
      return;
    }
    if (_testoSelPointer == evento.pointer) {
      _testoSelPointer = null;
      state.tocchiAttivi.remove(evento.pointer);
      _touchStart.remove(evento.pointer);
      final start = state.testoSelezioneStart;
      final end = state.testoSelezioneEnd;
      if (start != null && end != null && start != end) {
        state.testoSelezioneMenuPos = toWorld(evento.localPosition);
        state.testoSelezioneMenuAperto = true;
      } else {
        state.clearTestoSelezione();
        // secondo tocco su una casella già selezionata
        if (_testoTapEditId != null) {
          state.mediaSelezionatoId = _testoTapEditId;
          state.mediaInModificaTestoId = _testoTapEditId;
        }
      }
      _testoTapEditId = null;
      onChanged();
      return;
    }

    if (_testoCreazionePointer == evento.pointer) {
      final start = _testoCreazioneStart;
      final rect =
          state.testoCreazionePreview ??
          (start != null ? Rect.fromLTWH(start.dx, start.dy, 0, 0) : Rect.zero);
      _testoCreazionePointer = null;
      _testoCreazioneStart = null;
      state.testoCreazionePreview = null;

      if (start == null) return;

      final isClick = rect.width < 12.0 && rect.height < 12.0;
      if (isClick) {
        onChanged();
        return;
      }
      final larghezza = math.max(rect.width, 40.0);
      final altezza = math.max(rect.height, 28.0);
      final origine = rect.topLeft;

      state.recordHistory();
      final bollaSotto =
          bollaContenente(origine + Offset(larghezza / 2, altezza / 2)) ??
          bollaContenente(origine);
      final nuovo = MediaObject(
        id: const Uuid().v4(),
        posizione: origine,
        larghezza: larghezza,
        altezza: altezza,
        imagePath: '',
        kind: MediaObjectKind.testo,
        strokeColor: const Color(0x00000000),
        parentBubbleId: bollaSotto?.id,
        testo: '',
        fontSize: state.testoFontSizeDefault,
        testoGrassetto: state.testoGrassettoDefault,
        testoCorsivo: state.testoCorsivoDefault,
        testoSottolineato: state.testoSottolineatoDefault,
        coloreTesto: state.testoColoreDefault,
        testoAllineamento: state.testoAllineamentoDefault,
      );
      state.addMedia(nuovo);
      state.mediaSelezionatoId = nuovo.id;
      state.mediaInModificaTestoId = nuovo.id;
      onChanged();
      return;
    }

    if (_tabellaCreazionePointer == evento.pointer) {
      final start = _tabellaCreazioneStart;
      final rect =
          state.testoCreazionePreview ??
          (start != null ? Rect.fromLTWH(start.dx, start.dy, 0, 0) : Rect.zero);
      _tabellaCreazionePointer = null;
      _tabellaCreazioneStart = null;
      state.testoCreazionePreview = null;

      if (start == null) return;

      const minSize = 220.0;
      const minHeight = 140.0;
      final larghezza = math.max(rect.width, minSize);
      final altezza = math.max(rect.height, minHeight);
      final origine = Offset(
        rect.width >= minSize ? rect.left : start.dx,
        rect.height >= minHeight ? rect.top : start.dy,
      );

      state.recordHistory();
      final righeDefault = state.tabellaRigheDefault;
      final colonneDefault = state.tabellaColonneDefault;
      final nuovo = MediaObject(
        id: const Uuid().v4(),
        posizione: origine,
        larghezza: larghezza,
        altezza: altezza,
        imagePath: '',
        kind: MediaObjectKind.tabella,
        strokeColor: const Color(0xFF444444),
        fontSize: state.testoFontSizeDefault,
        coloreTesto: state.testoColoreDefault,
        righeTabella: righeDefault,
        colonneTabella: colonneDefault,
      );
      state.addMedia(nuovo);
      state.mediaSelezionatoId = nuovo.id;
      state.mediaInModificaTestoId = nuovo.id;
      onChanged();
      return;
    }

    if (state.pennaAttiva && evento.pointer == _pointerDisegnoAttivo) {
      final isTouch = _isTouchLike(evento.kind);
      if (state.bollaMenuAperto) {
        state.pennaAttiva = false;
        _pointerDisegnoAttivo = null;
        if (isTouch) {
          state.tocchiAttivi.remove(evento.pointer);
          _touchStart.remove(evento.pointer);
          _resetTouchTapTracking();
        }
        return;
      }

      if (state.strumentoAttivo == Strumento.lasso) {
        state.pennaAttiva = false;
        _pointerDisegnoAttivo = null;
        state.lassoAttivo = false;
        state.calcolaSelezioneLasso();
        if (state.bolleSelezionate.isNotEmpty ||
            state.strokeSelezionati.isNotEmpty ||
            state.strokeSelezionatiInBolla.isNotEmpty ||
            state.mediaSelezionati.isNotEmpty) {
          double mx = 0, my = 0;
          int count = 0;
          for (final id in state.bolleSelezionate) {
            final idx = state.bolle.indexWhere((b) => b.id == id);
            if (idx < 0) continue;
            mx += state.bolle[idx].centro.dx;
            my += state.bolle[idx].centro.dy;
            count++;
          }
          if (count > 0) {
            mx /= count;
            my /= count;
          } else if (state.strokeSelezionatiInBolla.isNotEmpty) {
            final firstBubbleId = state.strokeSelezionatiInBolla.keys.first;
            final idx = state.bolle.indexWhere((b) => b.id == firstBubbleId);
            if (idx >= 0) {
              mx = state.bolle[idx].centro.dx;
              my = state.bolle[idx].centro.dy;
            }
          } else if (state.mediaSelezionati.isNotEmpty) {
            for (final m in state.mediaSelezionati) {
              mx += m.posizione.dx + m.larghezza / 2;
              my += m.posizione.dy + m.altezza / 2;
            }
            mx /= state.mediaSelezionati.length;
            my /= state.mediaSelezionati.length;
          }
          state.lassoMenuPos = Offset(mx, my);
          state.lassoMenuAperto = true;
        } else {
          state.clearLasso();
        }
        if (isTouch) {
          state.tocchiAttivi.remove(evento.pointer);
          _touchStart.remove(evento.pointer);
          _resetTouchTapTracking();
        }
        onChanged();
        return;
      }

      state.pennaAttiva = false;
      _pointerDisegnoAttivo = null;
      _emaPrecedente = null;
      _activeGlobalEraser = null;
      _activeBubbleErasers.clear();

      // tap fermo su casella di testo
      final strokeMoveDist = state.strokeCorrente.length >= 2
          ? (state.strokeCorrente.last.posizione -
                    state.strokeCorrente.first.posizione)
                .distance
          : 0.0;
      if (!strumentoGomma &&
          state.strokeCorrente.isNotEmpty &&
          (!_pennaHaMosso || strokeMoveDist < 8.0)) {
        final worldUp = toWorld(evento.localPosition);
        final textHit = _mediaSotto(worldUp);
        if (textHit != null &&
            textHit.kind == MediaObjectKind.testo &&
            !_isStylusOrRightClick(evento) &&
            !state.modalitaStudio) {
          state.strokeCorrente = [];
          state.bollaAttiva = null;
          final now = DateTime.now();
          final isConsecutive =
              _lastMediaTapId == textHit.id &&
              _lastMediaTap != null &&
              now.difference(_lastMediaTap!) <
                  const Duration(milliseconds: 400);
          _textTapCount = isConsecutive ? _textTapCount + 1 : 1;
          _lastMediaTap = now;
          _lastMediaTapId = textHit.id;
          if (_textTapCount >= 2) {
            state.mediaSelezionatoId = textHit.id;
            state.mediaInModificaTestoId = textHit.id;
            _textTapCount = 0;
            _lastMediaTap = null;
            _lastMediaTapId = null;
          } else {
            state.mediaSelezionatoId = textHit.id;
            state.mediaInModificaTestoId = null;
          }
          onChanged();
          return;
        }
      }

      if (isTouch &&
          !strumentoGomma &&
          state.strokeCorrente.isNotEmpty &&
          !_historyRecordedForActiveGesture) {
        state.recordHistory();
        _historyRecordedForActiveGesture = true;
      }

      // tap fermo con penna = singolo punto
      if (!strumentoGomma &&
          state.strokeCorrente.length == 1 &&
          !_pennaHaMosso) {
        final p = state.strokeCorrente.first;
        // crea un mini-stroke di 2 punti sovrapposti per renderlo visibile
        final stroke = _nuovoTratto([
          p,
          PuntoInk(p.posizione + const Offset(0.5, 0.5), p.pressione),
        ]);
        _deponi(stroke, isTouch);
        state.strokeCorrente = [];
        state.bollaAttiva = null;
        state.posizioneGomma = null;
        if (isTouch) {
          state.tocchiAttivi.remove(evento.pointer);
          _touchStart.remove(evento.pointer);
          _resetTouchTapTracking();
        }
        onChanged();
        return;
      }

      if (!strumentoGomma && state.strokeCorrente.length >= 2) {
        final isRetta =
            state.strumentoAttivo == Strumento.evidenziatore &&
            state.evidenziatoreLineaRetta;
        final puntiFinali = isRetta
            ? [state.strokeCorrente.first, state.strokeCorrente.last]
            : List<PuntoInk>.from(state.strokeCorrente);
        final stroke = _nuovoTratto(List.from(puntiFinali));
        _deponi(stroke, isTouch);
      }
      state.strokeCorrente = [];
      state.bollaAttiva = null;
      state.posizioneGomma = null;
      if (isTouch) {
        state.tocchiAttivi.remove(evento.pointer);
        _touchStart.remove(evento.pointer);
        _resetTouchTapTracking();
      }
      onChanged();
      return;
    }

    if (_gestoDito(evento)) {
      if (_mainTouchPointer == evento.pointer) {
        _mainTouchPointer = null;
      }
      if (_directImageResizePointer == evento.pointer) {
        _directImageResizePointer = null;
      }
      state.tocchiAttivi.remove(evento.pointer);
      _touchStart.remove(evento.pointer);

      if (_longPressPointer == evento.pointer) {
        _longPressTimer?.cancel();
        _longPressTimer = null;
        _longPressPointer = null;
      }

      if (dueDitaAttive) {
        annullaGestureDito();
        onChanged();
        return;
      }

      if (state.modoDito == ModoDito.nuovaBolla &&
          state.bollaInCreazione != null &&
          state.bollaGesto != null) {
        final nuova = state.bollaInCreazione!;
        state.bolle.add(nuova);
        final lp = state.bollaGesto!.latoVerso(nuova.centro);
        final la = nuova.latoVerso(state.bollaGesto!.centro);
        state.bollaGesto!.connessioni.add(
          Connessione(
            nuova.id,
            latoPartenza: lp,
            latoArrivo: la,
            spilloPartenzaIndex: state.spilloPartenzaNuovaBollaIndex,
          ),
        );
        animator.registerSpawn(nuova);
        state.bollaInCreazione = null;
        state.latoNuovaBolla = null;
        state.spilloPartenzaNuovaBollaIndex = null;
        onChanged();
      }

      _lassoHoldTimer?.cancel();
      _lassoHoldTimer = null;
      state.lassoProntoAlDrag = false;

      if (state.modoDito == ModoDito.spostaLasso) {
        state.lassoDragStart = null;
        state.lassoDragOriginalPos.clear();
      }

      if (state.modoDito == ModoDito.niente &&
          state.mediaGesto != null &&
          !_touchMoved) {
        final id = state.mediaGesto!.id;
        _clearMediaSelection();
        state.mediaSelezionatoId = id;
      }

      if (state.modoDito == ModoDito.spostaMedia &&
          state.mediaGesto != null &&
          state.mediaGesto!.kind == MediaObjectKind.testo) {
        final m = state.mediaGesto!;
        final b =
            bollaContenente(
              m.posizione + Offset(m.larghezza / 2, m.altezza / 2),
            ) ??
            bollaContenente(m.posizione);
        m.parentBubbleId = b?.id;
      }

      final shouldEditText =
          _pendingTextEditPointer == evento.pointer &&
          !_touchMoved &&
          _pendingTextEditToggleId != null;
      if (shouldEditText) {
        state.mediaSelezionatoId = _pendingTextEditToggleId;
        state.mediaInModificaTestoId = _pendingTextEditToggleId;
      }
      _pendingTextEditToggleId = null;
      _pendingTextEditPointer = null;
      _pendingParentBubbleDrag = null;
      _pendingParentBubbleDragStart = null;

      final bubbleWasMoved =
          state.modoDito == ModoDito.spostaBolla && _touchMoved;
      final imageGestureEnded = state.mediaGesto?.kind == MediaObjectKind.image;
      if (imageGestureEnded && state.mediaGesto!.inCropMode) {
        // Il rilascio dopo aver regolato una maniglia conferma il crop e
        // rimuove subito griglia e bordo rossi, mantenendo cropRect.
        state.mediaGesto!.inCropMode = false;
      }
      state.modoDito = ModoDito.niente;
      if (_lassoMovePointer == evento.pointer) _lassoMovePointer = null;
      state.bollaGesto = null;
      _movingBubbleMedia = const [];
      state.spilloPartenzaNuovaBollaIndex = null;
      state.offsetDrag = null;
      state.mediaGesto = null;
      state.mediaDragOffset = null;
      state.mediaOriginalSize = null;

      if (state.tocchiAttivi.isEmpty) {
        _completeMultiFingerTap();
      } else {
        _touchMoved = false;
        _downHitBubble = false;
      }
      if (bubbleWasMoved || imageGestureEnded || shouldEditText) onChanged();
    }
  }

  bool _releaseSharedPointer(int pointer) {
    if (_studioFingerPanActive && _studioFingerPointers.remove(pointer)) {
      state.tocchiAttivi.remove(pointer);
      _touchStart.remove(pointer);
      _touchStartedOnBubble.remove(pointer);
      _touchStartedOnCanvas.remove(pointer);
      _forgetTouchPointer(pointer);
      if (_studioFingerPointers.isEmpty) {
        _studioFingerPanActive = false;
        _resetTouchTapTracking();
      }
      return true;
    }
    _studioFingerPointers.remove(pointer);
    if (_twoFingerBubbleMove) {
      _forgetTouchPointer(pointer);
      _stopTwoFingerMove();
      onChanged();
      return true;
    }
    _forgetTouchPointer(pointer);
    if (_pipettePointer == pointer) {
      _pipettePointer = null;
      state.modoDito = ModoDito.niente;
      onChanged();
      return true;
    }
    return false;
  }

  void _stopTouchPan() {
    _manualTouchPan = false;
    _manualPanPointers.clear();
    _manualPanLastCenter = null;
    _studioFingerPointers.clear();
    _studioFingerPanActive = false;
    state.tocchiAttivi.clear();
    _touchStart.clear();
    _touchStartedOnBubble.clear();
    _touchStartedOnCanvas.clear();
    _touchPointerPositions.clear();
    _touchPointerDownPositions.clear();
    _touchPointerBubbleIds.clear();
    _mainTouchPointer = null;
    _resetTouchTapTracking();
  }

  void _stopTwoFingerMove() {
    _twoFingerBubbleMove = false;
    state.tocchiAttivi.clear();
    _touchStart.clear();
    _touchStartedOnBubble.clear();
    _touchStartedOnCanvas.clear();
    _touchPointerPositions.clear();
    _touchPointerDownPositions.clear();
    _touchPointerBubbleIds.clear();
    state.modoDito = ModoDito.niente;
    state.bollaGesto = null;
    state.offsetDrag = null;
    _movingBubbleMedia = const [];
    _mainTouchPointer = null;
    _historyRecordedForActiveGesture = false;
    _resetTouchTapTracking();
  }

  void _dropPipetteInMultiTouch(int pointer) {
    if (_pipettePointer != pointer) return;
    if (_twoFingerBubbleMove || _manualTouchPan || _studioFingerPanActive) {
      _pipettePointer = null;
    }
  }

  void handlePointerCancel(PointerCancelEvent evento) {
    if (_isTouchLike(evento.kind) &&
        !_touchPointerDownPositions.containsKey(evento.pointer)) {
      return;
    }
    _dropPipetteInMultiTouch(evento.pointer);
    if (_mainTouchPointer == evento.pointer &&
        !_isTouchLike(evento.kind) &&
        state.modoDito == ModoDito.ridimensionaMedia &&
        state.mediaGesto?.kind == MediaObjectKind.image) {
      _finishDirectImageResize();
      return;
    }
    if (_pendingAttachedMediaTapPointer == evento.pointer) {
      _clearPendingAttachedMediaTap();
    }
    if (_manualTouchPan && _manualPanPointers.contains(evento.pointer)) {
      _stopTouchPan();
      onChanged();
      return;
    }
    if (state.bollaInCreazione != null &&
        (evento.pointer == _mainTouchPointer ||
            state.modoDito == ModoDito.nuovaBolla)) {
      _forgetTouchPointer(evento.pointer);
      annullaGestureDito();
      onChanged();
      return;
    }
    if (_releaseSharedPointer(evento.pointer)) return;
    if (_lassoResizePointer == evento.pointer ||
        _lassoRotatePointer == evento.pointer) {
      _lassoResizePointer = null;
      _lassoRotatePointer = null;
      _lassoRotateCenter = null;
      _lassoRotateStartAngle = null;
      state.modoDito = ModoDito.niente;
      state.lassoResizeOriginalBounds = null;
      state.lassoResizeOriginalBolle.clear();
      state.lassoResizeOriginalMedia.clear();
      state.lassoResizeOriginalStrokes.clear();
      state.lassoResizeOriginalStrokesInBolla.clear();
      _lassoRotateOriginalGlobal = [];
      _lassoRotateOriginalInBolla.clear();
      _lassoRotateOriginalMedia.clear();
      _historyRecordedForActiveGesture = false;
      onChanged();
      return;
    }
    if (_bubbleMenuHoldPointer == evento.pointer) {
      _bubbleMenuHoldTimer?.cancel();
      _bubbleMenuHoldTimer = null;
      _bubbleMenuHoldPointer = null;
      _bubbleMenuHoldStart = null;
    }
    if (_pinDragPointer == evento.pointer) {
      _pinHoldTimer?.cancel();
      _pinHoldTimer = null;
      _pinDragBubble = null;
      _pinDragIndex = null;
      _pinDragPointer = null;
      _pinMoved = false;
      state.tocchiAttivi.remove(evento.pointer);
      _touchStart.remove(evento.pointer);
      if (state.tocchiAttivi.isEmpty) _resetTouchTapTracking();
      onChanged();
      return;
    }
    if (_testoSelPointer == evento.pointer) {
      _testoSelPointer = null;
      state.clearTestoSelezione();
      onChanged();
      return;
    }
    if (_testoCreazionePointer == evento.pointer) {
      _testoCreazionePointer = null;
      _testoCreazioneStart = null;
      state.testoCreazionePreview = null;
      onChanged();
      return;
    }
    if (state.pennaAttiva && evento.pointer == _pointerDisegnoAttivo) {
      state.pennaAttiva = false;
      _pointerDisegnoAttivo = null;
      _emaPrecedente = null;
      _activeGlobalEraser = null;
      _activeBubbleErasers.clear();
      state.strokeCorrente = [];
      state.bollaAttiva = null;
      state.posizioneGomma = null;
      state.lassoAttivo = false;
      onChanged();
      return;
    }

    if (_isTouchLike(evento.kind)) {
      state.tocchiAttivi.remove(evento.pointer);
      _touchStart.remove(evento.pointer);
      _longPressTimer?.cancel();
      _longPressTimer = null;
      annullaGestureDito();
      if (state.tocchiAttivi.isEmpty) _resetTouchTapTracking();
      onChanged();
    }
  }
}
