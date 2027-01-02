import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/gestures.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show HardwareKeyboard;

import '../models/canvas_tool.dart';
import '../models/note_document.dart';
import '../models/stroke.dart';
import '../models/media_object.dart';
import 'arrow_router.dart';
import 'canvas_state.dart';
import 'bubble_animator.dart';
import 'stroke_smoother.dart';
import '../services/document_session.dart';
import '../services/screen_capture.dart';
import 'package:uuid/uuid.dart';

part 'gesti/secchiello.dart';
part 'gesti/gomma.dart';
part 'gesti/collegamenti.dart';
part 'gesti/pressione.dart';
part 'gesti/lasso.dart';
part 'gesti/movimento.dart';
part 'gesti/rilascio.dart';

class CanvasGestures {
  static const Offset _canvasInset = Offset(80, 80);

  final CanvasState state;
  final BubbleAnimator animator;
  final DocumentSession session;
  final VoidCallback onChanged;
  final VoidCallback? onFrameChanged;

  final Map<int, Offset> _touchStart = {};
  final Map<int, Offset> _touchPointerPositions = {};
  final Map<int, Offset> _touchPointerDownPositions = {};
  final Map<int, String?> _touchPointerBubbleIds = {};
  final Map<int, bool> _touchStartedOnBubble = {};
  final Map<int, bool> _touchStartedOnCanvas = {};
  DateTime? _touchGestureStart;
  int _maxTouchCount = 0;
  bool _touchMoved = false;
  bool _twoFingerBubbleMove = false;
  bool _manualTouchPan = false;
  final Set<int> _manualPanPointers = {};
  Offset? _manualPanLastCenter;
  bool _downHitBubble = false;
  bool _downHitMedia = false;

  int? _mainTouchPointer;
  int? _directImageResizePointer;
  int? _lassoResizePointer;
  int? _pipettePointer;
  final Set<int> _studioFingerPointers = {};
  bool _studioFingerPanActive = false;
  int? _lassoRotatePointer;
  Offset? _lassoRotateCenter;
  double? _lassoRotateStartAngle;
  List<Stroke> _lassoRotateOriginalGlobal = [];
  Map<String, List<Stroke>> _lassoRotateOriginalInBolla = {};
  Map<String, ({Offset pos, Size size, List<Offset> path, double rotation})>
  _lassoRotateOriginalMedia = {};
  int? _lassoMovePointer;
  int? _lassoOutsideTapPointer;
  Offset? _lassoOutsideTapStart;
  bool _lassoOutsideTapMoved = false;
  int? _bubbleMenuHoldPointer;
  Offset? _bubbleMenuHoldStart;
  Timer? _bubbleMenuHoldTimer;
  Size? _originalBollaSize;
  bool _historyRecordedForActiveGesture = false;
  Rect? _lassoMoveOriginalBounds;
  bool _ridimensionaDaTopLeft = false;
  Offset? _ridimensionaAnchorBottomRight;
  Offset? _originalBollaPos;
  List<MediaObject> _movingBubbleMedia = const [];

  Timer? _longPressTimer;
  int? _longPressPointer;
  Timer? _lassoHoldTimer;
  DateTime? _lastMediaTap;
  String? _lastMediaTapId;
  int _textTapCount = 0;
  String? _pendingImageCropToggleId;
  bool _pendingImageCropMoved = false;
  Offset? _pendingImageCropToggleStart;
  Bolla? _pendingParentBubbleDrag;
  Offset? _pendingParentBubbleDragStart;
  String? _pendingTextEditToggleId;
  int? _pendingTextEditPointer;
  String? _pendingAttachedMediaTapId;
  int? _pendingAttachedMediaTapPointer;
  Offset? _pendingAttachedMediaTapStart;
  DateTime? _pendingAttachedMediaTapTime;
  String? _imageTapArmedId;
  Rect? _mediaOriginalCropRect;
  Bolla? _pinDragBubble;
  int? _pinDragIndex;
  int? _pinDragPointer;
  bool _pinMoved = false;
  Timer? _pinHoldTimer;
  Offset? _pinStartPos;
  MediaObject? _vertexDragShape;
  int? _vertexDragIndex;
  Offset? _vertexDragOrigin;
  int? _vertexDragPointer;

  int? _testoSelPointer;

  // creazione casella di testo con drag
  int? _testoCreazionePointer;
  Offset? _testoCreazioneStart;

  int? _tabellaCreazionePointer;
  Offset? _tabellaCreazioneStart;

  Offset? _emaPrecedente;
  double get _emaAlpha =>
      (0.92 - state.arrotondamentoPennino * 0.27).clamp(0.65, 0.92);

