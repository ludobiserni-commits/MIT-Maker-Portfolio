part of '../canvas_gestures.dart';

extension Movimento on CanvasGestures {
  void handlePointerMove(PointerMoveEvent evento) {
    if (_isTouchLike(evento.kind) &&
        _touchPointerPositions.containsKey(evento.pointer)) {
      _touchPointerPositions[evento.pointer] = evento.localPosition;
    }
    final pendingImageId = _pendingImageCropToggleId;
    final pendingImageStart = _pendingImageCropToggleStart;
    final pendingImage = pendingImageId == null
        ? null
        : state.mediaById(pendingImageId);
    if (pendingImageId != null &&
        pendingImageStart != null &&
        _mainTouchPointer == evento.pointer &&
        pendingImage?.kind == MediaObjectKind.image &&
        pendingImage?.parentBubbleId != null &&
        !pendingImage!.inCropMode &&
        (evento.localPosition - pendingImageStart).distance > 8.0) {
      // Dentro una bolla, il tap armato per il crop diventa drag appena il
      // dito si muove: il crop si attiva solo con un tap fermo.
      state.recordHistory();
      state.modoDito = ModoDito.spostaMedia;
      state.mediaGesto = pendingImage;
      state.mediaOriginalPos = pendingImage.posizione;
      state.mediaOriginalSize = Size(
        pendingImage.larghezza,
        pendingImage.altezza,
      );
      state.mediaDragOffset =
          _mediaLocalPoint(pendingImage, toWorld(pendingImageStart)) -
          pendingImage.posizione;
      _mediaOriginalCropRect = pendingImage.cropRect;
      _pendingImageCropToggleId = null;
      _pendingImageCropMoved = false;
      _pendingImageCropToggleStart = null;
      _imageTapArmedId = null;
      _touchMoved = true;
      _historyRecordedForActiveGesture = true;
    }
    if (_pendingAttachedMediaTapPointer == evento.pointer &&
        _pendingAttachedMediaTapStart != null &&
        (evento.localPosition - _pendingAttachedMediaTapStart!).distance >
            8.0) {
      _clearPendingAttachedMediaTap();
    }
    if (_manualTouchPan && _manualPanPointers.contains(evento.pointer)) {
      _updateManualTouchPan();
      return;
    }
    if (_pipettePointer == evento.pointer) return;
    if (_studioFingerPanActive &&
        _studioFingerPointers.contains(evento.pointer)) {
      return;
    }
    if (_lassoOutsideTapPointer == evento.pointer &&
        _lassoOutsideTapStart != null &&
        (evento.localPosition - _lassoOutsideTapStart!).distance > 8.0) {
      _lassoOutsideTapMoved = true;
    }
    _cancelBubbleMenuHoldIfMoved(evento);
    if (state.laserStudioAttivo && state.modalitaStudio) {
      if (!_isTouchLike(evento.kind) || state.scritturaColDito) {
        final pos = toWorld(evento.localPosition);
        state.laserStudioPosizione = pos;
        state.addLaserTrailPoint(pos, newStroke: false, onTick: onChanged);
        onChanged();
        return;
      }
    }
    if (_lassoRotatePointer == evento.pointer) {
      _updateLassoRotate(toWorld(evento.localPosition));
      return;
    }
    if (_lassoResizePointer == evento.pointer) {
      _updateLassoResize(toWorld(evento.localPosition));
      return;
    }
    if (_vertexDragPointer == evento.pointer &&
        _vertexDragShape != null &&
        _vertexDragIndex != null &&
        _vertexDragOrigin != null) {
      final shape = _vertexDragShape!;
      final delta = toWorld(evento.localPosition) - _vertexDragOrigin!;
      if (shape.vertexLocked) {
        shape.posizione += delta;
        _vertexDragOrigin = toWorld(evento.localPosition);
      } else {
        final index = _vertexDragIndex!;
        final point = shape.pathPoints[index] + delta;
        shape.pathPoints[index] = Offset(
          point.dx.clamp(0, shape.larghezza),
          point.dy.clamp(0, shape.altezza),
        );
        _vertexDragOrigin = toWorld(evento.localPosition);
      }
      _touchMoved = true;
      onChanged();
      return;
    }
    if (_pinDragPointer == evento.pointer &&
        _pinDragBubble != null &&
        _pinDragIndex != null) {
      if (!_pinMoved &&
          _pinStartPos != null &&
          (evento.localPosition - _pinStartPos!).distance < 8.0) {
        return;
      }
      final bubble = _pinDragBubble!;
      final local = toWorld(evento.localPosition) - bubble.posizione;
      bubble.spilliRelativi[_pinDragIndex!] = Offset(
        local.dx.clamp(0.0, bubble.larghezza),
        local.dy.clamp(0.0, bubble.altezza),
      );
      _pinHoldTimer?.cancel();
      _pinHoldTimer = null;
      _pinMoved = true;
      onChanged();
      return;
    }
    if (state.modoDito == ModoDito.spostaBolla &&
        state.bollaGesto != null &&
        state.offsetDrag != null) {
      final mondoPos = _bubbleMovePointerPosition(evento.localPosition);
      _touchMoved = true;
      if (!_historyRecordedForActiveGesture) {
        state.recordHistory();
        _historyRecordedForActiveGesture = true;
      }
      var np = _clampBubbleToPage(mondoPos - state.offsetDrag!);
      final deltaBolla = np - state.bollaGesto!.posizione;
      state.bollaGesto!.posizione = np;

      // sposta solidalmente le caselle di testo ancorate a questa bolla
      for (final m in _movingBubbleMedia) {
        m.posizione += deltaBolla;
      }

      state.markManualBubbleLayoutEdit();
      (onFrameChanged ?? onChanged)();
      return;
    }

    if (_testoSelPointer == evento.pointer &&
        state.testoSelezioneMediaId != null) {
      final m = state.mediaById(state.testoSelezioneMediaId!);
      if (m != null) {
        final mondoPos = toWorld(evento.localPosition);
        state.testoSelezioneEnd = _charIndexForTesto(
          m,
          _mediaLocalPoint(m, mondoPos) - m.posizione,
        );
        onChanged();
      }
      return;
    }

    if (_testoCreazionePointer == evento.pointer &&
        _testoCreazioneStart != null) {
      final mondoPos = toWorld(evento.localPosition);
      state.testoCreazionePreview = Rect.fromPoints(
        _testoCreazioneStart!,
        mondoPos,
      );
      onChanged();
      return;
    }

    if (_tabellaCreazionePointer == evento.pointer &&
        _tabellaCreazioneStart != null) {
      final mondoPos = toWorld(evento.localPosition);
      state.testoCreazionePreview = Rect.fromPoints(
        _tabellaCreazioneStart!,
        mondoPos,
      );
      onChanged();
      return;
    }

    if (state.pennaAttiva && evento.pointer == _pointerDisegnoAttivo) {
      final mondoPos = toWorld(evento.localPosition);

      if (state.strumentoAttivo == Strumento.lasso) {
        final clampedPos = state.document.formato != CanvasFormato.infinito
            ? clampToPage(mondoPos, state.paginaAttiva)
            : mondoPos;
        if (state.lassoFormaQuadrato) {
          if (state.lassoPercorso.isEmpty) {
            state.lassoPercorso = [clampedPos];
          } else {
            state.lassoPercorso = [state.lassoPercorso.first, clampedPos];
          }
        } else {
          state.lassoPercorso.add(clampedPos);
        }
        onChanged();
        return;
      }

      if (strumentoGomma) {
        final clampedPos = state.document.formato != CanvasFormato.infinito
            ? clampToPage(mondoPos, state.paginaAttiva)
            : mondoPos;
        aggiornaGomma(clampedPos);
        onChanged();
        return;
      }

      if (state.strumentoAttivo == Strumento.eliminaBolla) {
        final clampedPos = state.document.formato != CanvasFormato.infinito
            ? clampToPage(mondoPos, state.paginaAttiva)
            : mondoPos;
        state.posizioneGomma = clampedPos;
        _eliminaElementoConCestino(clampedPos);
        onChanged();
        return;
      }

      if (state.strumentoAttivo == Strumento.eliminaConnessione) {
        return;
      }

      final clampedPos =
          (state.bollaAttiva == null &&
              state.document.formato != CanvasFormato.infinito)
          ? clampToPage(mondoPos, state.paginaAttiva)
          : mondoPos;
      final pos = state.bollaAttiva != null
          ? clampedPos - state.bollaAttiva!.posizione
          : clampedPos;

      final isRettaLive =
          state.strumentoAttivo == Strumento.evidenziatore &&
          state.evidenziatoreLineaRetta;
      if (isRettaLive && state.strokeCorrente.isNotEmpty) {
        _pennaHaMosso = true;
        state.strokeCorrente = [
          state.strokeCorrente.first,
          PuntoInk(pos, evento.pressure),
        ];
        onChanged();
        return;
      }

      if (state.strokeCorrente.isNotEmpty &&
          (pos - state.strokeCorrente.last.posizione).distance < 1.0) {
        return;
      }

      _pennaHaMosso = true;
      final posSmooth = _emaPrecedente != null
          ? _ema(pos, _emaPrecedente!)
          : pos;
      _emaPrecedente = posSmooth;

      double pressVal = evento.pressure;
      if (pressVal <= 0.0 || pressVal == 1.0) {
        final lastPos = state.strokeCorrente.isNotEmpty
            ? state.strokeCorrente.last.posizione
            : posSmooth;
        final dist = (posSmooth - lastPos).distance;
        pressVal = (0.85 - (dist / 35.0)).clamp(0.2, 0.85);
      }

      state.strokeCorrente.add(PuntoInk(posSmooth, pressVal));
      StrokeSmoother.smoothLatestPointInPlace(state.strokeCorrente);
      bool bubbleExpanded = false;
      if (state.bollaAttiva != null &&
          state.strumentoAttivo == Strumento.penna) {
        final zoomScale = state.transformation.value.getMaxScaleOnAxis();
        final activeBubble = state.bollaAttiva!;
        final oldPosition = activeBubble.posizione;
        final oldWidth = activeBubble.larghezza;
        final oldHeight = activeBubble.altezza;
        final pageBounds = state.document.formato == CanvasFormato.infinito
            ? null
            : rectPagina(
                paginaContenente(activeBubble.centro) ?? state.paginaAttiva,
              );
        final shift = animator.expandIfNeeded(
          activeBubble,
          pos,
          zoomScale: zoomScale,
          bounds: pageBounds,
        );
        bubbleExpanded =
            activeBubble.posizione != oldPosition ||
            activeBubble.larghezza != oldWidth ||
            activeBubble.altezza != oldHeight;
        if (bubbleExpanded) {
          animator.snapFrom(activeBubble);
        }
        if (shift != Offset.zero) {
          for (final p in state.strokeCorrente) {
            p.posizione += shift;
          }
          if (_emaPrecedente != null) {
            _emaPrecedente = _emaPrecedente! + shift;
          }
        }
      }
      if (bubbleExpanded || onLiveStrokeChanged == null) {
        onChanged();
      } else {
        onLiveStrokeChanged!();
      }
      return;
    }

    if (_gestoDito(evento)) {
      final start = _touchStart[evento.pointer];
      final moveThreshold = _maxTouchCount >= 2 ? 14.0 : 8.0;
      if (start != null &&
          (evento.localPosition - start).distance > moveThreshold) {
        _touchMoved = true;
        if (state.modoDito == ModoDito.niente &&
            _pendingParentBubbleDrag != null &&
            _pendingParentBubbleDragStart != null &&
            _mainTouchPointer == evento.pointer) {
          final bubble = _pendingParentBubbleDrag!;
          state.modoDito = ModoDito.spostaBolla;
          state.bollaGesto = bubble;
          state.offsetDrag = _pendingParentBubbleDragStart! - bubble.posizione;
          state.lastSelectedBubble = bubble;
          state.bollaSelezionataTastieraId = bubble.id;
          state.mediaSelezionatoId = null;
          state.mediaGesto = null;
          state.mediaDragOffset = null;
          _movingBubbleMedia = state.media
              .where((media) => media.parentBubbleId == bubble.id)
              .toList(growable: false);
          _pendingParentBubbleDrag = null;
          _pendingParentBubbleDragStart = null;
        } else if (state.modoDito == ModoDito.niente) {
          state.mediaGesto = null;
        }
        if (_pendingTextEditPointer == evento.pointer) {
          _pendingTextEditToggleId = null;
          _pendingTextEditPointer = null;
        }
        if (_longPressPointer == evento.pointer) {
          _longPressTimer?.cancel();
          _longPressTimer = null;
        }
      }
      if (state.modoDito == ModoDito.niente && dueDitaAttive) return;

      if (_mainTouchPointer != null && evento.pointer != _mainTouchPointer) {
        return;
      }

      final mondoPos = _bubbleMovePointerPosition(evento.localPosition);

      if (state.modoDito == ModoDito.spostaLasso &&
          state.lassoDragStart != null) {
        if (!_historyRecordedForActiveGesture) {
          state.recordHistory();
          _historyRecordedForActiveGesture = true;
        }
        final delta = _clampLassoMoveDelta(mondoPos - state.lassoDragStart!);
        for (final id in state.bolleSelezionate) {
          final idx = state.bolle.indexWhere((b) => b.id == id);
          if (idx < 0) continue;
          final orig = state.lassoDragOriginalPos[id];
          if (orig != null) {
            state.bolle[idx].posizione = orig + delta;
          }
        }
        if (state.bolleSelezionate.isNotEmpty) {
          state.markManualBubbleLayoutEdit();
        }

        for (int i = 0; i < state.strokeSelezionati.length; i++) {
          final original = state.lassoDragOriginalStrokes[i];
          final current = state.strokeSelezionati[i];
          for (int j = 0; j < current.punti.length; j++) {
            current.punti[j].posizione = original.punti[j].posizione + delta;
          }
        }

        // Drag/move selected strokes inside bubbles
        for (final entry in state.strokeSelezionatiInBolla.entries) {
          if (state.bolleSelezionate.contains(entry.key)) continue;
          final idx = state.bolle.indexWhere((b) => b.id == entry.key);
          if (idx < 0) continue;
          final originalList = state.lassoDragOriginalStrokesInBolla[entry.key];
          if (originalList != null) {
            for (int i = 0; i < entry.value.length; i++) {
              final original = originalList[i];
              final current = entry.value[i];
              for (int j = 0; j < current.punti.length; j++) {
                current.punti[j].posizione =
                    original.punti[j].posizione + delta;
              }
            }
          }
        }

        for (final entry in state.mediaOriginalPositions.entries) {
          final media = state.mediaById(entry.key);
          if (media != null) media.posizione = entry.value + delta;
        }

        onChanged();
        return;
      }

      if (state.modoDito == ModoDito.spostaMedia &&
          state.mediaGesto != null &&
          state.mediaDragOffset != null) {
        if (!_historyRecordedForActiveGesture) {
          state.recordHistory();
          _historyRecordedForActiveGesture = true;
        }
        final m = state.mediaGesto!;
        if (_pendingImageCropToggleId == m.id) {
          _pendingImageCropMoved = true;
          _imageTapArmedId = null;
        }
        if (m.kind == MediaObjectKind.image && m.inCropMode) {
          // in modalità ritaglia il drag sull'immagine sposta il pan, non l'immagine
          return;
        }
        var np = mondoPos - state.mediaDragOffset!;
        final parentBubble = state.bolle
            .where((bubble) => bubble.id == m.parentBubbleId)
            .firstOrNull;
        if (parentBubble != null) {
          np = _dentro(np, rectBolla(parentBubble), m);
        }
        if (state.document.formato != CanvasFormato.infinito) {
          final oldPosForPage = state.mediaOriginalPos ?? m.posizione;
          final page =
              paginaContenente(
                oldPosForPage + Offset(m.larghezza / 2, m.altezza / 2),
              ) ??
              state.paginaAttiva;
          final rectPage = rectPagina(page);
          np = _dentro(np, rectPage, m);
        }
        m.posizione = np;
        if (m.kind == MediaObjectKind.image) {
          onFrameChanged?.call();
        } else {
          onChanged();
        }
        return;
      } else if (state.modoDito == ModoDito.ridimensionaMedia &&
          state.mediaGesto != null &&
          state.mediaDragOffset != null) {
        if (!_historyRecordedForActiveGesture) {
          state.recordHistory();
          _historyRecordedForActiveGesture = true;
        }
        final m = state.mediaGesto!;
        if (_pendingImageCropToggleId == m.id) {
          _pendingImageCropMoved = true;
          _imageTapArmedId = null;
        }
        final oldW = state.mediaOriginalSize?.width ?? m.larghezza;
        final oldH = state.mediaOriginalSize?.height ?? m.altezza;
        final oldX = state.mediaOriginalPos?.dx ?? m.posizione.dx;
        final oldY = state.mediaOriginalPos?.dy ?? m.posizione.dy;

        final isLeft = state.mediaDragOffset!.dx < oldW / 2;
        final isTop = state.mediaDragOffset!.dy < oldH / 2;

        final deltaX = mondoPos.dx - (oldX + state.mediaDragOffset!.dx);
        final deltaY = mondoPos.dy - (oldY + state.mediaDragOffset!.dy);

        double newW = oldW + (isLeft ? -deltaX : deltaX);
        double newH = oldH + (isTop ? -deltaY : deltaY);

        if (m.kind == MediaObjectKind.image && !m.inCropMode) {
          const axisSnap = 14.0;
          final rawDW = (newW - oldW).abs();
          final rawDH = (newH - oldH).abs();
          if (rawDH < axisSnap && rawDW >= axisSnap) {
            newH = oldH;
          } else if (rawDW < axisSnap && rawDH >= axisSnap) {
            newW = oldW;
          } else if (oldW > 1 && oldH > 1) {
            final aspect = oldW / oldH;
            final diagW = (newW + newH * aspect) * 0.5;
            final diagH = diagW / aspect;
            if ((newW - diagW).abs() < 18.0 && (newH - diagH).abs() < 18.0) {
              newW = diagW;
              newH = diagH;
            }
          }
        }

        if (newW < 20.0) newW = 20.0;
        if (newH < 20.0) newH = 20.0;

        if (m.inCropMode &&
            m.cropRect != null &&
            state.cachedImages.containsKey(m.imagePath) &&
            _mediaOriginalCropRect != null) {
          final img = state.cachedImages[m.imagePath]!;
          final oldCropW = _mediaOriginalCropRect!.width;
          final oldCropH = _mediaOriginalCropRect!.height;
          final scaleX = oldCropW / oldW;
          final scaleY = oldCropH / oldH;

          double newCropW = newW * scaleX;
          double newCropH = newH * scaleY;
          double newCropLeft =
              _mediaOriginalCropRect!.left +
              (isLeft ? (oldCropW - newCropW) : 0);
          double newCropTop =
              _mediaOriginalCropRect!.top + (isTop ? (oldCropH - newCropH) : 0);

          if (newCropLeft < 0) {
            newCropW += newCropLeft;
            newCropLeft = 0;
          }
          if (newCropTop < 0) {
            newCropH += newCropTop;
            newCropTop = 0;
          }
          if (newCropLeft + newCropW > img.width) {
            newCropW = img.width.toDouble() - newCropLeft;
          }
          if (newCropTop + newCropH > img.height) {
            newCropH = img.height.toDouble() - newCropTop;
          }

          newW = newCropW / scaleX;
          newH = newCropH / scaleY;
          double newX = oldX + (isLeft ? (oldW - newW) : 0);
          double newY = oldY + (isTop ? (oldH - newH) : 0);

          m.larghezza = newW;
          m.altezza = newH;
          m.posizione = _clampMediaPos(Offset(newX, newY), newW, newH);
          m.cropRect = Rect.fromLTWH(
            newCropLeft,
            newCropTop,
            newCropW,
            newCropH,
          );
        } else {
          double newX = oldX + (isLeft ? (oldW - newW) : 0);
          double newY = oldY + (isTop ? (oldH - newH) : 0);

          if (m.kind == MediaObjectKind.circle) {
            final side = math.max(newW, newH);
            newW = side;
            newH = side;
            newX = oldX + (isLeft ? (oldW - side) : 0);
            newY = oldY + (isTop ? (oldH - side) : 0);
          }

          final scaleX = newW / math.max(oldW, 1.0);
          final scaleY = newH / math.max(oldH, 1.0);

          m.larghezza = newW;
          m.altezza = newH;
          m.posizione = _clampMediaPos(Offset(newX, newY), newW, newH);
          if (m.pathPoints.isNotEmpty) {
            m.pathPoints = m.pathPoints
                .map((p) => Offset(p.dx * scaleX, p.dy * scaleY))
                .toList();
          }
        }
        if (m.kind == MediaObjectKind.image) {
          onFrameChanged?.call();
        } else {
          onChanged();
        }
        return;
      }

      if (state.modoDito == ModoDito.spostaBolla &&
          state.bollaGesto != null &&
          state.offsetDrag != null) {
        if (state.strumentoAttivo == Strumento.ancora &&
            state.bollaGesto != null &&
            _touchMoved &&
            state.bollaInCreazione == null) {
          state.recordHistory();
          _historyRecordedForActiveGesture = true;
          final sorgente = state.bollaGesto!;
          final nuova = Bolla(
            id: const Uuid().v4(),
            posizione: Offset(mondoPos.dx - 110, mondoPos.dy - 65),
          );
          state.bollaSorgenteConnessione = sorgente;
          state.bollaInCreazione = nuova;
          state.latoNuovaBolla = sorgente.latoVerso(mondoPos);
          state.modoDito = ModoDito.nuovaBolla;
          state.offsetDrag = null;
          onChanged();
          return;
        }
        if (!_historyRecordedForActiveGesture) {
          state.recordHistory();
          _historyRecordedForActiveGesture = true;
        }
        var np = _clampBubbleToPage(mondoPos - state.offsetDrag!);
        final delta = np - state.bollaGesto!.posizione;
        state.bollaGesto!.posizione = np;
        for (final m in _movingBubbleMedia) {
          m.posizione += delta;
        }
        state.markManualBubbleLayoutEdit();
        (onFrameChanged ?? onChanged)();
        return;
      } else if (state.modoDito == ModoDito.ridimensiona &&
          state.bollaGesto != null &&
          state.offsetDrag != null) {
        if (!_historyRecordedForActiveGesture) {
          state.recordHistory();
          _historyRecordedForActiveGesture = true;
        }
        final bolla = state.bollaGesto!;
        final originalPos = _originalBollaPos ?? bolla.posizione;
        final originalSize =
            _originalBollaSize ?? Size(bolla.larghezza, bolla.altezza);
        late Offset newPos;
        late double newW;
        late double newH;
        if (_ridimensionaDaTopLeft && _ridimensionaAnchorBottomRight != null) {
          final anchor = _ridimensionaAnchorBottomRight!;
          final newTopLeft = mondoPos - state.offsetDrag!;
          newW = (anchor.dx - newTopLeft.dx).clamp(80.0, 2000.0);
          newH = (anchor.dy - newTopLeft.dy).clamp(60.0, 2000.0);
          newPos = Offset(anchor.dx - newW, anchor.dy - newH);
        } else {
          newPos = originalPos;
          newW = (mondoPos.dx - originalPos.dx + state.offsetDrag!.dx).clamp(
            80.0,
            2000.0,
          );
          newH = (mondoPos.dy - originalPos.dy + state.offsetDrag!.dy).clamp(
            60.0,
            2000.0,
          );
        }
        if (state.document.formato != CanvasFormato.infinito) {
          final page =
              paginaContenente(
                originalPos +
                    Offset(originalSize.width / 2, originalSize.height / 2),
              ) ??
              state.paginaAttiva;
          final pageRect = rectPagina(page);
          if (_ridimensionaDaTopLeft &&
              _ridimensionaAnchorBottomRight != null) {
            final anchor = _ridimensionaAnchorBottomRight!;
            newW = newW.clamp(80.0, math.max(80.0, anchor.dx - pageRect.left));
            newH = newH.clamp(60.0, math.max(60.0, anchor.dy - pageRect.top));
            newPos = Offset(anchor.dx - newW, anchor.dy - newH);
          } else {
            newW = newW.clamp(
              80.0,
              math.max(80.0, pageRect.right - originalPos.dx),
            );
            newH = newH.clamp(
              60.0,
              math.max(60.0, pageRect.bottom - originalPos.dy),
            );
            newPos = originalPos;
          }
        }
        final sx = newW / originalSize.width;
        final sy = newH / originalSize.height;
        bolla.posizione = newPos;
        bolla.larghezza = newW;
        bolla.altezza = newH;
        final originalStrokes = _originalBubbleResizeStrokes;
        if (originalStrokes != null) {
          for (
            var i = 0;
            i < bolla.strokes.length && i < originalStrokes.length;
            i++
          ) {
            final target = bolla.strokes[i];
            final original = originalStrokes[i];
            for (
              var j = 0;
              j < target.punti.length && j < original.punti.length;
              j++
            ) {
              target.punti[j].posizione = Offset(
                original.punti[j].posizione.dx * sx,
                original.punti[j].posizione.dy * sy,
              );
            }
          }
        }
        final originalPins = _originalBubbleResizePins;
        if (originalPins != null) {
          bolla.spilliRelativi = originalPins
              .map((p) => Offset(p.dx * sx, p.dy * sy))
              .toList();
        }
        for (final m in state.media.where(
          (m) => m.parentBubbleId == bolla.id,
        )) {
          final original = _originalBubbleChildMedia[m.id];
          if (original == null) continue;
          final local = original.pos - originalPos;
          m.posizione = newPos + Offset(local.dx * sx, local.dy * sy);
          m.larghezza = math.max(1.0, original.size.width * sx);
          m.altezza = math.max(1.0, original.size.height * sy);
          m.fontSize = original.fontSize * math.min(sx, sy);
          if (original.pathPoints.isNotEmpty) {
            m.pathPoints = original.pathPoints
                .map((p) => Offset(p.dx * sx, p.dy * sy))
                .toList();
          }
        }
        state.markManualBubbleLayoutEdit();
        animator.snapFrom(bolla);
        onChanged();
        return;
      } else if (state.modoDito == ModoDito.nuovaBolla &&
          state.bollaInCreazione != null &&
          state.bollaGesto != null &&
          state.latoNuovaBolla != null) {
        if (!_historyRecordedForActiveGesture) {
          state.recordHistory();
          _historyRecordedForActiveGesture = true;
        }
        var np = _posizioneNuovaBolla(
          mondoPos,
          state.latoNuovaBolla!,
          state.bollaGesto!,
        );
        if (state.document.formato != CanvasFormato.infinito) {
          final rectPage = rectPagina(state.paginaAttiva);
          np = Offset(
            np.dx.clamp(
              rectPage.left,
              math.max(
                rectPage.left,
                rectPage.right - state.bollaInCreazione!.larghezza,
              ),
            ),
            np.dy.clamp(
              rectPage.top,
              math.max(
                rectPage.top,
                rectPage.bottom - state.bollaInCreazione!.altezza,
              ),
            ),
          );
        }
        state.bollaInCreazione!.posizione = np;
        onChanged();
        return;
      }
    }
  }

  Offset _clampBubbleToPage(Offset position) {
    if (state.document.formato == CanvasFormato.infinito) return position;
    final page = rectPagina(state.paginaAttiva);
    final bubble = state.bollaGesto!;
    return Offset(
      position.dx.clamp(
        page.left,
        math.max(page.left, page.right - bubble.larghezza),
      ),
      position.dy.clamp(
        page.top,
        math.max(page.top, page.bottom - bubble.altezza),
      ),
    );
  }
}
