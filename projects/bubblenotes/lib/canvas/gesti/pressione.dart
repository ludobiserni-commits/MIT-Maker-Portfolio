part of '../canvas_gestures.dart';

extension Pressione on CanvasGestures {
  void handlePointerDown(PointerDownEvent evento) {
    final ignoredTextMediaId = _textMediaIgnoredOnNextPointerDown;
    _textMediaIgnoredOnNextPointerDown = null;
    if (_isTouchLike(evento.kind)) {
      final world = toWorld(evento.localPosition);
      final bubbleId = bollaContenente(world, suQualsiasiPagina: true)?.id;
      final activePointers = _touchPointerDownPositions.keys
          .where((pointer) => pointer != evento.pointer)
          .toList(growable: false);
      final firstActivePointer = activePointers.firstOrNull;
      _touchPointerPositions[evento.pointer] = evento.localPosition;
      _touchPointerDownPositions[evento.pointer] = evento.localPosition;
      _touchPointerBubbleIds[evento.pointer] = bubbleId;

      if (_manualTouchPan) {
        _manualPanPointers.add(evento.pointer);
        state.tocchiAttivi.add(evento.pointer);
        _manualPanLastCenter =
            _manualPanPointers
                .map((pointer) => _touchPointerPositions[pointer])
                .whereType<Offset>()
                .reduce((a, b) => a + b) /
            _manualPanPointers.length.toDouble();
        if (state.modalitaStudio && state.scritturaColDito) {
          _studioFingerPointers.add(evento.pointer);
          _studioFingerPanActive = true;
          state.laserStudioPosizione = null;
        }
        return;
      }

      if (firstActivePointer != null) {
        final sameBubble =
            activePointers.length == 1 &&
            state.scritturaColDito &&
            state.bollaInCreazione == null &&
            bubbleId != null &&
            bubbleId == _touchPointerBubbleIds[firstActivePointer];
        if (sameBubble) {
          final bubble = state.bolle
              .where((item) => item.id == bubbleId)
              .firstOrNull;
          if (bubble != null) {
            _beginTwoFingerBubbleMove(
              firstActivePointer,
              evento.pointer,
              bubble,
            );
            return;
          }
        }

        final touchesBubble =
            bubbleId != null ||
            activePointers.any(
              (pointer) => _touchPointerBubbleIds[pointer] != null,
            );
        if (touchesBubble) {
          _beginManualTouchPan([...activePointers, evento.pointer]);
          return;
        }

        state.pennaAttiva = false;
        _pointerDisegnoAttivo = null;
        _emaPrecedente = null;
        state.strokeCorrente = [];
        state.bollaAttiva = null;
        state.posizioneGomma = null;
        state.modoDito = ModoDito.niente;
        state.bollaGesto = null;
        state.offsetDrag = null;
        state.bollaInCreazione = null;
        state.latoNuovaBolla = null;
        state.spilloPartenzaNuovaBollaIndex = null;
        state.bollaSorgenteConnessione = null;
        state.spilloSorgenteConnessioneIndex = null;
        state.mediaGesto = null;
        state.mediaDragOffset = null;
        _testoCreazionePointer = null;
        _testoCreazioneStart = null;
        _tabellaCreazionePointer = null;
        _tabellaCreazioneStart = null;
        state.testoCreazionePreview = null;
        _mainTouchPointer = null;
        _twoFingerBubbleMove = false;
        _longPressTimer?.cancel();
        _longPressTimer = null;
        _bubbleMenuHoldTimer?.cancel();
        _bubbleMenuHoldTimer = null;
        _bubbleMenuHoldPointer = null;
        _bubbleMenuHoldStart = null;
        state.tocchiAttivi.addAll([...activePointers, evento.pointer]);
        for (final pointer in [...activePointers, evento.pointer]) {
          final down = _touchPointerDownPositions[pointer];
          if (down != null) _touchStart[pointer] = down;
          _touchStartedOnBubble[pointer] =
              _touchPointerBubbleIds[pointer] != null;
          _touchStartedOnCanvas[pointer] = true;
        }
        _maxTouchCount = math.max(_maxTouchCount, 2);
        _touchGestureStart ??= DateTime.now();
        _movingBubbleMedia = const [];
        if (state.modalitaStudio && state.scritturaColDito) {
          _studioFingerPointers
            ..add(firstActivePointer)
            ..add(evento.pointer);
          _studioFingerPanActive = true;
          state.laserStudioPosizione = null;
        }
        onChanged();
        return;
      }
    }
    if (state.bollaInCreazione != null && evento.pointer != _mainTouchPointer) {
      annullaGestureDito();
      onChanged();
    }
    if (_isTouchLike(evento.kind) &&
        state.modalitaStudio &&
        state.scritturaColDito) {
      _studioFingerPointers.add(evento.pointer);
      if (_studioFingerPointers.length > 1) {
        _studioFingerPanActive = true;
        state.laserStudioPosizione = null;
        onChanged();
      }
      if (_studioFingerPanActive) return;
    }
    if (state.laserStudioAttivo && state.modalitaStudio) {
      if (!_isTouchLike(evento.kind) || state.scritturaColDito) {
        final pos = toWorld(evento.localPosition);
        state.laserStudioPosizione = pos;
        state.addLaserTrailPoint(pos, newStroke: true, onTick: onChanged);
        onChanged();
        return;
      }
    }
    final mondoPos = toWorld(evento.localPosition);

    final selectedMedia = state.mediaById(state.mediaSelezionatoId ?? '');
    if (selectedMedia?.kind == MediaObjectKind.image &&
        _isMediaResizeHandle(selectedMedia!, mondoPos)) {
      _beginMediaResizeGesture(selectedMedia, evento, mondoPos);
      return;
    }

    // Lo strumento catena gestisce il punto premuto prima del normale hit test
    // della bolla, così un pin può essere il primo punto del collegamento.
    final isPrimaryMouse =
        evento.kind == PointerDeviceKind.mouse &&
        !_isRightClick(evento) &&
        (evento.buttons & kPrimaryMouseButton) != 0;
    final chainInputAllowed =
        _isStylusOrRightClick(evento) ||
        isPrimaryMouse ||
        (_isTouchLike(evento.kind) && state.scritturaColDito);
    if (state.strumentoAttivo == Strumento.creaConnessione &&
        !state.modalitaStudio &&
        chainInputAllowed) {
      _handleCreaConnessioneTap(mondoPos);
      return;
    }

    if (_pipettePointer != null) return;
    final pipetteInput =
        _isStylusOrRightClick(evento) ||
        (_isTouchLike(evento.kind) && state.scritturaColDito);
    if (state.pipetteAttiva && pipetteInput) {
      _pipettePointer = evento.pointer;
      state.modoDito = ModoDito.pipetta;
      if (state.pipetteTarget == PipetteTarget.sfondoBolla) {
        state.recordHistory();
      }
      state.pipetteAttiva = false;
      onChanged();
      _applyPipetteSample(evento.position, mondoPos);
      return;
    }

    // la maniglia in basso a destra scala tutta la selezione
    final selectionBounds = state.lassoSelectionBounds();
    if (selectionBounds != null) {
      if (_lassoRotateHandleHit(mondoPos, selectionBounds)) {
        _beginLassoRotate(evento.pointer, mondoPos, selectionBounds);
        return;
      }
      if (_lassoResizeHandleHit(mondoPos, selectionBounds)) {
        _beginLassoResize(evento.pointer, mondoPos, selectionBounds);
        return;
      }
    }
    final penLike =
        _isStylusOrRightClick(evento) ||
        (evento.kind == PointerDeviceKind.mouse &&
            (evento.buttons & kPrimaryMouseButton) != 0);
    if (penLike &&
        state.haSelezioneLasso &&
        state.puntoContenutoInSelezione(mondoPos)) {
      _beginLassoMove(evento.pointer, mondoPos);
      return;
    }
    if (penLike && state.haSelezioneLasso) {
      state.clearLasso();
      onChanged();
    }
    if (_isTouchLike(evento.kind) &&
        state.haSelezioneLasso &&
        !state.puntoContenutoInSelezione(mondoPos)) {
      if (_lassoOutsideTapPointer == null) {
        _lassoOutsideTapPointer = evento.pointer;
        _lassoOutsideTapStart = evento.localPosition;
        _lassoOutsideTapMoved = false;
      }
      state.modoDito = ModoDito.niente;
      return;
    }

    final touchOnBubble =
        _isTouchLike(evento.kind) && bollaContenente(mondoPos) != null;
    if (state.strumentoAttivo == Strumento.righello && !touchOnBubble) {
      if (!_isStylusOrRightClick(evento) &&
          evento.kind != PointerDeviceKind.mouse &&
          !state.scritturaColDito) {
        return;
      }
      if (state.righelloPuntoA == null || state.righelloPuntoB != null) {
        state.righelloPuntoA = mondoPos;
        state.righelloPuntoB = null;
      } else {
        state.righelloPuntoB = mondoPos;
      }
      onChanged();
      return;
    }

    if (state.document.formato != CanvasFormato.infinito) {
      final baseSize = state.document.pageSize;
      final gap = NoteDocument.gapPagine;
      Offset? clickedMenuPage;
      for (final p in state.document.pagine) {
        if (p == state.document.pagine.first) continue;

        final rect = Rect.fromLTWH(
          p.dx * (baseSize.width + gap),
          p.dy * (baseSize.height + gap),
          baseSize.width,
          baseSize.height,
        );
        // iconRect deve corrispondere a quello in canvas_painter
        final iconRect = Rect.fromLTWH(rect.right - 44, rect.top, 44, 44);
        if (iconRect.contains(mondoPos)) {
          clickedMenuPage = p;
          break;
        }
      }

      if (clickedMenuPage != null) {
        state.paginaMenuAperto = true;
        state.paginaMenuPos = mondoPos;
        state.paginaMenuPageOffset = clickedMenuPage;
        onChanged();
        return;
      }

      final cliccata = paginaContenente(mondoPos);
      if (cliccata != null && state.paginaAttiva != cliccata) {
        state.recordHistory();
        state.paginaAttiva = cliccata;
        onChanged();
      }
    }

    // flag di device/strumento riusati sia dal blocco testo che da quello di disegno qui sotto
    if (state.mediaInModificaTestoId != null) {
      final activeMedia = state.mediaById(state.mediaInModificaTestoId!);
      final insideActive =
          activeMedia != null &&
          Rect.fromLTWH(
            activeMedia.posizione.dx,
            activeMedia.posizione.dy,
            activeMedia.larghezza,
            activeMedia.altezza,
          ).contains(mondoPos);
      if (!insideActive) {
        if (activeMedia != null &&
            activeMedia.kind == MediaObjectKind.testo &&
            activeMedia.testo.trim().isEmpty) {
          state.document.media.removeWhere((x) => x.id == activeMedia.id);
        }
        state.mediaInModificaTestoId = null;
        if (mediaContenente(mondoPos) == null) {
          state.mediaSelezionatoId = null;
        }
        onChanged();
      }
    }
    final isStylus = _isStylusOrRightClick(evento);
    final isMouse =
        evento.kind == PointerDeviceKind.mouse &&
        !_isRightClick(evento) &&
        (evento.buttons & kPrimaryMouseButton) != 0;
    final isDrawingTool =
        state.strumentoAttivo == Strumento.penna ||
        state.strumentoAttivo == Strumento.evidenziatore ||
        state.strumentoAttivo == Strumento.gomma ||
        state.strumentoAttivo == Strumento.gommaEvidenziatore ||
        state.strumentoAttivo == Strumento.eliminaBolla ||
        state.strumentoAttivo == Strumento.eliminaConnessione ||
        state.strumentoAttivo == Strumento.creaConnessione ||
        state.strumentoAttivo == Strumento.secchiello ||
        state.strumentoAttivo == Strumento.bolleRe ||
        state.strumentoAttivo == Strumento.ancora ||
        state.strumentoAttivo == Strumento.lasso;
    final esistente = mediaContenente(mondoPos);

    if (state.strumentoAttivo == Strumento.spilloPosiziona && isStylus) {
      final bubble = bollaContenente(mondoPos);
      if (bubble != null) {
        final local = mondoPos - bubble.posizione;
        final hit = bubble.spilliRelativi.indexWhere(
          (p) => (p - local).distance < 18,
        );
        state.recordHistory();
        if (hit >= 0) {
          _pinDragBubble = bubble;
          _pinDragIndex = hit;
          _pinDragPointer = evento.pointer;
          _pinStartPos = evento.localPosition;
          _pinMoved = false;
          _startPinHoldDelete(bubble, hit);
        } else {
          bubble.spilliRelativi.add(
            Offset(
              local.dx.clamp(0, bubble.larghezza),
              local.dy.clamp(0, bubble.altezza),
            ),
          );
        }
        onChanged();
      }
      return;
    }

    if (state.strumentoAttivo == Strumento.testo) {
      if (esistente == null || esistente.kind != MediaObjectKind.testo) {
        final canCreateText =
            isStylus ||
            isMouse ||
            (state.scritturaColDito && _isTouchLike(evento.kind));
        if (canCreateText && !touchOnBubble) {
          if (state.document.formato != CanvasFormato.infinito) {
            final pagina = paginaContenente(mondoPos);
            if (pagina == null || pagina != state.paginaAttiva) return;
          }
          if (!state.testoScriviFuoriBolle &&
              bollaContenente(mondoPos) == null) {
            return;
          }
          _testoCreazionePointer = evento.pointer;
          _testoCreazioneStart = mondoPos;
          state.testoCreazionePreview = Rect.fromLTWH(
            mondoPos.dx,
            mondoPos.dy,
            0,
            0,
          );
          onChanged();
          return;
        }
      }
      // tocco su una casella di testo esistente
    }

    if (state.strumentoAttivo == Strumento.tabella) {
      if (esistente == null || esistente.kind != MediaObjectKind.tabella) {
        // solo la penna crea una nuova tabella
        if (!touchOnBubble) {
          if (!(isStylus || isMouse || _isTouchLike(evento.kind))) return;
          if (state.document.formato != CanvasFormato.infinito) {
            final pagina = paginaContenente(mondoPos);
            if (pagina == null || pagina != state.paginaAttiva) return;
          }
          if (!state.testoScriviFuoriBolle &&
              bollaContenente(mondoPos) == null) {
            return;
          }
          _tabellaCreazionePointer = evento.pointer;
          _tabellaCreazioneStart = mondoPos;
          state.testoCreazionePreview = Rect.fromLTWH(
            mondoPos.dx,
            mondoPos.dy,
            0,
            0,
          );
          onChanged();
          return;
        }
      }
      // tocco su una tabella esistente
    }

    final canDrawWithFinger =
        state.scritturaColDito &&
        _isTouchLike(evento.kind) &&
        isDrawingTool &&
        state.strumentoAttivo != Strumento.lasso;

    final hitsBubblePin =
        !state.modalitaStudio &&
        state.strumentoAttivo != Strumento.spilloPosiziona &&
        state.strumentoAttivo != Strumento.gomma &&
        state.strumentoAttivo != Strumento.gommaEvidenziatore &&
        state.strumentoAttivo != Strumento.eliminaBolla &&
        state.strumentoAttivo != Strumento.lasso &&
        (() {
          final b = bollaContenente(mondoPos);
          if (b == null) return false;
          return _tipoInterazione(b, mondoPos - b.posizione).spilloIndex !=
              null;
        })();

    final hitsBubbleBorderHandle =
        (canDrawWithFinger || isMouse) &&
        !state.modalitaStudio &&
        (state.strumentoAttivo == Strumento.penna ||
            state.strumentoAttivo == Strumento.evidenziatore) &&
        (() {
          final b = bollaContenente(mondoPos);
          if (b == null) return false;
          final modo = _tipoInterazione(b, mondoPos - b.posizione).modo;
          return modo == ModoDito.ridimensiona || modo == ModoDito.nuovaBolla;
        })();

    final hitsSelectedImageHandle =
        state.mediaSelezionatoId != null &&
        !state.modalitaStudio &&
        (() {
          final sel = state.mediaById(state.mediaSelezionatoId!);
          if (sel == null || sel.kind != MediaObjectKind.image) return false;
          return _isMediaResizeHandle(sel, mondoPos);
        })();
    final hitMediaForSelection = mediaContenente(mondoPos);
    final shouldSelectMediaBeforeDrawing =
        (isMouse || (state.scritturaColDito && _isTouchLike(evento.kind))) &&
        (hitMediaForSelection?.kind == MediaObjectKind.image ||
            hitMediaForSelection?.kind == MediaObjectKind.testo);

    final deveDisegnare =
        state.strumentoAttivo != Strumento.testo &&
        !hitsBubblePin &&
        !hitsSelectedImageHandle &&
        !hitsBubbleBorderHandle &&
        !shouldSelectMediaBeforeDrawing &&
        (isStylus || (isMouse && isDrawingTool) || canDrawWithFinger);

    if (deveDisegnare) {
      _pennaHaMosso = false;
      _pointerDisegnoAttivo = evento.pointer;

      // in finite format, drawing/erasing must start inside the active page
      if (state.document.formato != CanvasFormato.infinito) {
        final clickedPage = paginaContenente(mondoPos);
        if (clickedPage == null || clickedPage != state.paginaAttiva) {
          return;
        }
      }

      if (state.strumentoAttivo == Strumento.lasso) {
        state.clearLasso();
        state.lassoAttivo = true;
        final clampedPos = state.document.formato != CanvasFormato.infinito
            ? clampToPage(mondoPos, state.paginaAttiva)
            : mondoPos;
        state.lassoPercorso = [clampedPos];
        state.pennaAttiva = true;
        onChanged();
        return;
      }

      if (state.modalitaStudio &&
          (state.strumentoAttivo == Strumento.eliminaBolla ||
              state.strumentoAttivo == Strumento.eliminaConnessione ||
              state.strumentoAttivo == Strumento.creaConnessione ||
              state.strumentoAttivo == Strumento.bolleRe ||
              state.strumentoAttivo == Strumento.ancora)) {
        return;
      }

      if (state.strumentoAttivo == Strumento.eliminaBolla) {
        state.recordHistory();
        state.pennaAttiva = true;
        final clampedPos = state.document.formato != CanvasFormato.infinito
            ? clampToPage(mondoPos, state.paginaAttiva)
            : mondoPos;
        state.posizioneGomma = clampedPos;
        state.strokeCorrente = [];
        state.bollaAttiva = null;
        _eliminaElementoConCestino(clampedPos);
        onChanged();
        return;
      }

      if (state.strumentoAttivo == Strumento.eliminaConnessione) {
        _handleEliminaConnessioneTap(mondoPos);
        return;
      }

      if (strumentoGomma) {
        state.recordHistory();
        state.pennaAttiva = true;
        _activeGlobalEraser = null;
        _activeBubbleErasers.clear();
        final clampedPos = state.document.formato != CanvasFormato.infinito
            ? clampToPage(mondoPos, state.paginaAttiva)
            : mondoPos;
        aggiornaGomma(clampedPos);
        onChanged();
        return;
      }

      if (state.strumentoAttivo == Strumento.secchiello) {
        state.recordHistory();
        _riempiSecchiello(mondoPos);
        onChanged();
        return;
      }

      if (state.strumentoAttivo == Strumento.creaConnessione) {
        _handleCreaConnessioneTap(mondoPos);
        return;
      }

      // corona / Ancora con stilo
      if (state.strumentoAttivo == Strumento.bolleRe ||
          state.strumentoAttivo == Strumento.ancora) {
        final bollaHit = bollaContenente(mondoPos);
        if (bollaHit != null) {
          state.recordHistory();
          if (state.strumentoAttivo == Strumento.bolleRe) {
            bollaHit.hasCrown = !bollaHit.hasCrown;
          } else {
            bollaHit.isAnchored = !bollaHit.isAnchored;
          }
          onChanged();
        } else {
          state.strumentoAttivo = Strumento.penna;
          onChanged();
        }
        return;
      }

      final bolla = bollaContenente(mondoPos);

      if (_isTouchLike(evento.kind) &&
          bolla != null &&
          state.strumentoAttivo == Strumento.penna) {
        _longPressPointer = evento.pointer;
        _longPressTimer?.cancel();
        _startBubbleMenuHold(
          evento.pointer,
          evento.localPosition,
          mondoPos,
          bolla,
        );
      }

      // questo strumento scrive anche fuori dalle bolle?
      final isPenna = state.strumentoAttivo == Strumento.penna;
      final isEvidenziatore = state.strumentoAttivo == Strumento.evidenziatore;
      final puoScrivereFuoriPagina =
          state.document.formato == CanvasFormato.infinito ||
          (state.document.formato != CanvasFormato.infinito &&
              paginaContenente(mondoPos) == state.paginaAttiva);
      final pennaPermessaFuori = !isPenna || state.pennaScriviFuoriBolle;
      final evidenziatorePermessoFuori =
          !isEvidenziatore || state.evidenziatoreFuoriBolle;
      final permessaFuori = pennaPermessaFuori && evidenziatorePermessoFuori;

      if (bolla == null && (!puoScrivereFuoriPagina || !permessaFuori)) {
        _pointerDisegnoAttivo = null;
        if (!_isTouchLike(evento.kind)) {
          if (state.lastSelectedBubble != null) {
            state.lastSelectedBubble = null;
            onChanged();
          }
          return;
        }
      } else {
        state.recordHistory();
        state.pennaAttiva = true;
        state.bollaAttiva = bolla;
        if (bolla != null) {
          state.lastSelectedBubble = bolla;
          state.bollaSelezionataTastieraId = bolla.id;
        } else if (!_isTouchLike(evento.kind)) {
          state.lastSelectedBubble = null;
        }
        final clampedPos =
            (bolla == null && state.document.formato != CanvasFormato.infinito)
            ? clampToPage(mondoPos, state.paginaAttiva)
            : mondoPos;
        final pos = bolla != null ? clampedPos - bolla.posizione : clampedPos;
        _emaPrecedente = pos;
        state.strokeCorrente = [PuntoInk(pos, evento.pressure)];
        onChanged();
        return;
      }
    }

    if (_isTouchLike(evento.kind) ||
        evento.kind == PointerDeviceKind.mouse ||
        hitsBubblePin ||
        state.strumentoAttivo == Strumento.testo) {
      if (_isTouchLike(evento.kind)) {
        if (state.pennaAttiva && _pointerDisegnoAttivo != null) {
          state.pennaAttiva = false;
          _pointerDisegnoAttivo = null;
          state.strokeCorrente = [];
          state.bollaAttiva = null;
          state.posizioneGomma = null;
        }
      }
      // reset tracking se non c'erano dita attive
      if (state.tocchiAttivi.isEmpty) {
        if (state.modoDito != ModoDito.niente || _mainTouchPointer != null) {
          annullaGestureDito();
        }
        _touchGestureStart = DateTime.now();
        _maxTouchCount = 0;
        _touchMoved = false;
        _downHitBubble = false;
        _downHitMedia = false;
        _historyRecordedForActiveGesture = false;
      }
      _touchStart[evento.pointer] = evento.localPosition;
      _touchStartedOnBubble[evento.pointer] = bollaContenente(mondoPos) != null;
      _touchStartedOnCanvas[evento.pointer] = true;
      state.tocchiAttivi.add(evento.pointer);
      if (state.tocchiAttivi.length > _maxTouchCount) {
        _maxTouchCount = state.tocchiAttivi.length;
      }
      // se è il primo dito di un nuovo gesto, resetta il tracking
      if (state.tocchiAttivi.length == 1) {
        _touchGestureStart = DateTime.now();
        _touchMoved = false;
        _downHitBubble = false;
        _downHitMedia = false;
      } else {
        _touchGestureStart ??= DateTime.now();
      }

      if (dueDitaAttive) {
        // cancella long-press se il secondo dito arriva
        _longPressTimer?.cancel();
        _longPressTimer = null;

        // se stavamo ridimensionando da pochissimo
        if (state.modoDito == ModoDito.ridimensiona &&
            state.bollaGesto != null &&
            _originalBollaSize != null) {
          final elapsed = DateTime.now().difference(_touchGestureStart!);
          if (elapsed.inMilliseconds < 400) {
            state.bollaGesto!.larghezza = _originalBollaSize!.width;
            state.bollaGesto!.altezza = _originalBollaSize!.height;
            if (_originalBollaPos != null) {
              state.bollaGesto!.posizione = _originalBollaPos!;
            }
            animator.snapFrom(state.bollaGesto!);
          }
        }

        annullaGestureDito();
        _mainTouchPointer = null;
        onChanged();
        return;
      }

      if (state.modoDito != ModoDito.niente && _mainTouchPointer != null) {
        return;
      }

      final bolla = bollaContenente(mondoPos);

      if (state.strumentoAttivo == Strumento.creaConnessione) {
        if (!_isTouchLike(evento.kind) || state.scritturaColDito) {
          _handleCreaConnessioneTap(mondoPos);
          return;
        }
      }

      final lassoTouchingImage =
          state.strumentoAttivo == Strumento.lasso &&
          _isTouchLike(evento.kind) &&
          mediaContenente(mondoPos)?.kind == MediaObjectKind.image;
      final haSelezioneLasso =
          state.bolleSelezionate.isNotEmpty ||
          state.strokeSelezionati.isNotEmpty ||
          state.strokeSelezionatiInBolla.isNotEmpty ||
          state.mediaSelezionati.isNotEmpty;

      if (haSelezioneLasso && !lassoTouchingImage) {
        final toccaSelezione = state.puntoContenutoInSelezione(mondoPos);

        if (toccaSelezione) {
          _mainTouchPointer = evento.pointer;
          state.modoDito = ModoDito.spostaLasso;
          state.lassoDragStart = mondoPos;
          state.lassoProntoAlDrag = false;
          _lassoHoldTimer?.cancel();
          _lassoHoldTimer = Timer(const Duration(milliseconds: 280), () {
            _lassoHoldTimer = null;
            state.lassoProntoAlDrag = true;
            onChanged();
          });
          state.lassoDragOriginalPos = {
            for (final id in state.bolleSelezionate)
              if (state.bolle.indexWhere((b) => b.id == id) >= 0)
                id: state
                    .bolle[state.bolle.indexWhere((b) => b.id == id)]
                    .posizione,
          };
          if (state.mediaSelezionati.isEmpty) {
            state.mediaSelezionati = state.media.where((m) {
              final r = Rect.fromLTWH(
                m.posizione.dx,
                m.posizione.dy,
                m.larghezza,
                m.altezza,
              );
              return state.puntoContenutoInSelezione(r.center);
            }).toList();
          }
          state.mediaOriginalPositions = {
            for (final m in state.mediaSelezionati) m.id: m.posizione,
          };
          _snapshotLassoBubbleMediaPositions();
          _lassoMoveOriginalBounds = _lassoMoveBounds();
          state.lassoDragOriginalStrokes = state.strokeSelezionati.map((s) {
            return Stroke(
              s.punti.map((p) => PuntoInk(p.posizione, p.pressione)).toList(),
              colore: s.colore,
              opacita: s.opacita,
              spessoreBase: s.spessoreBase,
              evidenziatore: s.evidenziatore,
              filled: s.filled,
              tipoPenna: s.tipoPenna,
              id: s.id,
            );
          }).toList();

          state.lassoDragOriginalStrokesInBolla = {
            for (final entry in state.strokeSelezionatiInBolla.entries)
              entry.key: entry.value.map((s) {
                return Stroke(
                  s.punti
                      .map((p) => PuntoInk(p.posizione, p.pressione))
                      .toList(),
                  colore: s.colore,
                  opacita: s.opacita,
                  spessoreBase: s.spessoreBase,
                  evidenziatore: s.evidenziatore,
                  filled: s.filled,
                  tipoPenna: s.tipoPenna,
                  id: s.id,
                );
              }).toList(),
          };

          onChanged();
          return;
        } else if (!_isStylusOrRightClick(evento)) {
          _lassoOutsideTapPointer = evento.pointer;
          _lassoOutsideTapStart = evento.localPosition;
          _lassoOutsideTapMoved = false;
          _mainTouchPointer = evento.pointer;
          state.modoDito = ModoDito.niente;
          return;
        }
      }

      if (bolla != null) {
        _downHitBubble = true;
        state.lastSelectedBubble = bolla;
        state.bollaSelezionataTastieraId = bolla.id;
        if (state.modalitaStudio &&
            !state.scritturaColDito &&
            (state.strumentoAttivo == Strumento.bolleRe ||
                state.strumentoAttivo == Strumento.ancora ||
                state.strumentoAttivo == Strumento.spilloPosiziona)) {
          return;
        }
        if (state.strumentoAttivo == Strumento.bolleRe) {
          state.recordHistory();
          bolla.hasCrown = !bolla.hasCrown;
          onChanged();
          return;
        }
        if (state.strumentoAttivo == Strumento.ancora) {
          state.recordHistory();
          bolla.isAnchored = !bolla.isAnchored;
          onChanged();
          return;
        } else if (state.strumentoAttivo == Strumento.spilloPosiziona) {
          final local = mondoPos - bolla.posizione;
          final pinHitRadius = _pinHitRadiusWorld();
          final pinIndex = bolla.spilliRelativi.indexWhere(
            (pin) => (pin - local).distance <= pinHitRadius,
          );
          if (pinIndex >= 0) {
            state.recordHistory();
            if (_isTouchLike(evento.kind)) _mainTouchPointer = evento.pointer;
            _pinDragBubble = bolla;
            _pinDragIndex = pinIndex;
            _pinDragPointer = evento.pointer;
            _pinStartPos = evento.localPosition;
            _pinMoved = false;
            _startPinHoldDelete(bolla, pinIndex);
          } else {
            state.recordHistory();
            bolla.spilliRelativi.add(
              Offset(
                local.dx.clamp(0.0, bolla.larghezza),
                local.dy.clamp(0.0, bolla.altezza),
              ),
            );
          }
          onChanged();
          return;
        }
      }

      // una casella di testo ha la precedenza sulla bolla sottostante
      final mediaHit =
          ((state.strumentoAttivo != Strumento.lasso || lassoTouchingImage) &&
              state.strumentoAttivo != Strumento.creaConnessione)
          ? _mediaSotto(mondoPos, ignoreMediaId: ignoredTextMediaId)
          : null;
      final mediaPrioritario =
          mediaHit != null &&
          (mediaHit.kind == MediaObjectKind.testo ||
              mediaHit.kind == MediaObjectKind.image);

      final attachedMediaParent = mediaHit?.parentBubbleId == null
          ? null
          : state.bolle
                .where((bubble) => bubble.id == mediaHit!.parentBubbleId)
                .firstOrNull;
      final isUnselectedImageTap =
          mediaHit != null &&
          mediaHit.kind == MediaObjectKind.image &&
          state.mediaSelezionatoId != mediaHit.id &&
          !lassoTouchingImage;
      final deferAttachedMediaTap =
          isUnselectedImageTap ||
          (mediaHit != null &&
              attachedMediaParent != null &&
              state.mediaSelezionatoId != mediaHit.id &&
              _isTouchLike(evento.kind) &&
              !lassoTouchingImage &&
              (mediaHit.kind == MediaObjectKind.testo ||
                  mediaHit.kind == MediaObjectKind.tabella));
      if (deferAttachedMediaTap) {
        _pendingAttachedMediaTapId = mediaHit.id;
        _pendingAttachedMediaTapPointer = evento.pointer;
        _pendingAttachedMediaTapStart = evento.localPosition;
        _pendingAttachedMediaTapTime = DateTime.now();
        if (mediaHit.kind == MediaObjectKind.image) {
          _longPressPointer = evento.pointer;
          _longPressTimer?.cancel();
          _longPressTimer = Timer(const Duration(milliseconds: 550), () {
            _longPressTimer = null;
            if (_longPressPointer != evento.pointer || _touchMoved) return;
            _clearPendingAttachedMediaTap();
            _clearMediaSelection();
            state.mediaSelezionati = [mediaHit];
            state.lassoMenuPos = mondoPos;
            state.lassoMenuAperto = true;
            state.lassoAttivo = false;
            state.mediaSelezionatoId = mediaHit.id;
            state.modoDito = ModoDito.niente;
            state.mediaGesto = null;
            state.mediaDragOffset = null;
            _imageTapArmedId = null;
            _mainTouchPointer = null;
            onChanged();
          });
          onChanged();
          return;
        }
      }

      if (!deferAttachedMediaTap &&
          (bolla == null || mediaPrioritario) &&
          (state.strumentoAttivo != Strumento.lasso || lassoTouchingImage) &&
          state.strumentoAttivo != Strumento.creaConnessione) {
        final m = mediaHit;
        if (m != null) {
          _downHitMedia = true;
          final wasSelected = state.mediaSelezionatoId == m.id;
          final isEditablePath =
              m.kind == MediaObjectKind.polygon ||
              m.kind == MediaObjectKind.polyline;
          if (isEditablePath && _isTouchLike(evento.kind)) {
            if (!wasSelected) {
              _clearMediaSelection();
              state.mediaSelezionatoId = m.id;
              onChanged();
              return;
            }
            final worldVertices = m.pathPoints
                .map((p) => p + m.posizione)
                .toList();
            final vertex = worldVertices.indexWhere(
              (p) => (p - mondoPos).distance <= 22,
            );
            if (vertex >= 0) {
              state.recordHistory();
              _vertexDragShape = m;
              _vertexDragIndex = vertex;
              _vertexDragOrigin = mondoPos;
              _vertexDragPointer = evento.pointer;
              return;
            }
            state.mediaSelezionatoId = m.id;
            onChanged();
            return;
          }
          if (!wasSelected) {
            _clearMediaSelection();
          }
          _pendingParentBubbleDrag = !wasSelected && !m.inCropMode
              ? state.bolle
                    .where((bubble) => bubble.id == m.parentBubbleId)
                    .firstOrNull
              : null;
          _pendingParentBubbleDragStart = _pendingParentBubbleDrag == null
              ? null
              : mondoPos;
          final isHandle = wasSelected && _isMediaResizeHandle(m, mondoPos);
          final isTextMove = wasSelected && _isTextMoveHandle(m, mondoPos);
          _testoTapEditId = null;

          final now = DateTime.now();
          final isConsecutiveTap =
              _lastMediaTapId == m.id &&
              _lastMediaTap != null &&
              now.difference(_lastMediaTap!) <
                  const Duration(milliseconds: 400);

          if (m.kind == MediaObjectKind.testo) {
            _textTapCount = isConsecutiveTap ? _textTapCount + 1 : 1;
            _lastMediaTap = now;
            _lastMediaTapId = m.id;
            if (_textTapCount >= 2 && !isHandle && !isTextMove) {
              _textTapCount = 0;
              _lastMediaTap = null;
              _lastMediaTapId = null;
              if (_isTouchLike(evento.kind)) {
                _pendingTextEditToggleId = m.id;
                _pendingTextEditPointer = evento.pointer;
              } else {
                state.recordHistory();
                state.mediaSelezionatoId = m.id;
                state.mediaInModificaTestoId = m.id;
                onChanged();
                return;
              }
            }
            if (!wasSelected && !isHandle && !isTextMove) {
              state.mediaSelezionatoId = m.id;
              state.mediaInModificaTestoId = null;
              onChanged();
              return;
            }
          } else {
            _textTapCount = 0;
            if (m.kind == MediaObjectKind.image &&
                (m.inCropMode || _imageTapArmedId == m.id) &&
                !isHandle) {
              // toggle crop solo al rilascio se non si è trascinato
              _pendingImageCropToggleId = m.id;
              _pendingImageCropMoved = false;
              _pendingImageCropToggleStart = evento.localPosition;
              _mainTouchPointer = evento.pointer;
              // Il tap che attiva il ritaglio non deve iniziare il drag.
              state.modoDito = ModoDito.niente;
              state.mediaGesto = null;
              state.mediaDragOffset = null;
              onChanged();
              return;
            } else if (m.kind != MediaObjectKind.image && isConsecutiveTap) {
              state.recordHistory();
              if (m.kind == MediaObjectKind.tabella) {
                state.mediaInModificaTestoId = m.id;
              } else {
                _toggleCrop(m);
              }
              state.mediaSelezionatoId = m.id;
              _lastMediaTap = null;
              _lastMediaTapId = null;
              onChanged();
              return;
            }
            _lastMediaTap = now;
            _lastMediaTapId = m.id;
          }

          if (m.kind == MediaObjectKind.testo &&
              !isHandle &&
              !isTextMove &&
              !_isTouchLike(evento.kind) &&
              state.mediaInModificaTestoId == m.id &&
              m.testo.isNotEmpty) {
            final charIndex = _charIndexForTesto(
              m,
              _mediaLocalPoint(m, mondoPos) - m.posizione,
            );
            _testoSelPointer = evento.pointer;
            state.testoSelezioneMediaId = m.id;
            state.testoSelezioneStart = charIndex;
            state.testoSelezioneEnd = charIndex;
            if (wasSelected) state.mediaSelezionatoId = m.id;
            onChanged();
            return;
          }

          _mainTouchPointer = evento.pointer;
          if (isHandle) {
            state.modoDito = ModoDito.ridimensionaMedia;
            state.mediaGesto = m;
            state.mediaOriginalSize = Size(m.larghezza, m.altezza);
            state.mediaOriginalPos = m.posizione;
            state.mediaDragOffset = _mediaLocalPoint(m, mondoPos) - m.posizione;
            _mediaOriginalCropRect = m.cropRect;
          } else if (isTextMove) {
            // maniglia in basso a dx
            state.modoDito = ModoDito.spostaMedia;
            state.mediaGesto = m;
            state.mediaDragOffset = _mediaLocalPoint(m, mondoPos) - m.posizione;
          } else {
            if (wasSelected) {
              state.modoDito = ModoDito.spostaMedia;
              state.mediaGesto = m;
              state.mediaDragOffset =
                  _mediaLocalPoint(m, mondoPos) - m.posizione;
            } else {
              state.modoDito = ModoDito.niente;
              state.mediaGesto = m;
            }

            _longPressPointer = evento.pointer;
            _longPressTimer = Timer(const Duration(milliseconds: 550), () {
              _longPressTimer = null;
              if (!_touchMoved) {
                _pendingParentBubbleDrag = null;
                _pendingParentBubbleDragStart = null;
                state.mediaSelezionati = [m];
                state.lassoMenuPos = mondoPos;
                state.lassoMenuAperto = true;
                state.lassoAttivo = false;
                state.mediaSelezionatoId = m.id;
                state.modoDito = ModoDito.niente;
                state.mediaGesto = null;
                state.mediaDragOffset = null;
                _pendingImageCropToggleId = null;
                _pendingImageCropMoved = false;
                _pendingImageCropToggleStart = null;
                _imageTapArmedId = null;
                _mainTouchPointer = null;
                onChanged();
              }
            });
            _touchMoved = false;
            _downHitBubble = false;
          }
          state.mediaSelezionatoId = m.id;
          onChanged();
          return;
        } else {
          _clearMediaSelection();
          onChanged();
        }
      }

      if (bolla != null) {
        _downHitBubble = true;
        _clearMediaSelection();
        if (state.modalitaStudio) {
          // in modalità studio è consentito spostare le bolle
          if (state.tocchiAttivi.length >= 2) return;
          _mainTouchPointer = evento.pointer;
          state.modoDito = ModoDito.spostaBolla;
          state.bollaGesto = bolla;
          state.offsetDrag = mondoPos - bolla.posizione;
          _movingBubbleMedia = state.media
              .where((m) => m.parentBubbleId == bolla.id)
              .toList(growable: false);
          _touchMoved = false;
          _downHitBubble = false;
          onChanged();
          return;
        }
        // potrebbe essere un tap a più dita
        if (state.tocchiAttivi.length >= 2) {
          return;
        }

        if (HardwareKeyboard.instance.isControlPressed ||
            HardwareKeyboard.instance.isMetaPressed) {
          final prevId =
              state.bollaSelezionataTastieraId ?? state.lastSelectedBubble?.id;
          if (state.bolleSelezionate.isEmpty &&
              prevId != null &&
              prevId != bolla.id) {
            state.bolleSelezionate.add(prevId);
          }
          if (!state.bolleSelezionate.remove(bolla.id)) {
            state.bolleSelezionate.add(bolla.id);
          }
          state.lastSelectedBubble = bolla;
          state.bollaSelezionataTastieraId = bolla.id;
          _downHitBubble = false;
          onChanged();
          return;
        }

        _mainTouchPointer = evento.pointer;
        if (state.strumentoAttivo == Strumento.ancora) {
          state.bollaAncoraId = bolla.id;
          state.bollaAncoraPos = mondoPos - bolla.posizione;
          state.bollaGesto = bolla;
          state.offsetDrag = mondoPos - bolla.posizione;
          _movingBubbleMedia = state.media
              .where((m) => m.parentBubbleId == bolla.id)
              .toList(growable: false);
          state.modoDito = ModoDito.spostaBolla;
          _touchMoved = false;
          _downHitBubble = false;
          onChanged();
          return;
        }
        final tocco =
            state.strumentoAttivo == Strumento.spilloPosiziona &&
                _isTouchLike(evento.kind)
            ? (modo: ModoDito.spostaBolla, lato: null, spilloIndex: null)
            : _tipoInterazione(bolla, mondoPos - bolla.posizione);
        state.modoDito = tocco.modo;
        state.bollaGesto = bolla;
        state.spilloPartenzaNuovaBollaIndex = tocco.spilloIndex;
        _longPressPointer = evento.pointer;
        _touchMoved = false;
        _downHitBubble = false;
        _startBubbleMenuHold(
          evento.pointer,
          evento.localPosition,
          mondoPos,
          bolla,
        );

        if (tocco.modo == ModoDito.spostaBolla) {
          state.offsetDrag = mondoPos - bolla.posizione;
          _movingBubbleMedia = state.media
              .where((m) => m.parentBubbleId == bolla.id)
              .toList(growable: false);
        } else if (tocco.modo == ModoDito.ridimensiona) {
          _originalBollaSize = Size(bolla.larghezza, bolla.altezza);
          _originalBollaPos = bolla.posizione;
          _originalBubbleResizeStrokes = bolla.strokes
              .map(_copyStroke)
              .toList();
          _originalBubbleResizePins = List<Offset>.from(bolla.spilliRelativi);
          _originalBubbleChildMedia = {
            for (final m in state.media.where(
              (m) => m.parentBubbleId == bolla.id,
            ))
              m.id: (
                pos: m.posizione,
                size: Size(m.larghezza, m.altezza),
                pathPoints: List<Offset>.from(m.pathPoints),
                fontSize: m.fontSize,
              ),
          };
          final local = mondoPos - bolla.posizione;
          final distTopLeft = local.distanceSquared;
          final distBottomRight =
              (local - Offset(bolla.larghezza, bolla.altezza)).distanceSquared;
          _ridimensionaDaTopLeft = distTopLeft < distBottomRight;
          if (_ridimensionaDaTopLeft) {
            _ridimensionaAnchorBottomRight = Offset(
              bolla.posizione.dx + bolla.larghezza,
              bolla.posizione.dy + bolla.altezza,
            );
            state.offsetDrag = local;
          } else {
            _ridimensionaAnchorBottomRight = null;
            state.offsetDrag = Offset(
              bolla.larghezza - local.dx,
              bolla.altezza - local.dy,
            );
          }
        } else if (tocco.modo == ModoDito.nuovaBolla && tocco.lato != null) {
          state.latoNuovaBolla = tocco.lato;
          state.bollaInCreazione = Bolla(
            id: const Uuid().v4(),
            posizione: _posizioneNuovaBolla(mondoPos, tocco.lato!, bolla),
            hasCrown: state.bolle.isEmpty,
          );
          onChanged();
        }
      } else {
        // tap su un collegamento: cambia il tipo di freccia
        final toccata = connessioneToccata(mondoPos);
        if (toccata != null) {
          state.recordHistory();
          var list = state.document.tipiFrecciaAbilitati.toList();
          if (list.length <= 1) {
            list = TipoFreccia.values.toList();
          }
          final currIdx = list.indexOf(toccata.conn.tipo);
          if (currIdx >= 0) {
            toccata.conn.tipo = list[(currIdx + 1) % list.length];
          } else {
            toccata.conn.tipo = list.first;
          }
          onChanged();
          return;
        }

        // spazio vuoto -> long-press per menu contestuale
        if (state.document.formato != CanvasFormato.infinito) {
          final clickedPage = paginaContenente(mondoPos);
          if (clickedPage == null || clickedPage != state.paginaAttiva) {
            return;
          }
        }
        _longPressPointer = evento.pointer;
        _touchMoved = false;
        _downHitBubble = false; // reset esplicito per questo tocco
        _longPressTimer = Timer(const Duration(milliseconds: 550), () {
          _longPressTimer = null;
          if (_touchMoved) return;
          state.spazioVuotoMenuPos = mondoPos;
          state.spazioVuotoMenuAperto = true;
          onChanged();
        });
      }
    }
  }
}