  bool _pennaHaMosso = false;
  int? _pointerDisegnoAttivo;
  Stroke? _activeGlobalEraser;
  final Map<String, Stroke> _activeBubbleErasers = {};
  final VoidCallback? onLiveStrokeChanged;
  bool _disposed = false;

  CanvasGestures({
    required this.state,
    required this.animator,
    required this.session,
    required this.onChanged,
    this.onFrameChanged,
    this.onLiveStrokeChanged,
  });

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _bubbleMenuHoldTimer?.cancel();
    _longPressTimer?.cancel();
    _lassoHoldTimer?.cancel();
    _pinHoldTimer?.cancel();
  }

  void _clearMediaSelection() {
    for (final m in state.document.media) {
      m.inCropMode = false;
    }
    state.mediaSelezionatoId = null;
    _imageTapArmedId = null;
  }

  Offset toWorld(Offset screenPos) {
    final inv = Matrix4.inverted(state.transformation.value);
    return MatrixUtils.transformPoint(inv, screenPos) - _canvasInset;
  }

  Bolla? bollaContenente(Offset mondoPos, {bool suQualsiasiPagina = false}) {
    for (final b in state.bolle.reversed) {
      if (rectBolla(b).contains(mondoPos)) {
        if (!suQualsiasiPagina &&
            state.document.formato != CanvasFormato.infinito) {
          final rectPage = rectPagina(state.paginaAttiva);
          if (!rectPage.contains(b.centro)) {
            continue;
          }
        }
        return b;
      }
    }
    return null;
  }

  MediaObject? mediaContenente(Offset mondoPos, {String? ignoreMediaId}) {
    for (final m in state.media.reversed) {
      if (m.id == ignoreMediaId) continue;
      final rect = Rect.fromLTWH(
        m.posizione.dx,
        m.posizione.dy,
        m.larghezza,
        m.altezza,
      );
      if (rect.contains(_mediaLocalPoint(m, mondoPos))) return m;
    }
    return null;
  }

  double _pinHitRadiusWorld() {
    final scale = state.transformation.value.getMaxScaleOnAxis().clamp(
      0.05,
      50.0,
    );
    return (24.0 / scale).clamp(12.0, 480.0);
  }

  Offset _mediaLocalPoint(MediaObject media, Offset worldPosition) {
    final center =
        media.posizione + Offset(media.larghezza / 2, media.altezza / 2);
    final delta = worldPosition - center;
    final c = math.cos(-media.rotationRadians);
    final s = math.sin(-media.rotationRadians);
    return center +
        Offset(delta.dx * c - delta.dy * s, delta.dx * s + delta.dy * c);
  }

  void _toggleCrop(MediaObject m) {
    if (m.imagePath.isEmpty) return;
    if (m.inCropMode) {
      m.inCropMode = false;
      return;
    }
    if (!state.cachedImages.containsKey(m.imagePath)) return;
    final img = state.cachedImages[m.imagePath]!;
    if (m.cropRect == null) {
      final targetRatio = m.larghezza / math.max(m.altezza, 1.0);
      final srcW = img.width.toDouble();
      final srcH = img.height.toDouble();
      double cropW = srcW;
      double cropH = srcH;
      if (srcW / srcH > targetRatio) {
        cropW = srcH * targetRatio;
      } else {
        cropH = srcW / targetRatio;
      }
      m.cropRect = Rect.fromLTWH(
        (srcW - cropW) / 2,
        (srcH - cropH) / 2,
        cropW,
        cropH,
      );
    }
    m.inCropMode = true;
  }

  Color? sampleColorForCustomPicker(
    Offset globalPosition,
    RenderBox? canvasRenderBox,
  ) {
    if (canvasRenderBox == null) return null;
    final localPos = canvasRenderBox.globalToLocal(globalPosition);
    final mondoPos = toWorld(localPos);
    return _sampleColorAt(mondoPos);
  }

  Offset _clampMediaPos(Offset pos, double w, double h) {
    if (state.document.formato == CanvasFormato.infinito) return pos;
    final page =
        paginaContenente(Offset(pos.dx + w / 2, pos.dy + h / 2)) ??
        state.paginaAttiva;
    final r = rectPagina(page);
    return Offset(
      pos.dx.clamp(r.left, math.max(r.left, r.right - w)),
      pos.dy.clamp(r.top, math.max(r.top, r.bottom - h)),
    );
  }

  int _charIndexForTesto(MediaObject m, Offset localPos) {
    final tp = TextPainter(
      text: TextSpan(
        text: m.testo,
        style: TextStyle(
          fontSize: m.fontSize,
          fontWeight: m.testoGrassetto ? FontWeight.bold : FontWeight.normal,
          fontStyle: m.testoCorsivo ? FontStyle.italic : FontStyle.normal,
        ),
      ),
      textAlign: m.testoAllineamento,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: m.larghezza);
    final pos = tp.getPositionForOffset(localPos);
    return pos.offset.clamp(0, m.testo.length);
  }

  bool _isMediaResizeHandle(MediaObject m, Offset mondoPos) {
    if (state.modalitaStudio) return false;
    final r = Rect.fromLTWH(
      m.posizione.dx,
      m.posizione.dy,
      m.larghezza,
      m.altezza,
    );
    mondoPos = _mediaLocalPoint(m, mondoPos);
    final zoom = state.transformation.value.getMaxScaleOnAxis().clamp(
      0.05,
      50.0,
    );
    if (m.kind == MediaObjectKind.testo || m.kind == MediaObjectKind.image) {
      final screenHitRadius = m.inCropMode || m.parentBubbleId != null
          ? 56.0
          : 36.0;
      final hr = (screenHitRadius / zoom).clamp(4.0, 1200.0);
      return (mondoPos - r.topRight).distance <= hr ||
          (mondoPos - r.bottomLeft).distance <= hr;
    }

    final isTestoOTabella = m.kind == MediaObjectKind.tabella;
    final hr = ((isTestoOTabella ? 34.0 : 28.0) / zoom).clamp(20.0, 240.0);

    final points = <Offset>[];
    switch (m.kind) {
      case MediaObjectKind.line:
        final p0 = m.pathPoints.isNotEmpty
            ? r.topLeft + m.pathPoints.first
            : r.topLeft;
        final p1 = m.pathPoints.length > 1
            ? r.topLeft + m.pathPoints[1]
            : r.bottomRight;
        points.addAll([
          p0,
          Offset((p0.dx + p1.dx) / 2, (p0.dy + p1.dy) / 2),
          p1,
        ]);
        break;
      case MediaObjectKind.curve:
        final pts = m.pathPoints.isNotEmpty
            ? m.pathPoints.map((p) => r.topLeft + p).toList()
            : [r.topLeft, r.center, r.bottomRight];
        points.addAll([pts.first, pts[pts.length ~/ 2], pts.last]);
        break;
      default:
        if (m.kind == MediaObjectKind.image) {
          points.addAll([r.topLeft, r.topRight, r.bottomLeft, r.bottomRight]);
        } else {
          points.addAll([r.topLeft, r.topRight, r.bottomLeft, r.bottomRight]);
        }
        break;
    }

    for (final pt in points) {
      if ((mondoPos - pt).distance <= hr) return true;
    }
    return false;
  }

  void _beginMediaResizeGesture(
    MediaObject media,
    PointerDownEvent event,
    Offset worldPosition,
  ) {
    _mainTouchPointer = event.pointer;
    _directImageResizePointer = event.pointer;
    if (_isTouchLike(event.kind)) {
      if (state.tocchiAttivi.isEmpty) {
        _touchGestureStart = DateTime.now();
        _maxTouchCount = 1;
        _touchMoved = false;
        _downHitBubble = false;
        _downHitMedia = true;
      }
      state.tocchiAttivi.add(event.pointer);
    }
    _touchStart[event.pointer] = event.localPosition;
    _downHitMedia = true;
    state.modoDito = ModoDito.ridimensionaMedia;
    state.mediaGesto = media;
    state.mediaOriginalSize = Size(media.larghezza, media.altezza);
    state.mediaOriginalPos = media.posizione;
    state.mediaDragOffset =
        _mediaLocalPoint(media, worldPosition) - media.posizione;
    _mediaOriginalCropRect = media.cropRect;
    _touchMoved = false;
    onChanged();
  }

  void _finishDirectImageResize() {
    final media = state.mediaGesto;
    if (media?.kind == MediaObjectKind.image && media!.inCropMode) {
      media.inCropMode = false;
    }
    state.modoDito = ModoDito.niente;
    state.mediaGesto = null;
    state.mediaDragOffset = null;
    state.mediaOriginalPos = null;
    state.mediaOriginalSize = null;
    _mediaOriginalCropRect = null;
    _mainTouchPointer = null;
    _directImageResizePointer = null;
    _historyRecordedForActiveGesture = false;
    onChanged();
  }

  bool _isTextMoveHandle(MediaObject m, Offset mondoPos) {
    // Il testo si sposta trascinandolo dall'interno; il bordo in basso a
    // destra non è più una maniglia dedicata.
    return false;
  }

  Rect rectBolla(Bolla b) =>
      Rect.fromLTWH(b.posizione.dx, b.posizione.dy, b.larghezza, b.altezza);

  bool get strumentoGomma =>
      state.strumentoAttivo == Strumento.gomma ||
      state.strumentoAttivo == Strumento.gommaEvidenziatore;

  bool get strumentoGommaVisiva =>
      strumentoGomma || state.strumentoAttivo == Strumento.eliminaConnessione;

  bool get dueDitaAttive => state.tocchiAttivi.length >= 2;

  bool get manualTouchPan => _manualTouchPan;

  bool _isTouchLike(PointerDeviceKind kind) {
    return kind == PointerDeviceKind.touch || kind == PointerDeviceKind.unknown;
  }

  bool _gestoDito(PointerEvent evento) =>
      _isTouchLike(evento.kind) ||
      state.tocchiAttivi.contains(evento.pointer) ||
      _directImageResizePointer == evento.pointer ||
      _lassoMovePointer == evento.pointer;

  Offset _bubbleMovePointerPosition(Offset fallback) {
    if (_twoFingerBubbleMove && state.tocchiAttivi.length >= 2) {
      final positions = [
        for (final pointer in state.tocchiAttivi)
          ?_touchPointerPositions[pointer],
      ];
      if (positions.length >= 2) {
        final center =
            positions.fold<Offset>(
              Offset.zero,
              (sum, position) => sum + position,
            ) /
            positions.length.toDouble();
        return toWorld(center);
      }
    }
    return toWorld(fallback);
  }

  void _forgetTouchPointer(int pointer) {
    _touchPointerPositions.remove(pointer);
    _touchPointerDownPositions.remove(pointer);
    _touchPointerBubbleIds.remove(pointer);
  }

  void _clearPendingAttachedMediaTap() {
    _pendingAttachedMediaTapId = null;
    _pendingAttachedMediaTapPointer = null;
    _pendingAttachedMediaTapStart = null;
    _pendingAttachedMediaTapTime = null;
  }

  void _beginTwoFingerBubbleMove(
    int firstPointer,
    int secondPointer,
    Bolla bubble,
  ) {
    _longPressTimer?.cancel();
    _longPressTimer = null;
    _pinHoldTimer?.cancel();
    _pinHoldTimer = null;
    _pinDragBubble = null;
    _pinDragIndex = null;
    _pinDragPointer = null;
    _pinMoved = false;
    _vertexDragShape = null;
    _vertexDragIndex = null;
    _vertexDragOrigin = null;
    _vertexDragPointer = null;
    _testoSelPointer = null;
    state.clearTestoSelezione();
    _bubbleMenuHoldTimer?.cancel();
    _bubbleMenuHoldTimer = null;
    _bubbleMenuHoldPointer = null;
    _bubbleMenuHoldStart = null;
    state.pennaAttiva = false;
    _pointerDisegnoAttivo = null;
    _emaPrecedente = null;
    state.strokeCorrente = [];
    state.bollaAttiva = null;
    state.posizioneGomma = null;
    state.modoDito = ModoDito.spostaBolla;
    state.bollaGesto = bubble;
    state.mediaGesto = null;
    state.mediaDragOffset = null;
    state.lastSelectedBubble = bubble;
    state.bollaSelezionataTastieraId = bubble.id;
    _twoFingerBubbleMove = true;
    _mainTouchPointer = null;
    state.tocchiAttivi
      ..add(firstPointer)
      ..add(secondPointer);
    for (final pointer in [firstPointer, secondPointer]) {
      final down = _touchPointerDownPositions[pointer];
      if (down != null) _touchStart[pointer] = down;
      _touchStartedOnBubble[pointer] = true;
      _touchStartedOnCanvas[pointer] = true;
    }
    _maxTouchCount = math.max(_maxTouchCount, 2);
    _touchMoved = false;
    final first = _touchPointerPositions[firstPointer];
    final second = _touchPointerPositions[secondPointer];
    final center = first != null && second != null
        ? (first + second) / 2
        : _touchPointerPositions[secondPointer] ?? Offset.zero;
    state.offsetDrag = toWorld(center) - bubble.posizione;
    _movingBubbleMedia = state.media
        .where((media) => media.parentBubbleId == bubble.id)
        .toList(growable: false);
    onChanged();
  }

  void _beginManualTouchPan(Iterable<int> pointers) {
    _longPressTimer?.cancel();
    _longPressTimer = null;
    _bubbleMenuHoldTimer?.cancel();
    _bubbleMenuHoldTimer = null;
    _bubbleMenuHoldPointer = null;
    _bubbleMenuHoldStart = null;
    _twoFingerBubbleMove = false;
    _manualTouchPan = true;
    _manualPanPointers
      ..clear()
      ..addAll(pointers);
    _maxTouchCount = math.max(_maxTouchCount, _manualPanPointers.length);
    _touchGestureStart ??= DateTime.now();
    state.pennaAttiva = false;
    _pointerDisegnoAttivo = null;
    _emaPrecedente = null;
    state.strokeCorrente = [];
    state.bollaAttiva = null;
    state.posizioneGomma = null;
    state.modoDito = ModoDito.niente;
    state.bollaGesto = null;
    state.offsetDrag = null;
    state.mediaGesto = null;
    state.mediaDragOffset = null;
    state.bollaInCreazione = null;
    state.latoNuovaBolla = null;
    state.spilloPartenzaNuovaBollaIndex = null;
    _testoCreazionePointer = null;
    _testoCreazioneStart = null;
    _tabellaCreazionePointer = null;
    _tabellaCreazioneStart = null;
    state.testoCreazionePreview = null;
    _mainTouchPointer = null;
    _movingBubbleMedia = const [];
    state.tocchiAttivi
      ..clear()
      ..addAll(_manualPanPointers);
    final positions = _manualPanPointers
        .map((pointer) => _touchPointerPositions[pointer])
        .whereType<Offset>()
        .toList(growable: false);
    _manualPanLastCenter = positions.isEmpty
        ? null
        : positions.reduce((a, b) => a + b) / positions.length.toDouble();
    if (state.modalitaStudio && state.scritturaColDito) {
      _studioFingerPointers
        ..clear()
        ..addAll(_manualPanPointers);
      _studioFingerPanActive = true;
      state.laserStudioPosizione = null;
    }
    onChanged();
  }

  void _updateManualTouchPan() {
    final positions = _manualPanPointers
        .map((pointer) => _touchPointerPositions[pointer])
        .whereType<Offset>()
        .toList(growable: false);
    if (positions.isEmpty) return;
    final center =
        positions.reduce((a, b) => a + b) / positions.length.toDouble();
    final previous = _manualPanLastCenter;
    if (!_touchMoved) {
      _touchMoved = _manualPanPointers.any((pointer) {
        final start = _touchPointerDownPositions[pointer];
        final current = _touchPointerPositions[pointer];
        return start != null &&
            current != null &&
            (current - start).distance > 14;
      });
      if (!_touchMoved) return;
    }
    _manualPanLastCenter = center;
    if (previous == null) return;
    final delta = center - previous;
    if (delta == Offset.zero) return;
    final matrix = Matrix4.copy(state.transformation.value);
    matrix.storage[12] += delta.dx;
    matrix.storage[13] += delta.dy;
    state.transformation.value = matrix;
  }

  // id della casella di testo già selezionata toccata di nuovo
  String? _testoTapEditId;
  String? _textMediaIgnoredOnNextPointerDown;

  void ignoreTextMediaOnNextPointerDown(String mediaId) {
    _textMediaIgnoredOnNextPointerDown = mediaId;
  }

  // casella di testo sotto il punto, con priorità alla casella già selezionata
  MediaObject? _mediaSotto(Offset mondoPos, {String? ignoreMediaId}) {
    final selected = state.mediaById(state.mediaSelezionatoId ?? '');
    if (selected != null &&
        selected.id != ignoreMediaId &&
        (selected.kind == MediaObjectKind.polygon ||
            selected.kind == MediaObjectKind.polyline) &&
        _distanceToShape(selected, mondoPos) <= 14) {
      return selected;
    }
    final selId = state.mediaSelezionatoId;
    if (selId != null && !state.modalitaStudio) {
      final sel = state.mediaById(selId);
      if (sel != null &&
          (sel.kind == MediaObjectKind.testo ||
              sel.kind == MediaObjectKind.image) &&
          (_isMediaResizeHandle(sel, mondoPos) ||
              _isTextMoveHandle(sel, mondoPos))) {
        return sel;
      }
    }
    final hit = mediaContenente(mondoPos, ignoreMediaId: ignoreMediaId);
    if (hit != null &&
        (hit.kind == MediaObjectKind.polygon ||
            hit.kind == MediaObjectKind.polyline) &&
        _distanceToShape(hit, mondoPos) > 14) {
      return null;
    }
    return hit;
  }

  double _distanceToShape(MediaObject shape, Offset point) {
    if (shape.pathPoints.length < 2) return double.infinity;
    final points = shape.pathPoints.map((p) => p + shape.posizione).toList();
    var best = double.infinity;
    final count = shape.kind == MediaObjectKind.polygon
        ? points.length
        : points.length - 1;
    for (var i = 0; i < count; i++) {
      final a = points[i];
      final b = points[(i + 1) % points.length];
      final ab = b - a;
      final t =
          (((point - a).dx * ab.dx + (point - a).dy * ab.dy) /
                  math.max(ab.distanceSquared, 0.001))
              .clamp(0.0, 1.0);
      best = math.min(best, (point - (a + ab * t)).distance);
    }
    return best;
  }

  // vero se il puntatore e il tasto destro del mouse
  bool _isRightClick(PointerEvent evento) {
    if (evento.kind != PointerDeviceKind.mouse) return false;
    if (defaultTargetPlatform != TargetPlatform.android) return false;
    return (evento.buttons & kSecondaryMouseButton) != 0 ||
        (_pointerDisegnoAttivo != null &&
            evento.pointer == _pointerDisegnoAttivo);
  }

  // vero se si tratta di uno stilo reale OPPURE di un click destro del mouse
  bool _isStylusOrRightClick(PointerEvent evento) =>
      evento.kind == PointerDeviceKind.stylus ||
      evento.kind == PointerDeviceKind.invertedStylus ||
      _isRightClick(evento);

  bool get isDrawingTool {
    return state.strumentoAttivo == Strumento.penna ||
        state.strumentoAttivo == Strumento.evidenziatore ||
        state.strumentoAttivo == Strumento.gomma ||
        state.strumentoAttivo == Strumento.gommaEvidenziatore ||
        state.strumentoAttivo == Strumento.eliminaBolla ||
        state.strumentoAttivo == Strumento.eliminaConnessione ||
        state.strumentoAttivo == Strumento.lasso;
  }

  Offset? paginaContenente(Offset mondoPos) {
    if (state.document.formato == CanvasFormato.infinito) return null;
    final baseSize = state.document.pageSize;
    final gap = NoteDocument.gapPagine;
    for (final p in state.document.pagine) {
      final rect = Rect.fromLTWH(
        p.dx * (baseSize.width + gap),
        p.dy * (baseSize.height + gap),
        baseSize.width,
        baseSize.height,
      );
      if (rect.contains(mondoPos)) {
        return p;
      }
    }
    return null;
  }

  Rect rectPagina(Offset p) {
    final baseSize = state.document.pageSize;
    final gap = NoteDocument.gapPagine;
    return Rect.fromLTWH(
      p.dx * (baseSize.width + gap),
      p.dy * (baseSize.height + gap),
      baseSize.width,
      baseSize.height,
    );
  }

  Offset clampToPage(Offset pos, Offset page) {
    final rect = rectPagina(page);
    return Offset(
      pos.dx.clamp(rect.left, rect.right),
      pos.dy.clamp(rect.top, rect.bottom),
    );
  }

  double get raggioGomma => state.spessoreGomma / 2.0;

  Offset _ema(Offset n, Offset p) => Offset(
    _emaAlpha * n.dx + (1 - _emaAlpha) * p.dx,
    _emaAlpha * n.dy + (1 - _emaAlpha) * p.dy,
  );

  ({ModoDito modo, LatoBolla? lato, int? spilloIndex}) _tipoInterazione(
    Bolla bolla,
    Offset local,
  ) {
    final scale = state.transformation.value.getMaxScaleOnAxis().clamp(
      0.05,
      50.0,
    );
    final pinHitRadius = _pinHitRadiusWorld();
    for (var pinIndex = 0; pinIndex < bolla.spilliRelativi.length; pinIndex++) {
      final spillo = bolla.spilliRelativi[pinIndex];
      if ((spillo - local).distance <= pinHitRadius) {
        final lato = bolla.latoVerso(bolla.posizione + local);
        return (modo: ModoDito.nuovaBolla, lato: lato, spilloIndex: pinIndex);
      }
    }

    final proporzionaleScale = 25.0 / scale;
    final proporzionaleDimensione =
        math.min(bolla.larghezza, bolla.altezza) * 0.15;
    final zonaBordo = math.min(
      math.max(proporzionaleScale, proporzionaleDimensione),
      40.0,
    );
    final zonaAngolo = zonaBordo * 1.5;

    final w = bolla.larghezza;
    final h = bolla.altezza;

    if ((local.dx > w - zonaAngolo && local.dy > h - zonaAngolo) ||
        (local.dx < zonaAngolo && local.dy < zonaAngolo)) {
      return (modo: ModoDito.ridimensiona, lato: null, spilloIndex: null);
    }
    if (local.dx <= zonaBordo &&
        local.dy > zonaAngolo &&
        local.dy < h - zonaAngolo) {
      return (
        modo: ModoDito.nuovaBolla,
        lato: LatoBolla.sinistro,
        spilloIndex: null,
      );
    }
    if (local.dx >= w - zonaAngolo &&
        local.dy > zonaAngolo &&
        local.dy < h - zonaAngolo) {
      return (
        modo: ModoDito.nuovaBolla,
        lato: LatoBolla.destro,
        spilloIndex: null,
      );
    }
    if (local.dy <= zonaBordo &&
        local.dx > zonaAngolo &&
        local.dx < w - zonaAngolo) {
      return (
        modo: ModoDito.nuovaBolla,
        lato: LatoBolla.sopra,
        spilloIndex: null,
      );
    }
    if (local.dy >= h - zonaBordo &&
        local.dx > zonaAngolo &&
        local.dx < w - zonaAngolo) {
      return (
        modo: ModoDito.nuovaBolla,
        lato: LatoBolla.basso,
        spilloIndex: null,
      );
    }
    return (modo: ModoDito.spostaBolla, lato: null, spilloIndex: null);
  }

  Offset _posizioneNuovaBolla(Offset dito, LatoBolla lato, Bolla sorgente) {
    const gap = 16.0;
    final w = sorgente.larghezza;
    final h = sorgente.altezza;
    switch (lato) {
      case LatoBolla.sopra:
        return Offset(dito.dx - w / 2, dito.dy - h - gap);
      case LatoBolla.basso:
        return Offset(dito.dx - w / 2, dito.dy + gap);
      case LatoBolla.sinistro:
        return Offset(dito.dx - w - gap, dito.dy - h / 2);
      case LatoBolla.destro:
        return Offset(dito.dx + gap, dito.dy - h / 2);
    }
  }

  void annullaGestureDito() {
    state.modoDito = ModoDito.niente;
    state.bollaGesto = null;
    state.offsetDrag = null;
    state.bollaInCreazione = null;
    state.latoNuovaBolla = null;
    state.spilloPartenzaNuovaBollaIndex = null;
    _originalBollaSize = null;
    state.mediaGesto = null;
    state.mediaDragOffset = null;
    _mainTouchPointer = null;
    _movingBubbleMedia = const [];
    _pendingImageCropToggleId = null;
    _pendingImageCropMoved = false;
    _pendingImageCropToggleStart = null;
    _pendingParentBubbleDrag = null;
    _pendingParentBubbleDragStart = null;
    _pendingTextEditToggleId = null;
    _pendingTextEditPointer = null;
    _pinHoldTimer?.cancel();
    _pinHoldTimer = null;
    _pinDragBubble = null;
    _pinDragIndex = null;
    _pinDragPointer = null;
    _pinStartPos = null;
    _pinMoved = false;
    _longPressTimer?.cancel();
    _longPressTimer = null;
    _longPressPointer = null;
    _bubbleMenuHoldTimer?.cancel();
    _bubbleMenuHoldTimer = null;
    _bubbleMenuHoldPointer = null;
    _bubbleMenuHoldStart = null;
  }

  void _startBubbleMenuHold(
    int pointer,
    Offset localPos,
    Offset worldPos,
    Bolla bubble,
  ) {
    _bubbleMenuHoldTimer?.cancel();
    _bubbleMenuHoldPointer = pointer;
    _bubbleMenuHoldStart = localPos;
    _bubbleMenuHoldTimer = Timer(const Duration(milliseconds: 550), () {
      if (_bubbleMenuHoldPointer != pointer) return;
      _bubbleMenuHoldPointer = null;
      _bubbleMenuHoldStart = null;
      _bubbleMenuHoldTimer = null;
      _longPressPointer = null;
      _longPressTimer?.cancel();
      _longPressTimer = null;
      if (_pointerDisegnoAttivo == pointer) {
        state.pennaAttiva = false;
        state.strokeCorrente.clear();
        state.bollaAttiva = null;
        _pointerDisegnoAttivo = null;
      }
      if (_mainTouchPointer == pointer) {
        state.modoDito = ModoDito.niente;
        state.bollaGesto = null;
        state.offsetDrag = null;
        _movingBubbleMedia = const [];
        _mainTouchPointer = null;
      }
      state.bollaInCreazione = null;
      state.latoNuovaBolla = null;
      state.spilloPartenzaNuovaBollaIndex = null;
      state.tocchiAttivi.remove(pointer);
      _touchStart.remove(pointer);
      _touchMoved = true;
      _downHitBubble = true;
      _resetTouchTapTracking();
      state.bollaMenuContesto = bubble;
      state.bollaMenuPos = worldPos;
      state.bollaMenuAperto = true;
      onChanged();
    });
  }

  void _cancelBubbleMenuHoldIfMoved(PointerMoveEvent event) {
    if (_bubbleMenuHoldPointer != event.pointer) return;
    final start = _bubbleMenuHoldStart;
    if (start != null && (event.localPosition - start).distance > 12.0) {
      _bubbleMenuHoldTimer?.cancel();
      _bubbleMenuHoldTimer = null;
      _bubbleMenuHoldPointer = null;
      _bubbleMenuHoldStart = null;
    }
  }

  Offset _dentro(Offset p, Rect r, MediaObject m) => Offset(
    p.dx.clamp(r.left, math.max(r.left, r.right - m.larghezza)),
    p.dy.clamp(r.top, math.max(r.top, r.bottom - m.altezza)),
  );

  Stroke _nuovoTratto(List<PuntoInk> punti) {
    final evid = state.strumentoAttivo == Strumento.evidenziatore;
    final pennarello = state.tipoPenna == TipoPenna.pennarello;
    return Stroke(
      punti,
      colore: evid ? state.coloreEvidenziatore : state.coloreCorrente,
      opacita: evid
          ? state.opacitaEvidenziatore
          : (pennarello ? state.opacitaPennarello : 1.0),
      spessoreBase: evid ? state.spessoreEvidenziatore : state.spessorePenna,
      evidenziatore: evid,
      tipoPenna: evid ? TipoPenna.pennarello : state.tipoPenna,
    );
  }

  void _deponi(Stroke tratto, bool isTouch) {
    final bolla = state.bollaAttiva;
    if (bolla != null) {
      bolla.strokes.add(tratto);
      return;
    }
    state.strokeGlobali.add(tratto);
    if (isTouch) state.lastSelectedBubble = null;
  }

  void _spostaTrattiInBolla(
    Map<String, List<Stroke>> originali,
    Offset Function(Offset) sposta,
  ) {
    for (final entry in state.strokeSelezionatiInBolla.entries) {
      final prima = originali[entry.key];
      final bolla = state.bolle.where((b) => b.id == entry.key).firstOrNull;
      if (prima == null || bolla == null) continue;
      for (var i = 0; i < entry.value.length && i < prima.length; i++) {
        final ora = entry.value[i].punti;
        final old = prima[i].punti;
        for (var j = 0; j < ora.length && j < old.length; j++) {
          ora[j].posizione =
              sposta(bolla.posizione + old[j].posizione) - bolla.posizione;
        }
      }
    }
  }

  void _completeMultiFingerTap() {
    final started = _touchGestureStart;
    final elapsed = started == null
        ? const Duration(days: 1)
        : DateTime.now().difference(started);
    final isQuickTap =
        !_touchMoved && elapsed <= const Duration(milliseconds: 300);
    if (isQuickTap &&
        _maxTouchCount <= 1 &&
        !_downHitBubble &&
        !_downHitMedia) {
      if (state.mediaSelezionatoId != null) {
        state.mediaSelezionatoId = null;
        onChanged();
      }
      if (state.bollaSorgenteConnessione != null) {
        state.bollaSorgenteConnessione = null;
        state.spilloSorgenteConnessioneIndex = null;
        onChanged();
      }
      if (state.lastSelectedBubble != null) {
        state.lastSelectedBubble = null;
        onChanged();
      }
      if (state.strumentoAttivo == Strumento.bolleRe ||
          state.strumentoAttivo == Strumento.ancora) {
        state.strumentoAttivo = Strumento.penna;
        onChanged();
      }
    }

    if (!session.gesturesEnabled) {
      _resetTouchTapTracking();
      return;
    }

    if (isQuickTap && _maxTouchCount == 2) {
      if (state.undo()) {
        animator.syncAll(state.bolle);
        onChanged();
      }
    } else if (isQuickTap && _maxTouchCount == 3) {
      if (state.redo()) {
        animator.syncAll(state.bolle);
        onChanged();
      }
    }

    _resetTouchTapTracking();
  }

  void _resetTouchTapTracking() {
    _touchGestureStart = null;
    _maxTouchCount = 0;
    _touchMoved = false;
    _downHitBubble = false;
    _downHitMedia = false;
    _touchStart.clear();
    _longPressPointer = null;
  }

  void aggiungiBollaAlCentro(Size screenSize) {
    final centro = Offset(screenSize.width / 2, screenSize.height / 2);
    final mondoPos = toWorld(centro);

    // in finite format, prevent bubbles from being added outside active page bounds
    if (state.document.formato != CanvasFormato.infinito) {
      final rectPage = rectPagina(state.paginaAttiva);
      final bubbleSize = const Size(220, 130); // Default bubble size

      // clamp position to keep bubble within active page
      final clampedX = mondoPos.dx.clamp(
        rectPage.left,
        rectPage.right - bubbleSize.width,
      );
      final clampedY = mondoPos.dy.clamp(
        rectPage.top,
        rectPage.bottom - bubbleSize.height,
      );

      state.recordHistory();
      state.bolle.add(
        Bolla(id: const Uuid().v4(), posizione: Offset(clampedX, clampedY)),
      );
    } else {
      state.recordHistory();
      state.bolle.add(Bolla(id: const Uuid().v4(), posizione: mondoPos));
    }
    onChanged();
  }
}
