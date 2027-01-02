import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import '../models/canvas_tool.dart';
import '../models/media_object.dart';
import '../models/note_document.dart';
import '../models/stroke.dart';
import '../painters/canvas_painter.dart';
import '../services/document_session.dart';
import 'bubble_animator.dart';
import 'canvas_gestures.dart';
import 'canvas_state.dart';
import '../widgets/testo_edit_overlay.dart';
import '../widgets/tabella_edit_overlay.dart';
import '../widgets/floating_color_palette.dart';
import '../widgets/color_wheel_dialog.dart';
import 'package:uuid/uuid.dart';

class _StylusAcceptingRecognizer extends OneSequenceGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (event.kind == PointerDeviceKind.stylus ||
        event.kind == PointerDeviceKind.invertedStylus) {
      startTrackingPointer(event.pointer);
      resolve(GestureDisposition.accepted);
    } else {
      resolve(GestureDisposition.rejected);
    }
  }

  @override
  String get debugDescription => 'StylusAcceptingRecognizer';

  @override
  void handleEvent(PointerEvent event) {
    stopTrackingIfPointerNoLongerDown(event);
  }

  @override
  void acceptGesture(int pointer) {}

  @override
  void rejectGesture(int pointer) {}

  @override
  void didStopTrackingLastPointer(int pointer) {}
}

class _BubbleTouchRecognizer extends OneSequenceGestureRecognizer {
  _BubbleTouchRecognizer({required this.shouldClaim});

  final bool Function(PointerDownEvent event) shouldClaim;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (shouldClaim(event)) {
      startTrackingPointer(event.pointer);
      resolve(GestureDisposition.accepted);
    } else {
      resolve(GestureDisposition.rejected);
    }
  }

  @override
  String get debugDescription => 'BubbleTouchRecognizer';

  @override
  void handleEvent(PointerEvent event) {
    stopTrackingIfPointerNoLongerDown(event);
  }

  @override
  void acceptGesture(int pointer) {}

  @override
  void rejectGesture(int pointer) {}

  @override
  void didStopTrackingLastPointer(int pointer) {}
}

class CanvasView extends StatefulWidget {
  final NoteDocument document;
  final DocumentSession session;
  final VoidCallback? onTextEditingChanged;

  const CanvasView({
    super.key,
    required this.document,
    required this.session,
    this.onTextEditingChanged,
  });

  @override
  State<CanvasView> createState() => CanvasViewState();
}

class CanvasViewState extends State<CanvasView>
    with SingleTickerProviderStateMixin {
  late CanvasState _state;
  late CanvasGestures _gestures;
  late BubbleAnimator _animator;
  Ticker? _ticker;
  Duration? _lastAnimationFrameElapsed;
  bool _fitted = false;
  bool _isClampingTransform = false;
  Size _viewportSize = Size.zero;
  final ValueNotifier<int> _liveStrokeTick = ValueNotifier<int>(0);
  final ValueNotifier<int> _canvasFrameTick = ValueNotifier<int>(0);
  final GlobalKey _pointerSurfaceKey = GlobalKey();
  final Set<int> _textEditingPointers = <int>{};
  String? _animatedMediaId;
  Rect? _animatedMediaRect;
  Rect? _animatedMediaTargetRect;
  int _keyboardFocusRequestVersion = 0;
  String? _lastNotifiedEditingTextId;

  bool _pointerHitsEditingText(PointerEvent event) {
    final mediaId = _state.mediaInModificaTestoId;
    if (mediaId == null) return false;
    final media = _state.mediaById(mediaId);
    if (media == null || media.kind != MediaObjectKind.testo) return false;
    final renderBox =
        _pointerSurfaceKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) return false;
    final world = _gestures.toWorld(renderBox.globalToLocal(event.position));
    // L'editor riempie la bolla: lascia passare i tocchi diretti a un altro
    // oggetto sovrapposto, mantenendo i tocchi sul testo attivo nell'editor.
    final hitMedia = _gestures.mediaContenente(world);
    if (hitMedia != null &&
        (hitMedia.kind == MediaObjectKind.image || hitMedia.id != media.id)) {
      return false;
    }
    final rect = Rect.fromLTWH(
      media.posizione.dx,
      media.posizione.dy,
      media.larghezza,
      media.altezza,
    );
    final delta = world - rect.center;
    final angle = -media.rotationRadians;
    final c = math.cos(angle);
    final s = math.sin(angle);
    final local =
        rect.center +
        Offset(delta.dx * c - delta.dy * s, delta.dx * s + delta.dy * c);
    return rect.contains(local);
  }

  bool _shouldClaimBubbleTouch(PointerDownEvent event) {
    if (_pointerHitsEditingText(event)) return false;
    final renderBox =
        _pointerSurfaceKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) return false;
    final localPosition = renderBox.globalToLocal(event.position);
    final worldPosition = _gestures.toWorld(localPosition);
    final hitMedia = _gestures.mediaContenente(worldPosition);
    if (hitMedia?.kind == MediaObjectKind.image) {
      return _state.mediaSelezionatoId == hitMedia!.id;
    }
    if (event.kind != PointerDeviceKind.touch &&
        event.kind != PointerDeviceKind.unknown) {
      return false;
    }
    if (_state.modalitaTastiera || _state.pipetteAttiva) return false;
    return _state.bolle.reversed.any(
      (bubble) => Rect.fromLTWH(
        bubble.posizione.dx,
        bubble.posizione.dy,
        bubble.larghezza,
        bubble.altezza,
      ).contains(worldPosition),
    );
  }

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleGlobalHardwareKey);
    _initCanvas();
    _ticker = createTicker(_onTick);
  }

  void _initCanvas() {
    _state = CanvasState(
      widget.document,
      onImageCacheChanged: _handleFrameChanged,
    );
    widget.session.applyCanvasToolPrefs(_state);
    _state.transformation.addListener(_clampFinitePanIfNeeded);
    _animator = BubbleAnimator();
    _animator.syncAll(_state.bolle);
    _gestures = CanvasGestures(
      state: _state,
      animator: _animator,
      session: widget.session,
      onChanged: _handleChanged,
      onFrameChanged: _handleFrameChanged,
      onLiveStrokeChanged: () {
        _liveStrokeTick.value++;
      },
    );
  }

  void _clampFinitePanIfNeeded() {
    if (_isClampingTransform) return;
    if (_state.laserStudioScia.isNotEmpty) {
      _state.clearLaserTrail();
      _liveStrokeTick.value++;
    }
    if (widget.document.formato == CanvasFormato.infinito) return;
    if (_viewportSize.isEmpty) return;

    final m = _state.transformation.value;
    final scale = m.storage[0];
    if (scale <= 0) return;

    final canvasSize = _state.canvasSize;
    final scaledW = (canvasSize.width + 160.0) * scale;
    final scaledH = (canvasSize.height + 160.0) * scale;
    final dx = m.storage[12];
    final dy = m.storage[13];

    final double minDx;
    final double maxDx;
    if (scaledW <= _viewportSize.width) {
      minDx = 0.0;
      maxDx = _viewportSize.width - scaledW;
    } else {
      minDx = _viewportSize.width - scaledW;
      maxDx = 0.0;
    }

    final double minDy;
    final double maxDy;
    if (scaledH <= _viewportSize.height) {
      minDy = 0.0;
      maxDy = _viewportSize.height - scaledH;
    } else {
      minDy = _viewportSize.height - scaledH;
      maxDy = 0.0;
    }

    final clampedDx = dx.clamp(minDx, maxDx);
    final clampedDy = dy.clamp(minDy, maxDy);

    if ((clampedDx - dx).abs() < 0.01 && (clampedDy - dy).abs() < 0.01) {
      return;
    }

    _isClampingTransform = true;
    try {
      final clamped = m.clone()
        ..storage[12] = clampedDx
        ..storage[13] = clampedDy;
      _state.transformation.value = clamped;
    } finally {
      _isClampingTransform = false;
    }
  }

  @override
  void didUpdateWidget(CanvasView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.document.id != widget.document.id) {
      _state.dispose();
      _initCanvas();
      _fitted = false;
    }
  }

  void _onTick(Duration elapsed) {
    final previousElapsed = _lastAnimationFrameElapsed;
    _lastAnimationFrameElapsed = elapsed;
    final frameDelta = previousElapsed == null
        ? const Duration(microseconds: 16667)
        : elapsed - previousElapsed;
    final interpolation = 1 - math.exp(-frameDelta.inMicroseconds / 22000.0);
    final animatingBubbles = _animator.tickAll();
    var movingMedia = false;
    final currentMedia = _animatedMediaRect;
    final targetMedia = _animatedMediaTargetRect;
    if (currentMedia != null && targetMedia != null) {
      final distance =
          (targetMedia.center - currentMedia.center).distance +
          (targetMedia.width - currentMedia.width).abs() +
          (targetMedia.height - currentMedia.height).abs();
      if (distance <= 0.35) {
        _animatedMediaRect = targetMedia;
        if (!_isMovingImage) {
          _animatedMediaId = null;
          _animatedMediaRect = null;
          _animatedMediaTargetRect = null;
          if (mounted) setState(() {});
        }
      } else {
        _animatedMediaRect = Rect.lerp(
          currentMedia,
          targetMedia,
          interpolation,
        );
        _canvasFrameTick.value++;
        movingMedia = true;
      }
    }
    if (animatingBubbles && mounted) setState(() {});
    if (!animatingBubbles && !movingMedia) {
      _ticker?.stop();
      _lastAnimationFrameElapsed = null;
    }
  }

  void _handleChanged() {
    _syncAnimatedMedia();
    _liveStrokeTick.value++;
    _animator.syncAll(_state.bolle);
    if (_animator.hasActiveAnimations && !(_ticker?.isActive ?? false)) {
      _ticker?.start();
    }
    _state.syncToDocument();
    widget.session.scheduleAutoSave(widget.document);
    final editingTextId = _state.mediaInModificaTestoId;
    if (editingTextId != _lastNotifiedEditingTextId) {
      _lastNotifiedEditingTextId = editingTextId;
      widget.onTextEditingChanged?.call();
    }
    if (mounted) setState(() {});
  }

  void _handleFrameChanged() {
    _syncAnimatedMedia();
    _canvasFrameTick.value++;
  }

  bool get _isMovingImage =>
      (_state.modoDito == ModoDito.spostaMedia ||
          _state.modoDito == ModoDito.ridimensionaMedia) &&
      _state.mediaGesto?.kind == MediaObjectKind.image;

  bool get _isMovingLassoImage =>
      _state.modoDito == ModoDito.spostaLasso &&
      _state.mediaOriginalPositions.keys.any(
        (id) => _state.mediaById(id)?.kind == MediaObjectKind.image,
      );

  void _syncAnimatedMedia() {
    if (_isMovingLassoImage) {
      _animatedMediaId = null;
      _animatedMediaRect = null;
      _animatedMediaTargetRect = null;
      return;
    }
    if (_isMovingImage) {
      final media = _state.mediaGesto!;
      final target = Rect.fromLTWH(
        media.posizione.dx,
        media.posizione.dy,
        media.larghezza,
        media.altezza,
      );
      if (_animatedMediaId != media.id) {
        final origin = _state.mediaOriginalPos ?? media.posizione;
        final size =
            _state.mediaOriginalSize ?? Size(media.larghezza, media.altezza);
        _animatedMediaId = media.id;
        _animatedMediaRect = Rect.fromLTWH(
          origin.dx,
          origin.dy,
          size.width,
          size.height,
        );
      }
      // Durante il gesto, immagine e alone seguono la posizione corrente.
      _animatedMediaRect = target;
      _animatedMediaTargetRect = target;
      return;
    }
    final id = _animatedMediaId;
    if (id == null) return;
    final media = _state.mediaById(id);
    if (media == null) {
      _animatedMediaId = null;
      _animatedMediaRect = null;
      _animatedMediaTargetRect = null;
      return;
    }
    _animatedMediaTargetRect = Rect.fromLTWH(
      media.posizione.dx,
      media.posizione.dy,
      media.larghezza,
      media.altezza,
    );
    if (!(_ticker?.isActive ?? false)) _ticker?.start();
  }

  Rect _animatedMediaVisualRect() =>
      _animatedMediaRect ?? _animatedMediaTargetRect ?? Rect.zero;

  void setKeyboardOnlyMode(bool enabled) {
    _state.modalitaTastiera = enabled;
    if (enabled) {
      final selected = _state.lastSelectedBubble ?? _state.bolle.firstOrNull;
      if (selected != null) _editBubbleText(selected);
    } else {
      _keyboardFocusRequestVersion++;
      _keyboardTextFocusNode.unfocus();
      _state.mediaInModificaTestoId = null;
      _state.bollaSelezionataTastieraId = null;
      _handleChanged();
    }
    if (mounted) setState(() {});
  }

  void _selectBubbleForKeyboard(Bolla bubble) {
    _state.lastSelectedBubble = bubble;
    _state.bollaSelezionataTastieraId = bubble.id;
    _state.mediaInModificaTestoId = null;
    _state.mediaSelezionatoId = null;
    _handleChanged();
  }

  void _editBubbleText(Bolla bubble) {
    _state.lastSelectedBubble = bubble;
    _state.bollaSelezionataTastieraId = bubble.id;
    var text = _state.media
        .where(
          (m) =>
              m.kind == MediaObjectKind.testo && m.parentBubbleId == bubble.id,
        )
        .firstOrNull;
    if (text == null) {
      text = MediaObject(
        id: 'keyboard-text-${bubble.id}',
        imagePath: '',
        kind: MediaObjectKind.testo,
        posizione: bubble.posizione,
        larghezza: bubble.larghezza,
        altezza: bubble.altezza,
        parentBubbleId: bubble.id,
        testo: bubble.testoRiconosciuto ?? '',
      );
      _state.media.add(text);
      bubble.testoRiconosciuto = null;
    } else {
      text.posizione = bubble.posizione;
      text.larghezza = bubble.larghezza;
      text.altezza = bubble.altezza;
    }
    _syncKeyboardTextController(text);
    _state.mediaSelezionatoId = text.id;
    _state.mediaInModificaTestoId = text.id;
    _state.mediaSelezionati = [];
    _handleChanged();
    _focusKeyboardTextField();
  }

  void _focusKeyboardTextField() {
    final targetMediaId = _state.mediaInModificaTestoId;
    if (targetMediaId == null) return;
    final requestVersion = ++_keyboardFocusRequestVersion;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          requestVersion == _keyboardFocusRequestVersion &&
          _state.mediaInModificaTestoId == targetMediaId) {
        _keyboardTextFocusNode.requestFocus();
      }
    });
  }

  void _syncKeyboardTextController(MediaObject media) {
    if (_keyboardTextController.text == media.testo) return;
    _keyboardTextController.value = TextEditingValue(
      text: media.testo,
      selection: TextSelection.collapsed(offset: media.testo.length),
    );
  }

  Widget _buildTextEditOverlay(
    MediaObject media, {
    required bool followsCanvasTransform,
  }) => TestoEditOverlay(
    key: const ValueKey('active-text-editor'),
    media: media,
    controller: _keyboardTextController,
    transform: _state.transformation.value,
    canvasInset: const Offset(80, 80),
    followsCanvasTransform: followsCanvasTransform,
    rotationRadians: media.rotationRadians,
    focusNode: _keyboardTextFocusNode,
    onChanged: (testo) => _updateEditingText(media.id, testo),
    onDismiss: _chiudiModificaTesto,
  );

  void _updateEditingText(String mediaId, String testo) {
    final media = _state.mediaById(mediaId);
    if (media == null) return;
    media.testo = testo;
    _syncKeyboardTextController(media);
    final textPainter = TextPainter(
      text: TextSpan(
        text: testo.isEmpty ? ' ' : testo,
        style: TextStyle(fontSize: media.fontSize),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: math.max(20.0, media.larghezza - 12));
    final neededHeight = textPainter.height + 16;
    if (neededHeight > media.altezza) {
      final bubble = _state.bolle
          .where((item) => item.id == media.parentBubbleId)
          .firstOrNull;
      final page =
          bubble == null || _state.document.formato == CanvasFormato.infinito
          ? null
          : _gestures.paginaContenente(bubble.centro);
      final pageRect = page == null ? null : _gestures.rectPagina(page);
      final maxMediaHeight = pageRect == null
          ? double.infinity
          : math.max(0.0, pageRect.bottom - media.posizione.dy);
      media.altezza = math.min(neededHeight, maxMediaHeight);
      if (bubble != null) {
        final bottomNeeded = media.posizione.dy + media.altezza + 12;
        final maxBubbleHeight = pageRect == null
            ? double.infinity
            : math.max(0.0, pageRect.bottom - bubble.posizione.dy);
        bubble.altezza = math.min(
          maxBubbleHeight,
          math.max(bubble.altezza, bottomNeeded - bubble.posizione.dy),
        );
      }
    }
    _handleChanged();
  }

  LogicalKeyboardKey? _lastBoundaryArrowKey;
  DateTime? _lastBoundaryArrowTime;
  final FocusNode _globalKeyFocusNode = FocusNode();
  final TextEditingController _keyboardTextController = TextEditingController();
  late final FocusNode _keyboardTextFocusNode = FocusNode(
    onKeyEvent: _handleKeyboardGraphKey,
  );

  bool _handleGlobalHardwareKey(KeyEvent event) {
    if (!mounted) return false;
    // Durante la chiusura dell'editor il FocusNode può restare focalizzato
    // fino al frame successivo. In quel caso il canvas deve comunque ricevere
    // i tasti destinati alla bolla selezionata.
    if (_keyboardTextFocusNode.hasFocus &&
        _state.mediaInModificaTestoId != null) {
      return false;
    }
    if (_state.mediaById(_state.mediaInModificaTestoId ?? '')?.kind ==
            MediaObjectKind.tabella &&
        event.logicalKey != LogicalKeyboardKey.escape) {
      return false;
    }
    return _handleKeyboardGraphKey(_globalKeyFocusNode, event) ==
        KeyEventResult.handled;
  }

  KeyEventResult _handleKeyboardGraphKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final hasCommandModifier =
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed;
    final isEditingCommand =
        event.logicalKey == LogicalKeyboardKey.keyA ||
        event.logicalKey == LogicalKeyboardKey.keyC ||
        event.logicalKey == LogicalKeyboardKey.keyV ||
        event.logicalKey == LogicalKeyboardKey.keyX ||
        event.logicalKey == LogicalKeyboardKey.keyY ||
        event.logicalKey == LogicalKeyboardKey.keyZ;
    // Le ripetizioni hardware sono adatte alla digitazione, ma non ai
    // comandi: ripetere Ctrl+Z o Canc può svuotare la cronologia/contenuto.
    if (event is KeyRepeatEvent &&
        ((hasCommandModifier && isEditingCommand) ||
            event.logicalKey == LogicalKeyboardKey.delete ||
            event.logicalKey == LogicalKeyboardKey.backspace)) {
      return KeyEventResult.handled;
    }
    if (_state.mediaInModificaTestoId != null &&
        (event.logicalKey == LogicalKeyboardKey.enter ||
            event.logicalKey == LogicalKeyboardKey.numpadEnter) &&
        _keyboardTextFocusNode.hasFocus) {
      return KeyEventResult.ignored;
    }
    if (event.logicalKey == LogicalKeyboardKey.escape &&
        _state.mediaInModificaTestoId != null) {
      _chiudiModificaTesto();
      return KeyEventResult.handled;
    }
    // Durante il passaggio a una nuova casella il FocusNode condiviso può
    // restare senza focus per un frame. Non perdere il primo tasto in quella
    // finestra: applicalo alla casella attiva e riprendi il focus.
    final activeTextId = _state.mediaInModificaTestoId;
    final activeText = activeTextId == null
        ? null
        : _state.mediaById(activeTextId);
    if (activeText != null &&
        activeText.kind == MediaObjectKind.testo &&
        !_keyboardTextFocusNode.hasFocus) {
      if (event.logicalKey == LogicalKeyboardKey.enter ||
          event.logicalKey == LogicalKeyboardKey.numpadEnter) {
        final value = _keyboardTextController.value;
        final selection = value.selection.isValid
            ? value.selection
            : TextSelection.collapsed(offset: value.text.length);
        final updated = value.replaced(selection, '\n');
        _keyboardTextController.value = updated;
        _updateEditingText(activeText.id, updated.text);
        _focusKeyboardTextField();
        return KeyEventResult.handled;
      }
      final fallbackCharacter =
          event.character ??
          (event.logicalKey.keyLabel.length == 1
              ? event.logicalKey.keyLabel
              : null);
      final hasTextModifier =
          HardwareKeyboard.instance.isControlPressed ||
          HardwareKeyboard.instance.isMetaPressed ||
          HardwareKeyboard.instance.isAltPressed;
      if (!hasTextModifier && fallbackCharacter != null) {
        _updateEditingText(activeText.id, activeText.testo + fallbackCharacter);
        _focusKeyboardTextField();
        return KeyEventResult.handled;
      }
      if (!hasTextModifier &&
          event.logicalKey == LogicalKeyboardKey.backspace &&
          activeText.testo.isNotEmpty) {
        _updateEditingText(
          activeText.id,
          activeText.testo.substring(0, activeText.testo.length - 1),
        );
        _focusKeyboardTextField();
        return KeyEventResult.handled;
      }
    }
    if ((HardwareKeyboard.instance.isControlPressed ||
            HardwareKeyboard.instance.isMetaPressed) &&
        _state.mediaInModificaTestoId == null) {
      if (event.logicalKey == LogicalKeyboardKey.keyZ) {
        final changed = HardwareKeyboard.instance.isShiftPressed
            ? _state.redo()
            : _state.undo();
        if (changed) _handleChanged();
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.keyY) {
        if (_state.redo()) _handleChanged();
        return KeyEventResult.handled;
      }
      final hasLasso =
          _state.bolleSelezionate.isNotEmpty ||
          _state.strokeSelezionati.isNotEmpty ||
          _state.strokeSelezionatiInBolla.isNotEmpty ||
          _state.mediaSelezionati.isNotEmpty;
      final selectedBubble = _keyboardSelectedBubble;
      if (event.logicalKey == LogicalKeyboardKey.keyC) {
        if (hasLasso) {
          _copiaSelezione();
        } else if (_state.mediaSelezionatoId != null) {
          final m = _state.mediaById(_state.mediaSelezionatoId!);
          if (m != null) {
            _state.clipboardBolle.clear();
            _state.clipboardStrokes.clear();
            _state.clipboardMedia
              ..clear()
              ..add(MediaObject.fromJson(m.toJson()));
            _state.clipboardIsInternalToBubble = false;
          }
          _handleChanged();
        } else if (selectedBubble != null) {
          _state.copiaBolla(selectedBubble);
          _handleChanged();
        }
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.keyX) {
        if (hasLasso) {
          _state.recordHistory();
          _tagliaSelezione();
        } else if (_state.mediaSelezionatoId != null) {
          final m = _state.mediaById(_state.mediaSelezionatoId!);
          if (m != null) {
            _state.recordHistory();
            _state.clipboardBolle.clear();
            _state.clipboardStrokes.clear();
            _state.clipboardMedia
              ..clear()
              ..add(MediaObject.fromJson(m.toJson()));
            _state.clipboardIsInternalToBubble = false;
            _state.document.media.removeWhere((x) => x.id == m.id);
            _state.mediaSelezionatoId = null;
            _handleChanged();
          }
        } else if (selectedBubble != null) {
          _state.recordHistory();
          _state.copiaBolla(selectedBubble);
          _state.bolle.remove(selectedBubble);
          _state.bollaSelezionataTastieraId = null;
          _state.lastSelectedBubble = null;
          _handleChanged();
        }
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.keyV) {
        final targetPos = selectedBubble != null
            ? selectedBubble.posizione + const Offset(32, 32)
            : _gestures.toWorld(
                Offset(_viewportSize.width / 2, _viewportSize.height / 2),
              );
        _state.recordHistory();
        if (selectedBubble != null &&
            _state.clipboardBolle.isEmpty &&
            _state.clipboardMedia.isNotEmpty) {
          _state.incollaMediaInBolla(selectedBubble, selectedBubble.centro);
        } else {
          _state.incollaBolle(targetPos);
        }
        _handleChanged();
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.keyA) {
        _state.bolleSelezionate
          ..clear()
          ..addAll(_state.bolle.map((b) => b.id));
        _state.strokeSelezionati = List.of(_state.strokeGlobali);
        _state.mediaSelezionati = List.of(_state.media);
        _handleChanged();
        return KeyEventResult.handled;
      }
    }
    if ((event.logicalKey == LogicalKeyboardKey.delete ||
            event.logicalKey == LogicalKeyboardKey.backspace) &&
        _state.mediaInModificaTestoId == null) {
      final hasLasso =
          _state.bolleSelezionate.isNotEmpty ||
          _state.strokeSelezionati.isNotEmpty ||
          _state.strokeSelezionatiInBolla.isNotEmpty ||
          _state.mediaSelezionati.isNotEmpty;
      final selectedBubble = _keyboardSelectedBubble;
      if (hasLasso) {
        _state.recordHistory();
        _state.bolle.removeWhere((b) => _state.bolleSelezionate.contains(b.id));
        _state.strokeGlobali.removeWhere(
          (s) => _state.strokeSelezionati.contains(s),
        );
        _state.document.media.removeWhere(
          (m) => _state.mediaSelezionati.any((sel) => sel.id == m.id),
        );
        for (final entry in _state.strokeSelezionatiInBolla.entries) {
          final idx = _state.bolle.indexWhere((b) => b.id == entry.key);
          if (idx >= 0) {
            _state.bolle[idx].strokes.removeWhere(
              (s) => entry.value.contains(s),
            );
          }
        }
        _state.clearLasso();
        _handleChanged();
        return KeyEventResult.handled;
      }
      if (_state.mediaSelezionatoId != null) {
        _state.recordHistory();
        _state.document.media.removeWhere(
          (m) => m.id == _state.mediaSelezionatoId,
        );
        _state.mediaSelezionatoId = null;
        _handleChanged();
        return KeyEventResult.handled;
      }
      if (selectedBubble != null) {
        _state.recordHistory();
        _state.bolle.remove(selectedBubble);
        for (final b in _state.bolle) {
          b.connessioni.removeWhere(
            (c) => c.idDestinazione == selectedBubble.id,
          );
        }
        _state.bollaSelezionataTastieraId = null;
        _state.lastSelectedBubble = null;
        _handleChanged();
        return KeyEventResult.handled;
      }
    }
    final direction = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowUp => const Offset(0, -1),
      LogicalKeyboardKey.arrowDown => const Offset(0, 1),
      LogicalKeyboardKey.arrowLeft => const Offset(-1, 0),
      LogicalKeyboardKey.arrowRight => const Offset(1, 0),
      _ => null,
    };
    final editingMedia = _state.mediaInModificaTestoId != null
        ? _state.mediaById(_state.mediaInModificaTestoId!)
        : null;
    var current = _keyboardTargetBubble(
      preferredIds: [editingMedia?.parentBubbleId],
    );
    if (direction != null) {
      final isShift = HardwareKeyboard.instance.isShiftPressed;
      final isCtrl = HardwareKeyboard.instance.isControlPressed;
      final isAlt = HardwareKeyboard.instance.isAltPressed;

      // in modalità scrittura, le frecce semplici muovono il cursore nel testo
      if (_state.mediaInModificaTestoId != null &&
          !isShift &&
          !isCtrl &&
          !isAlt) {
        return KeyEventResult.ignored;
      }

      if (current == null) {
        if (_state.bolle.isEmpty) return KeyEventResult.handled;
        current = _state.bolle.first;
        _selectBubbleForKeyboard(current);
        return KeyEventResult.handled;
      }

      if (event is KeyRepeatEvent && (isShift || isCtrl)) {
        return KeyEventResult.handled;
      }

      if (isShift && !isCtrl && !isAlt) {
        _lastBoundaryArrowKey = null;
        final wasEditing = _state.mediaInModificaTestoId != null;
        if (wasEditing) {
          _state.mediaSelezionatoId = null;
        }
        _createKeyboardNeighbor(
          current,
          direction,
          asSibling: false,
          autoFocusText: true,
        );
      } else if (isCtrl && !isShift && !isAlt) {
        _lastBoundaryArrowKey = null;
        final wasEditing = _state.mediaInModificaTestoId != null;
        if (wasEditing) {
          _state.mediaSelezionatoId = null;
        }
        _createKeyboardNeighbor(
          current,
          direction,
          asSibling: true,
          autoFocusText: true,
        );
      } else {
        if (_state.mediaInModificaTestoId != null) {
          _state.mediaInModificaTestoId = null;
          _state.mediaSelezionatoId = null;
        }
        _navigateKeyboardNeighbor(current, direction, event.logicalKey);
      }
      return KeyEventResult.handled;
    }
    if (current == null) return KeyEventResult.ignored;

    if (_state.mediaInModificaTestoId != null &&
        _state.mediaById(_state.mediaInModificaTestoId!) == null) {
      _state.mediaInModificaTestoId = null;
    }

    final ch =
        event.character ??
        (event.logicalKey.keyLabel.length == 1
            ? event.logicalKey.keyLabel
            : null);
    if (ch != null &&
        ch.isNotEmpty &&
        !HardwareKeyboard.instance.isControlPressed &&
        !HardwareKeyboard.instance.isMetaPressed &&
        !HardwareKeyboard.instance.isAltPressed &&
        _state.mediaInModificaTestoId == null) {
      _ensureTextBoxInBubble(current, initialText: ch);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Bolla? get _keyboardSelectedBubble {
    return _keyboardTargetBubble();
  }

  Bolla? _keyboardTargetBubble({List<String?> preferredIds = const []}) {
    final ids = <String?>[
      ...preferredIds,
      _state.lastSelectedBubble?.id,
      _state.bollaSelezionataTastieraId,
      _state.bolleSelezionate.lastOrNull,
      _state.bollaAttiva?.id,
    ];
    for (final id in ids) {
      if (id == null) continue;
      final bubble = _state.bolle.where((item) => item.id == id).firstOrNull;
      if (bubble != null) return bubble;
    }
    return null;
  }

  MediaObject _ensureTextBoxInBubble(Bolla bubble, {String initialText = ''}) {
    final existing = _state.media
        .where(
          (m) =>
              m.kind == MediaObjectKind.testo && m.parentBubbleId == bubble.id,
        )
        .firstOrNull;
    if (existing != null) {
      if (initialText.isNotEmpty) {
        existing.testo += initialText;
      }
      _syncKeyboardTextController(existing);
      _state.lastSelectedBubble = bubble;
      _state.bollaSelezionataTastieraId = bubble.id;
      _state.mediaSelezionatoId = existing.id;
      _state.mediaInModificaTestoId = existing.id;
      _state.mediaSelezionati = [];
      _handleChanged();
      _focusKeyboardTextField();
      return existing;
    }
    final created = MediaObject(
      id: 'text-${const Uuid().v4()}',
      imagePath: '',
      kind: MediaObjectKind.testo,
      posizione: bubble.posizione,
      larghezza: bubble.larghezza,
      altezza: bubble.altezza,
      parentBubbleId: bubble.id,
      testo: initialText,
      testoAllineamento: TextAlign.center,
    );
    _state.media.add(created);
    _syncKeyboardTextController(created);
    _state.lastSelectedBubble = bubble;
    _state.bollaSelezionataTastieraId = bubble.id;
    _state.mediaSelezionatoId = created.id;
    _state.mediaInModificaTestoId = created.id;
    _state.mediaSelezionati = [];
    _handleChanged();
    _focusKeyboardTextField();
    return created;
  }

  void _navigateKeyboardNeighbor(
    Bolla current,
    Offset direction,
    LogicalKeyboardKey key,
  ) {
    final candidates = _state.bolle.where((b) {
      if (b.id == current.id) return false;
      final delta = b.centro - current.centro;
      final dist = delta.distance;
      if (dist < 1e-3) return false;
      final proj = delta.dx * direction.dx + delta.dy * direction.dy;
      return proj > 0 && (proj / dist) >= 0.5;
    }).toList();

    if (candidates.isEmpty) {
      final now = DateTime.now();
      final isDoubleTap =
          _lastBoundaryArrowKey == key &&
          _lastBoundaryArrowTime != null &&
          now.difference(_lastBoundaryArrowTime!).inMilliseconds < 600;
      if (isDoubleTap) {
        _lastBoundaryArrowKey = null;
        _lastBoundaryArrowTime = null;
        final target = _findBubbleInOtherTree(current, direction);
        if (target != null) {
          _selectBubbleForKeyboard(target);
        }
      } else {
        _lastBoundaryArrowKey = key;
        _lastBoundaryArrowTime = now;
      }
      return;
    }
    _lastBoundaryArrowKey = null;
    candidates.sort(
      (a, b) => (a.centro - current.centro).distance.compareTo(
        (b.centro - current.centro).distance,
      ),
    );
    _selectBubbleForKeyboard(candidates.first);
  }

  Bolla? _findBubbleInOtherTree(Bolla current, Offset direction) {
    final component = <String>{current.id};
    final queue = <Bolla>[current];
    for (var i = 0; i < queue.length; i++) {
      final b = queue[i];
      for (final neighbor in _connectedKeyboardBubbles(b)) {
        if (component.add(neighbor.id)) {
          queue.add(neighbor);
        }
      }
    }
    final others = _state.bolle
        .where((b) => !component.contains(b.id))
        .toList();
    if (others.isEmpty) return null;

    final inDirection = others.where((b) {
      final delta = b.centro - current.centro;
      return delta.dx * direction.dx + delta.dy * direction.dy > 0;
    }).toList();
    final pool = inDirection.isNotEmpty ? inDirection : others;
    pool.sort(
      (a, b) => (a.centro - current.centro).distance.compareTo(
        (b.centro - current.centro).distance,
      ),
    );
    return pool.first;
  }

  List<Bolla> _connectedKeyboardBubbles(Bolla bubble) {
    final ids = <String>{
      ...bubble.connessioni.map((c) => c.idDestinazione),
      for (final other in _state.bolle)
        if (other.connessioni.any((c) => c.idDestinazione == bubble.id))
          other.id,
    };
    return _state.bolle.where((b) => ids.contains(b.id)).toList();
  }

  void _createKeyboardNeighbor(
    Bolla current,
    Offset direction, {
    bool asSibling = false,
    bool autoFocusText = false,
  }) {
    _state.recordHistory();
    const gap = 72.0;
    final defaultBolla = Bolla(id: '', posizione: Offset.zero);
    final newW = defaultBolla.larghezza;
    final newH = defaultBolla.altezza;
    final neighborPageOffset = widget.document.formato == CanvasFormato.infinito
        ? null
        : _gestures.paginaContenente(current.centro) ?? _state.paginaAttiva;
    final delta = direction.dx != 0
        ? Offset(direction.dx * (current.larghezza + gap), 0)
        : Offset(0, direction.dy * (current.altezza + gap));
    var position = current.posizione + delta;
    if (widget.document.formato != CanvasFormato.infinito) {
      final page = Rect.fromLTWH(
        neighborPageOffset!.dx *
            (widget.document.pageSize.width + NoteDocument.gapPagine),
        neighborPageOffset.dy *
            (widget.document.pageSize.height + NoteDocument.gapPagine),
        widget.document.pageSize.width,
        widget.document.pageSize.height,
      );
      position = Offset(
        position.dx.clamp(page.left, math.max(page.left, page.right - newW)),
        position.dy.clamp(page.top, math.max(page.top, page.bottom - newH)),
      );
    }
    final created = Bolla(
      id: const Uuid().v4(),
      posizione: position,
      larghezza: newW,
      altezza: newH,
    );
    final parent = asSibling
        ? _state.bolle
              .where(
                (b) => b.connessioni.any((c) => c.idDestinazione == current.id),
              )
              .firstOrNull
        : null;
    if (parent != null) {
      final insertBefore = direction.dx < 0 || direction.dy < 0;
      final curIdx = parent.connessioni.indexWhere(
        (c) => c.idDestinazione == current.id,
      );
      if (insertBefore && curIdx >= 0) {
        parent.connessioni.insert(curIdx, Connessione(created.id));
      } else {
        parent.connessioni.add(Connessione(created.id));
      }
    } else {
      current.connessioni.add(Connessione(created.id));
    }
    _state.bolle.add(created);
    if (parent != null) {
      final siblings = parent.connessioni
          .map(
            (c) =>
                _state.bolle.where((b) => b.id == c.idDestinazione).firstOrNull,
          )
          .whereType<Bolla>()
          .toList();
      if (siblings.length > 1) {
        const siblingGap = 40.0;
        final diff = current.centro - parent.centro;
        final horizontalRow = diff.dy.abs() >= diff.dx.abs();
        if (horizontalRow) {
          final totalW =
              siblings.fold<double>(0, (sum, b) => sum + b.larghezza) +
              siblingGap * (siblings.length - 1);
          var x = parent.centro.dx - totalW / 2;
          final y = current.posizione.dy;
          for (final s in siblings) {
            final newPos = Offset(x, y);
            final moveDelta = newPos - s.posizione;
            s.posizione = newPos;
            for (final m in _state.media) {
              if (m.parentBubbleId == s.id) {
                m.posizione += moveDelta;
              }
            }
            x += s.larghezza + siblingGap;
          }
        } else {
          final totalH =
              siblings.fold<double>(0, (sum, b) => sum + b.altezza) +
              siblingGap * (siblings.length - 1);
          final x = current.posizione.dx;
          var y = parent.centro.dy - totalH / 2;
          for (final s in siblings) {
            final newPos = Offset(x, y);
            final moveDelta = newPos - s.posizione;
            s.posizione = newPos;
            for (final m in _state.media) {
              if (m.parentBubbleId == s.id) {
                m.posizione += moveDelta;
              }
            }
            y += s.altezza + siblingGap;
          }
        }
        // evita sovrapposizioni con le altre bolle preesistenti
        final siblingIds = siblings.map((s) => s.id).toSet();
        const pad = 24.0;
        for (int pass = 0; pass < 4; pass++) {
          for (final s in siblings) {
            final sRect = Rect.fromLTWH(
              s.posizione.dx,
              s.posizione.dy,
              s.larghezza,
              s.altezza,
            ).inflate(pad);
            for (final other in _state.bolle) {
              if (siblingIds.contains(other.id)) continue;
              final oRect = Rect.fromLTWH(
                other.posizione.dx,
                other.posizione.dy,
                other.larghezza,
                other.altezza,
              );
              if (sRect.overlaps(oRect)) {
                final push = horizontalRow
                    ? Offset(
                        (s.centro.dx >= other.centro.dx ? 1 : -1) * 40.0,
                        0,
                      )
                    : Offset(
                        0,
                        (s.centro.dy >= other.centro.dy ? 1 : -1) * 40.0,
                      );
                s.posizione += push;
                for (final m in _state.media) {
                  if (m.parentBubbleId == s.id) {
                    m.posizione += push;
                  }
                }
              }
            }
          }
        }
        if (widget.document.formato != CanvasFormato.infinito) {
          final page = Rect.fromLTWH(
            neighborPageOffset!.dx *
                (widget.document.pageSize.width + NoteDocument.gapPagine),
            neighborPageOffset.dy *
                (widget.document.pageSize.height + NoteDocument.gapPagine),
            widget.document.pageSize.width,
            widget.document.pageSize.height,
          );
          for (final sibling in siblings) {
            final constrained = Offset(
              sibling.posizione.dx.clamp(
                page.left,
                math.max(page.left, page.right - sibling.larghezza),
              ),
              sibling.posizione.dy.clamp(
                page.top,
                math.max(page.top, page.bottom - sibling.altezza),
              ),
            );
            final move = constrained - sibling.posizione;
            if (move == Offset.zero) continue;
            sibling.posizione = constrained;
            for (final media in _state.media) {
              if (media.parentBubbleId == sibling.id) media.posizione += move;
            }
          }
        }
      }
    }
    _animator.registerSpawn(created);
    _state.lastSelectedBubble = created;
    _state.bollaSelezionataTastieraId = created.id;
    _state.mediaSelezionatoId = null;
    if (autoFocusText) {
      _ensureTextBoxInBubble(created);
    } else {
      _handleChanged();
    }
  }

  @override
  void dispose() {
    _gestures.dispose();
    _globalKeyFocusNode.dispose();
    _keyboardTextController.dispose();
    _keyboardTextFocusNode.dispose();
    HardwareKeyboard.instance.removeHandler(_handleGlobalHardwareKey);
    _ticker?.dispose();
    _liveStrokeTick.dispose();
    _canvasFrameTick.dispose();
    _state.syncToDocument();
    _state.dispose();
    super.dispose();
  }

  // espone lo stato per toolbar e opzioni strumento
  CanvasState get canvasState => _state;

  CanvasGestures get gestures => _gestures;

  RenderBox? get canvasRenderBox => context.findRenderObject() as RenderBox?;

  void aggiungiBollaLibera(BuildContext context) {
    _gestures.aggiungiBollaAlCentro(MediaQuery.sizeOf(context));
  }

  void refresh() {
    if (mounted) setState(() {});
  }

  void autoLayout() {
    if (_state.applyAutoLayout(_viewportSize, onTick: refresh)) {
      _animator.syncAll(_state.bolle);
      _handleChanged();
    }
  }

  void autoResize() {
    if (_state.autoResizeBolle()) {
      _animator.syncAll(_state.bolle);
      _handleChanged();
    }
  }

  void _copiaSelezione() {
    _state.copiaSelezioneLasso();
    _state.clearLasso();
    _handleChanged();
  }

  void _tagliaSelezione() {
    _state.copiaSelezioneLasso();
    _state.bolle.removeWhere((b) => _state.bolleSelezionate.contains(b.id));
    _state.strokeGlobali.removeWhere(
      (s) => _state.strokeSelezionati.contains(s),
    );
    _state.document.media.removeWhere(
      (m) => _state.mediaSelezionati.any((sel) => sel.id == m.id),
    );
    _state.document.media.removeWhere(
      (m) => _state.mediaSelezionati.any((sel) => sel.id == m.id),
    );
    // rimuovi anche gli stroke selezionati dentro le bolle
    for (final entry in _state.strokeSelezionatiInBolla.entries) {
      final idx = _state.bolle.indexWhere((b) => b.id == entry.key);
      if (idx >= 0) {
        _state.bolle[idx].strokes.removeWhere((s) => entry.value.contains(s));
      }
    }
    _state.clearLasso();
    _handleChanged();
  }

  void _eliminaSelezione() {
    _state.bolle.removeWhere((b) => _state.bolleSelezionate.contains(b.id));
    _state.strokeGlobali.removeWhere(
      (s) => _state.strokeSelezionati.contains(s),
    );
    // rimuovi anche gli stroke selezionati dentro le bolle
    for (final entry in _state.strokeSelezionatiInBolla.entries) {
      final idx = _state.bolle.indexWhere((b) => b.id == entry.key);
      if (idx >= 0) {
        _state.bolle[idx].strokes.removeWhere((s) => entry.value.contains(s));
      }
    }
    _state.clearLasso();
    _handleChanged();
  }

  void _adattaBollaAlTesto(Bolla bolla) {
    _state.recordHistory();
    final changed = _state.fitBollaToText(bolla);
    if (changed) {
      _animator.snapFrom(bolla);
      _handleChanged();
    }
  }

  void _cambiaColareSelezione(Color color) {
    for (final id in _state.bolleSelezionate) {
      final idx = _state.bolle.indexWhere((b) => b.id == id);
      if (idx < 0) continue;
      final b = _state.bolle[idx];
      b.strokes = b.strokes
          .map(
            (s) => Stroke(
              s.punti,
              colore: color,
              opacita: s.opacita,
              spessoreBase: s.spessoreBase,
              evidenziatore: s.evidenziatore,
              filled: s.filled,
              tipoPenna: s.tipoPenna,
            ),
          )
          .toList();
    }
    // cambia colore anche agli stroke selezionati dentro le bolle
    for (final entry in _state.strokeSelezionatiInBolla.entries) {
      final idx = _state.bolle.indexWhere((b) => b.id == entry.key);
      if (idx < 0) continue;
      final b = _state.bolle[idx];
      for (final s in entry.value) {
        final strokeIdx = b.strokes.indexOf(s);
        if (strokeIdx >= 0) {
          b.strokes[strokeIdx] = Stroke(
            s.punti,
            colore: color,
            opacita: s.opacita,
            spessoreBase: s.spessoreBase,
            evidenziatore: s.evidenziatore,
            filled: s.filled,
            tipoPenna: s.tipoPenna,
          );
        }
      }
    }
    _state.clearLasso();
    _handleChanged();
  }

  Future<void> _incollaTestoInBolla(Bolla bolla) async {
    try {
      final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
      if (!mounted) return;
      if (clipboardData?.text != null && clipboardData!.text!.isNotEmpty) {
        bolla.testoRiconosciuto = clipboardData.text;
      } else if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Clipboard vuoto')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Errore incolla: ${e.toString()}')),
        );
      }
    }
  }

  Future<void> _aggiungiImmagine(Offset worldPos, {Bolla? parentBubble}) async {
    final sessionImages = widget.session.importedImagePaths;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) {
        return SafeArea(
          child: LayoutBuilder(
            builder: (ctx, constraints) {
              final sheetHeight = math.min(
                constraints.maxHeight,
                sessionImages.isEmpty ? 104.0 : 420.0,
              );
              return SizedBox(
                height: sheetHeight,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FilledButton.icon(
                        onPressed: () => Navigator.pop(ctx, '__new__'),
                        icon: const Icon(Icons.add_photo_alternate_outlined),
                        label: const Text('Importa nuova immagine'),
                      ),
                      if (sessionImages.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        const Text(
                          'Immagini pronte da incollare',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: GridView.builder(
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 3,
                                  mainAxisSpacing: 8,
                                  crossAxisSpacing: 8,
                                ),
                            itemCount: sessionImages.length,
                            itemBuilder: (_, i) {
                              final path = sessionImages[i];
                              return GestureDetector(
                                onTap: () => Navigator.pop(ctx, path),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.file(
                                    File(path),
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
    if (choice == null || !mounted) return;
    String? path;
    if (choice == '__new__') {
      try {
        final result = await FilePicker.platform.pickFiles(
          type: FileType.image,
          allowMultiple: true,
          compressionQuality: 0,
        );
        if (!mounted) return;
        final paths =
            result?.files.map((f) => f.path).whereType<String>().toList() ??
            const [];
        for (final p in paths) {
          widget.session.addImportedImage(p);
        }
        path = paths.isNotEmpty ? paths.first : null;
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Errore aggiunta immagine: $e')),
          );
        }
        return;
      }
    } else {
      path = choice;
    }
    if (path != null) {
      var imageWidth = 240.0;
      var imageHeight = 240.0;
      var imagePosition = worldPos;
      if (parentBubble != null) {
        ui.Image? decoded = _state.cachedImages[path];
        if (decoded == null) {
          try {
            final bytes = await File(path).readAsBytes();
            if (!mounted) return;
            final codec = await ui.instantiateImageCodec(bytes);
            if (!mounted) {
              codec.dispose();
              return;
            }
            try {
              final frame = await codec.getNextFrame();
              if (!mounted) {
                frame.image.dispose();
                return;
              }
              decoded = frame.image;
            } finally {
              codec.dispose();
            }
            _state.cachedImages[path] = decoded;
          } catch (_) {
            decoded = null;
          }
        }
        if (decoded != null) {
          const margin = 24.0;
          final availableWidth = math.max(
            1.0,
            parentBubble.larghezza - margin * 2,
          );
          final availableHeight = math.max(
            1.0,
            parentBubble.altezza - margin * 2,
          );
          final scale = math.min(
            1.0,
            math.min(
              availableWidth / decoded.width,
              availableHeight / decoded.height,
            ),
          );
          imageWidth = decoded.width * scale;
          imageHeight = decoded.height * scale;
          imagePosition =
              parentBubble.posizione +
              Offset(
                (parentBubble.larghezza - imageWidth) / 2,
                (parentBubble.altezza - imageHeight) / 2,
              );
        } else {
          imageWidth = math.min(
            240.0,
            math.max(1.0, parentBubble.larghezza - 48),
          );
          imageHeight = math.min(
            240.0,
            math.max(1.0, parentBubble.altezza - 48),
          );
          imagePosition =
              parentBubble.posizione +
              Offset(
                (parentBubble.larghezza - imageWidth) / 2,
                (parentBubble.altezza - imageHeight) / 2,
              );
        }
      }
      _state.recordHistory();
      final media = MediaObject(
        id: const Uuid().v4(),
        imagePath: path,
        posizione: imagePosition,
        larghezza: imageWidth,
        altezza: imageHeight,
        parentBubbleId: parentBubble?.id,
      );
      _state.addMedia(media);
      _state.mediaSelezionatoId = media.id;
      _handleChanged();
    }
  }

  void _chiudiModificaTesto() {
    final id = _state.mediaInModificaTestoId;
    if (id == null) return;
    _keyboardFocusRequestVersion++;
    _keyboardTextFocusNode.unfocus();
    final m = _state.mediaById(id);
    if (m != null && m.testo.trim().isEmpty) {
      _state.document.media.removeWhere((x) => x.id == id);
    }
    _state.mediaInModificaTestoId = null;
    _handleChanged();
  }

  // esce dalla modifica della casella di testo corrente
  void chiudiModificaTesto() => _chiudiModificaTesto();

  Widget _keyboardFormatButton(
    IconData icon,
    String tooltip,
    void Function(MediaObject) update,
  ) {
    final media = _state.mediaById(_state.mediaInModificaTestoId ?? '');
    final active =
        media != null &&
        switch (tooltip) {
          'Grassetto' => media.testoGrassetto,
          'Corsivo' => media.testoCorsivo,
          _ => media.testoSottolineato,
        };
    return IconButton(
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      isSelected: active,
      onPressed: media == null
          ? null
          : () {
              update(media);
              _handleChanged();
            },
      icon: Icon(icon, size: 18),
    );
  }

  (int, int) _testoSelezioneRange() {
    final a = _state.testoSelezioneStart ?? 0;
    final b = _state.testoSelezioneEnd ?? 0;
    return a < b ? (a, b) : (b, a);
  }

  void _copiaTestoSelezionato() {
    final m = _state.mediaById(_state.testoSelezioneMediaId ?? '');
    if (m == null) return;
    final (start, end) = _testoSelezioneRange();
    final sub = m.testo.substring(
      start.clamp(0, m.testo.length),
      end.clamp(0, m.testo.length),
    );
    Clipboard.setData(ClipboardData(text: sub));
  }

  void _tagliaTestoSelezionato() {
    _copiaTestoSelezionato();
    _eliminaTestoSelezionato();
  }

  void _eliminaTestoSelezionato() {
    final m = _state.mediaById(_state.testoSelezioneMediaId ?? '');
    if (m == null) return;
    _state.recordHistory();
    final (start, end) = _testoSelezioneRange();
    m.testo = m.testo.replaceRange(
      start.clamp(0, m.testo.length),
      end.clamp(0, m.testo.length),
      '',
    );
    _state.clearTestoSelezione();
    _handleChanged();
  }

  void _selezionaTuttoTesto() {
    final m = _state.mediaById(_state.testoSelezioneMediaId ?? '');
    if (m == null) return;
    _state.testoSelezioneStart = 0;
    _state.testoSelezioneEnd = m.testo.length;
    Clipboard.setData(ClipboardData(text: m.testo));
    _state.testoSelezioneMenuAperto = false;
    setState(() {});
  }

  Widget _espandiButton(LatoBolla lato) {
    return Container(
      width: 60,
      height: 60,
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 6)],
      ),
      child: IconButton(
        icon: const Icon(Icons.add, size: 36, color: Colors.blueAccent),
        onPressed: () {
          _state.espandiCanvas(lato);
          _handleChanged();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (!_fitted &&
            constraints.hasBoundedWidth &&
            constraints.hasBoundedHeight) {
          _viewportSize = Size(constraints.maxWidth, constraints.maxHeight);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted || _fitted) return;
            final viewport = _viewportSize;
            _state.fitToView(viewport);
            _fitted = true;
            setState(() {});
          });
        } else if (constraints.hasBoundedWidth &&
            constraints.hasBoundedHeight) {
          _viewportSize = Size(constraints.maxWidth, constraints.maxHeight);
        }

        final canvasSize = _state.canvasSize;
        final movingMediaId = _isMovingLassoImage
            ? null
            : _isMovingImage
            ? _state.mediaGesto?.id
            : _animatedMediaId;
        final isInfinito = widget.document.formato == CanvasFormato.infinito;
        final canPanOutsideBubblesWithFinger =
            _state.scritturaColDito &&
            ((_state.strumentoAttivo == Strumento.penna &&
                    !_state.pennaScriviFuoriBolle) ||
                (_state.strumentoAttivo == Strumento.evidenziatore &&
                    !_state.evidenziatoreFuoriBolle));
        final selectedMedia = _state.mediaById(_state.mediaSelezionatoId ?? '');
        final selectedPath =
            selectedMedia != null &&
                (selectedMedia.kind == MediaObjectKind.polygon ||
                    selectedMedia.kind == MediaObjectKind.polyline)
            ? selectedMedia
            : null;

        return Stack(
          children: [
            if (_state.modalitaTastiera &&
                _state
                        .mediaById(_state.mediaInModificaTestoId ?? '')
                        ?.parentBubbleId !=
                    null)
              Positioned(
                right: 12,
                top: 76,
                child: Material(
                  elevation: 3,
                  color: Theme.of(context).colorScheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _keyboardFormatButton(
                        Icons.format_bold,
                        'Grassetto',
                        (m) => m.testoGrassetto = !m.testoGrassetto,
                      ),
                      _keyboardFormatButton(
                        Icons.format_italic,
                        'Corsivo',
                        (m) => m.testoCorsivo = !m.testoCorsivo,
                      ),
                      _keyboardFormatButton(
                        Icons.format_underline,
                        'Sottolineato',
                        (m) => m.testoSottolineato = !m.testoSottolineato,
                      ),
                    ],
                  ),
                ),
              ),
            MouseRegion(
              cursor: _state.strumentoAttivo == Strumento.testo
                  ? SystemMouseCursors.precise
                  : MouseCursor.defer,
              child: Listener(
                key: _pointerSurfaceKey,
                behavior: HitTestBehavior.opaque,
                onPointerDown: (event) {
                  // Lo stilo deve chiudere l'editor prima del controllo
                  // dell'overlay, che altrimenti assorbe il tratto sul testo.
                  if (event.kind == PointerDeviceKind.stylus &&
                      _state.mediaInModificaTestoId != null) {
                    final editingMedia = _state.mediaById(
                      _state.mediaInModificaTestoId!,
                    );
                    final shouldDrawThroughText =
                        editingMedia?.kind == MediaObjectKind.testo &&
                        (_state.strumentoAttivo == Strumento.penna ||
                            _state.strumentoAttivo == Strumento.evidenziatore);
                    _chiudiModificaTesto();
                    if (shouldDrawThroughText) {
                      _gestures.ignoreTextMediaOnNextPointerDown(
                        editingMedia!.id,
                      );
                    }
                  }
                  if (_pointerHitsEditingText(event)) {
                    _textEditingPointers.add(event.pointer);
                    return;
                  }
                  final keyboardTap =
                      event.kind == PointerDeviceKind.touch ||
                      (event.kind == PointerDeviceKind.mouse &&
                          (event.buttons & kPrimaryMouseButton) != 0);
                  if (_state.modalitaTastiera && keyboardTap) {
                    final world = _gestures.toWorld(event.localPosition);
                    final media = _gestures.mediaContenente(world);
                    if (media != null &&
                        (media.kind == MediaObjectKind.image ||
                            media.kind == MediaObjectKind.testo)) {
                      _chiudiModificaTesto();
                      _gestures.handlePointerDown(event);
                      return;
                    }
                    final bubble = _gestures.bollaContenente(world);
                    if (bubble != null) {
                      _editBubbleText(bubble);
                    } else {
                      _chiudiModificaTesto();
                    }
                    return;
                  }
                  if (_state.mediaInModificaTestoId != null) {
                    _chiudiModificaTesto();
                  }
                  _gestures.handlePointerDown(event);
                },
                onPointerMove: (event) {
                  if (!_textEditingPointers.contains(event.pointer)) {
                    _gestures.handlePointerMove(event);
                  }
                },
                onPointerUp: (event) {
                  if (_textEditingPointers.remove(event.pointer)) return;
                  _gestures.handlePointerUp(event);
                },
                onPointerCancel: (event) {
                  if (_textEditingPointers.remove(event.pointer)) return;
                  _gestures.handlePointerCancel(event);
                },
                child: RawGestureDetector(
                  gestures: {
                    _BubbleTouchRecognizer:
                        GestureRecognizerFactoryWithHandlers<
                          _BubbleTouchRecognizer
                        >(
                          () => _BubbleTouchRecognizer(
                            shouldClaim: _shouldClaimBubbleTouch,
                          ),
                          (_BubbleTouchRecognizer instance) {},
                        ),
                    _StylusAcceptingRecognizer:
                        GestureRecognizerFactoryWithHandlers<
                          _StylusAcceptingRecognizer
                        >(
                          () => _StylusAcceptingRecognizer(),
                          (_StylusAcceptingRecognizer instance) {},
                        ),
                  },
                  child: ClipRect(
                    child: Stack(
                      children: [
                        if (isInfinito)
                          Positioned.fill(
                            child: ValueListenableBuilder<Matrix4>(
                              valueListenable: _state.transformation,
                              builder: (context, matrix, _) => CustomPaint(
                                painter: _InfiniteBackgroundPainter(
                                  document: widget.document,
                                  transform: matrix,
                                  isDark:
                                      Theme.of(context).brightness ==
                                      Brightness.dark,
                                ),
                              ),
                            ),
                          ),
                        InteractiveViewer(
                          transformationController: _state.transformation,
                          minScale: isInfinito ? 0.02 : 0.04,
                          maxScale: 50.0,
                          boundaryMargin: const EdgeInsets.all(double.infinity),
                          panEnabled:
                              !_gestures.manualTouchPan &&
                              _state.testoCreazionePreview == null &&
                              !_state.pennaAttiva &&
                              _state.modoDito == ModoDito.niente &&
                              !_state.spostaMedia &&
                              !_state.ridimensionaMedia &&
                              (!_state.scritturaColDito ||
                                  _gestures.dueDitaAttive ||
                                  !_gestures.isDrawingTool ||
                                  canPanOutsideBubblesWithFinger),
                          scaleEnabled:
                              !_gestures.manualTouchPan &&
                              _state.modoDito == ModoDito.niente &&
                              !_state.spostaMedia &&
                              !_state.ridimensionaMedia &&
                              (!_state.pennaAttiva ||
                                  (_state.scritturaColDito &&
                                      _state.tocchiAttivi.isNotEmpty)),
                          constrained: false,
                          child: Stack(
                            children: [
                              RepaintBoundary(
                                key: _state.canvasBoundaryKey,
                                child: SizedBox(
                                  width: canvasSize.width + 160,
                                  height: canvasSize.height + 160,
                                  child: Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      Positioned(
                                        left: 80,
                                        top: 80,
                                        width: canvasSize.width,
                                        height: canvasSize.height,
                                        child: RepaintBoundary(
                                          child: CustomPaint(
                                            willChange: true,
                                            isComplex: true,
                                            painter: CanvasPainter(
                                              document: widget.document,
                                              canvasSize: canvasSize,
                                              strokeGlobali:
                                                  _state.strokeGlobali,
                                              strokeCorrente:
                                                  const <PuntoInk>[],
                                              bollaAttiva: _state.bollaAttiva,
                                              bollaSelezionata:
                                                  _state.lastSelectedBubble,
                                              bolle: _state.bolle,
                                              stileBolla: _state.stileBolla,
                                              bollaInCreazione:
                                                  _state.bollaInCreazione,
                                              bollaSorgenteConnessione:
                                                  _state
                                                      .bollaSorgenteConnessione ??
                                                  _state.bollaGesto,
                                              spilloSorgenteConnessioneIndex: _state
                                                  .spilloSorgenteConnessioneIndex,
                                              spilloPartenzaNuovaBollaIndex: _state
                                                  .spilloPartenzaNuovaBollaIndex,
                                              strumentoAttivo:
                                                  _state.strumentoAttivo,
                                              latoNuovaBolla:
                                                  _state.latoNuovaBolla,
                                              bubbleVisuals: _animator.states,
                                              cachedImages: _state.cachedImages,
                                              cachedPdfPages:
                                                  _state.cachedPdfPages,
                                              colorCorrente:
                                                  _state.strumentoAttivo ==
                                                      Strumento.evidenziatore
                                                  ? _state.coloreEvidenziatore
                                                  : _state.coloreCorrente,
                                              opacitaCorrente:
                                                  _state.strumentoAttivo ==
                                                      Strumento.evidenziatore
                                                  ? _state.opacitaEvidenziatore
                                                  : (_state.tipoPenna ==
                                                            TipoPenna.pennarello
                                                        ? _state
                                                              .opacitaPennarello
                                                        : 1.0),
                                              spessoreCorrente:
                                                  _state.strumentoAttivo ==
                                                      Strumento.evidenziatore
                                                  ? _state.spessoreEvidenziatore
                                                  : _state.spessorePenna,
                                              sensibilitaPressione:
                                                  _state.sensibilitaPressione,
                                              densitaMatita:
                                                  _state.densitaMatita,
                                              tipoPennaCorrente:
                                                  _state.strumentoAttivo ==
                                                      Strumento.evidenziatore
                                                  ? TipoPenna.pennarello
                                                  : _state.tipoPenna,
                                              gommaPosizione:
                                                  _state.posizioneGomma,
                                              raggioGomma:
                                                  _gestures.raggioGomma,
                                              mostraGomma:
                                                  _gestures.strumentoGomma &&
                                                  _state.posizioneGomma != null,
                                              formatoFinito:
                                                  widget.document.formato !=
                                                  CanvasFormato.infinito,
                                              lassoPercorso:
                                                  _state.lassoPercorso,
                                              lassoAttivo: _state.lassoAttivo,
                                              bolleSelezionate:
                                                  _state.bolleSelezionate,
                                              strokeSelezionati:
                                                  _state.strokeSelezionati,
                                              strokeSelezionatiInBolla: _state
                                                  .strokeSelezionatiInBolla,
                                              mediaSelezionati:
                                                  _state.mediaSelezionati,
                                              lassoProntoAlDrag:
                                                  _state.lassoProntoAlDrag,
                                              lassoMenuPos: _state.lassoMenuPos,
                                              lassoMenuAperto:
                                                  _state.lassoMenuAperto,
                                              bollaMenuContesto:
                                                  _state.bollaMenuContesto,
                                              bollaAncoraId:
                                                  _state.bollaAncoraId,
                                              bollaAncoraPos:
                                                  _state.bollaAncoraPos,
                                              mediaSelezionatoId:
                                                  _state.mediaSelezionatoId,
                                              profonditaVisibile:
                                                  _state.profonditaVisibile,
                                              mostraCorone:
                                                  _state.strumentoAttivo ==
                                                  Strumento.bolleRe,
                                              mostraAncore:
                                                  _state.strumentoAttivo ==
                                                  Strumento.ancora,
                                              intensitaGradienteGerarchico: _state
                                                  .intensitaGradienteGerarchico,
                                              tema: _state.document.tema,
                                              transform:
                                                  _state.transformation.value,
                                              viewportSize: Size(
                                                constraints.maxWidth,
                                                constraints.maxHeight,
                                              ),
                                              themeBrightness: Theme.of(
                                                context,
                                              ).brightness,
                                              testoCreazionePreview:
                                                  _state.testoCreazionePreview,
                                              mediaInModificaTestoId:
                                                  _state.mediaInModificaTestoId,
                                              testoSelezioneMediaId:
                                                  _state.testoSelezioneMediaId,
                                              testoSelezioneStart:
                                                  _state.testoSelezioneStart,
                                              testoSelezioneEnd:
                                                  _state.testoSelezioneEnd,
                                              modalitaStudio:
                                                  _state.modalitaStudio,
                                              laserStudioPosizione:
                                                  _state.laserStudioAttivo
                                                  ? _state.laserStudioPosizione
                                                  : null,
                                              laserStudioScia:
                                                  _state.laserStudioAttivo &&
                                                      _state
                                                          .laserStudioSciaAttiva
                                                  ? _state.laserStudioScia
                                                  : const [],
                                              modalitaColorazioneStudio: _state
                                                  .modalitaColorazioneStudio,
                                              studioColorSeed:
                                                  _state.studioColorSeed,
                                              excludedMediaId: movingMediaId,
                                              repaint: _canvasFrameTick,
                                              righelloPuntoA:
                                                  _state.strumentoAttivo ==
                                                      Strumento.righello
                                                  ? _state.righelloPuntoA
                                                  : null,
                                              righelloPuntoB:
                                                  _state.strumentoAttivo ==
                                                      Strumento.righello
                                                  ? _state.righelloPuntoB
                                                  : null,
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (movingMediaId != null)
                                        Positioned(
                                          left: 80,
                                          top: 80,
                                          width: canvasSize.width,
                                          height: canvasSize.height,
                                          child: IgnorePointer(
                                            child: RepaintBoundary(
                                              child: CustomPaint(
                                                willChange: true,
                                                painter: CanvasPainter(
                                                  document: widget.document,
                                                  canvasSize: canvasSize,
                                                  strokeGlobali: const [],
                                                  strokeCorrente: const [],
                                                  bollaAttiva:
                                                      _state.bollaAttiva,
                                                  bollaSelezionata:
                                                      _state.lastSelectedBubble,
                                                  bolle: _state.bolle,
                                                  stileBolla: _state.stileBolla,
                                                  cachedImages:
                                                      _state.cachedImages,
                                                  mediaSelezionatoId:
                                                      _state.mediaSelezionatoId,
                                                  tema: _state.document.tema,
                                                  transform: _state
                                                      .transformation
                                                      .value,
                                                  viewportSize: Size(
                                                    constraints.maxWidth,
                                                    constraints.maxHeight,
                                                  ),
                                                  isolatedMediaId:
                                                      movingMediaId,
                                                  isolatedMediaRectProvider:
                                                      _animatedMediaVisualRect,
                                                  repaint: _canvasFrameTick,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      Positioned(
                                        left: 80,
                                        top: 80,
                                        width: canvasSize.width,
                                        height: canvasSize.height,
                                        child: IgnorePointer(
                                          child: RepaintBoundary(
                                            child: CustomPaint(
                                              painter: LiveStrokePainter(
                                                state: _state,
                                                animator: _animator,
                                                repaint: _liveStrokeTick,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (widget.document.formato !=
                                              CanvasFormato.infinito &&
                                          widget.document.pagine.isNotEmpty)
                                        ...(() {
                                          final p0 =
                                              widget.document.pagine.first;
                                          final baseSize =
                                              widget.document.pageSize;
                                          final gap = NoteDocument.gapPagine;
                                          final p0CenterX =
                                              80 +
                                              p0.dx * (baseSize.width + gap) +
                                              baseSize.width / 2;
                                          final p0CenterY =
                                              80 +
                                              p0.dy * (baseSize.height + gap) +
                                              baseSize.height / 2;

                                          return [
                                            Positioned(
                                              left: 20,
                                              top: p0CenterY - 30,
                                              child: _espandiButton(
                                                LatoBolla.sinistro,
                                              ),
                                            ),
                                            Positioned(
                                              right: 20,
                                              top: p0CenterY - 30,
                                              child: _espandiButton(
                                                LatoBolla.destro,
                                              ),
                                            ),
                                            Positioned(
                                              top: 20,
                                              left: p0CenterX - 30,
                                              child: _espandiButton(
                                                LatoBolla.sopra,
                                              ),
                                            ),
                                            Positioned(
                                              bottom: 20,
                                              left: p0CenterX - 30,
                                              child: _espandiButton(
                                                LatoBolla.basso,
                                              ),
                                            ),
                                          ];
                                        })(),
                                    ],
                                  ),
                                ),
                              ),
                              if (_state.mediaInModificaTestoId != null &&
                                  _state
                                          .mediaById(
                                            _state.mediaInModificaTestoId!,
                                          )
                                          ?.kind ==
                                      MediaObjectKind.testo)
                                _buildTextEditOverlay(
                                  _state.mediaById(
                                    _state.mediaInModificaTestoId!,
                                  )!,
                                  followsCanvasTransform: true,
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (isInfinito)
              Positioned(
                right: 16,
                bottom: 16,
                child: Builder(
                  builder: (ctx) {
                    final schemasCount = _state.computeSchemaBounds().length;
                    final label = schemasCount > 1
                        ? 'Schema ${(_state.schemaCycleIndex % schemasCount) + 1}/$schemasCount'
                        : 'Torna allo schema';
                    return Tooltip(
                      message: schemasCount > 1
                          ? 'Torna allo schema (tocca ancora per ciclare tra gli schemi)'
                          : 'Torna allo schema',
                      child: FilledButton.tonalIcon(
                        onPressed: () {
                          _state.cycleToNextSchema(_viewportSize);
                          setState(() {});
                        },
                        icon: const Icon(Icons.my_location, size: 18),
                        label: Text(label),
                      ),
                    );
                  },
                ),
              ),
            if (_state.strumentoAttivo == Strumento.bolleRe)
              Positioned(
                right: 8,
                top: 120,
                bottom: 120,
                child: Container(
                  width: 52,
                  decoration: BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.surface.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Theme.of(context).dividerColor),
                  ),
                  child: RotatedBox(
                    quarterTurns: 3,
                    child: Slider(
                      value: _state.profonditaVisibile.toDouble().clamp(
                        0.0,
                        20.0,
                      ),
                      min: 0,
                      max: 20,
                      divisions: 20,
                      onChanged: (v) {
                        _state.profonditaVisibile = v.round();
                        setState(() {});
                      },
                    ),
                  ),
                ),
              ),
            if (_state.mediaInModificaTestoId != null &&
                _state.mediaById(_state.mediaInModificaTestoId!) != null &&
                _state.mediaById(_state.mediaInModificaTestoId!)!.kind ==
                    MediaObjectKind.tabella)
              TabellaEditOverlay(
                key: ValueKey(_state.mediaInModificaTestoId),
                media: _state.mediaById(_state.mediaInModificaTestoId!)!,
                transform: _state.transformation.value,
                canvasInset: const Offset(80, 80),
                onChanged: (_) => _handleChanged(),
                onDismiss: _chiudiModificaTesto,
              ),
            if (_state.testoSelezioneMenuAperto &&
                _state.testoSelezioneMenuPos != null &&
                _state.testoSelezioneMediaId != null)
              _ContextMenuOverlay(
                screenPos: _worldToScreen(
                  _state.testoSelezioneMenuPos!,
                  _state.transformation.value,
                ),
                items: [
                  _ContextMenuItem(
                    icon: Icons.copy,
                    label: 'Copia',
                    onTap: _copiaTestoSelezionato,
                  ),
                  _ContextMenuItem(
                    icon: Icons.cut,
                    label: 'Taglia',
                    onTap: _tagliaTestoSelezionato,
                  ),
                  _ContextMenuItem(
                    icon: Icons.delete_outline,
                    label: 'Elimina',
                    destructive: true,
                    onTap: _eliminaTestoSelezionato,
                  ),
                  _ContextMenuItem(
                    icon: Icons.select_all,
                    label: 'Seleziona tutto',
                    onTap: _selezionaTuttoTesto,
                  ),
                ],
                onDismiss: () {
                  _state.testoSelezioneMenuAperto = false;
                  _state.clearTestoSelezione();
                  setState(() {});
                },
              ),
            if (_state.lassoMenuAperto && _state.lassoMenuPos != null)
              _LassoMenuOverlay(
                worldPos: _state.lassoMenuPos!,
                transform: _state.transformation.value,
                showColorPicker:
                    !_state.mediaSelezionati.isNotEmpty ||
                    !_state.mediaSelezionati.every(
                      (media) => media.kind == MediaObjectKind.image,
                    ),
                onDismiss: () {
                  _state.clearLasso();
                  setState(() {});
                },
                onCopy: () {
                  _copiaSelezione();
                  setState(() {});
                },
                onCut: () {
                  _state.recordHistory();
                  _tagliaSelezione();
                  setState(() {});
                },
                onDuplicate: () {
                  _state.recordHistory();
                  _state.copiaSelezioneLasso();
                  final newPos = _state.lassoMenuPos! + const Offset(24, 24);
                  _state.incollaBolle(newPos);
                  _state.lassoMenuPos = newPos;
                  _state.lassoMenuAperto = true;
                  setState(() {});
                },
                onDelete: () {
                  _state.recordHistory();
                  _eliminaSelezione();
                  setState(() {});
                },
                onChangeColor: (color) {
                  _state.recordHistory();
                  _cambiaColareSelezione(color);
                  setState(() {});
                },
              ),
            // overlay menu long-press spazio vuoto
            if (_state.spazioVuotoMenuAperto &&
                _state.spazioVuotoMenuPos != null)
              _SpazioVuotoMenuOverlay(
                worldPos: _state.spazioVuotoMenuPos!,
                transform: _state.transformation.value,
                hasClipboard: _state.hasClipboardData,
                onDismiss: () {
                  _state.spazioVuotoMenuAperto = false;
                  _state.spazioVuotoMenuPos = null;
                  setState(() {});
                },
                onPaste: () {
                  _state.recordHistory();
                  _state.incollaBolle(_state.spazioVuotoMenuPos!);
                  _state.spazioVuotoMenuAperto = false;
                  _state.spazioVuotoMenuPos = null;
                  _handleChanged();
                  setState(() {});
                },
                onAddImage: () {
                  final pos = _state.spazioVuotoMenuPos!;
                  _state.spazioVuotoMenuAperto = false;
                  _state.spazioVuotoMenuPos = null;
                  _aggiungiImmagine(pos);
                },
              ),
            if (_state.paginaMenuAperto &&
                _state.paginaMenuPos != null &&
                _state.paginaMenuPageOffset != null)
              _PaginaMenuOverlay(
                worldPos: _state.paginaMenuPos!,
                transform: _state.transformation.value,
                onDismiss: () {
                  _state.paginaMenuAperto = false;
                  _state.paginaMenuPos = null;
                  _state.paginaMenuPageOffset = null;
                  setState(() {});
                },
                onDelete: () {
                  _state.recordHistory();
                  final pageIndex = _state.document.pagine.indexOf(
                    _state.paginaMenuPageOffset!,
                  );
                  if (pageIndex >= 0) {
                    final baseSize = _state.document.pageSize;
                    final gap = NoteDocument.gapPagine;

                    final p = _state.document.pagine[pageIndex];
                    final pageRect = Rect.fromLTWH(
                      p.dx * (baseSize.width + gap),
                      p.dy * (baseSize.height + gap),
                      baseSize.width,
                      baseSize.height,
                    );

                    // remove content of the deleted page
                    _state.bolle.removeWhere(
                      (b) => pageRect.contains(b.centro),
                    );
                    _state.strokeGlobali.removeWhere(
                      (s) =>
                          s.punti.any((pt) => pageRect.contains(pt.posizione)),
                    );

                    final oldPositions = List<Offset>.from(
                      _state.document.pagine,
                    );
                    _state.document.pagine.removeAt(pageIndex);

                    // le pagine successive scalano al posto della precedente
                    for (
                      int i = pageIndex;
                      i < _state.document.pagine.length;
                      i++
                    ) {
                      final oldP = _state.document.pagine[i];
                      final newP =
                          oldPositions[i]; // Position it takes (from the previous page)

                      final deltaX =
                          (newP.dx - oldP.dx) * (baseSize.width + gap);
                      final deltaY =
                          (newP.dy - oldP.dy) * (baseSize.height + gap);
                      final shift = Offset(deltaX, deltaY);

                      final oldR = Rect.fromLTWH(
                        oldP.dx * (baseSize.width + gap),
                        oldP.dy * (baseSize.height + gap),
                        baseSize.width,
                        baseSize.height,
                      );

                      for (final b in _state.bolle) {
                        if (oldR.contains(b.centro)) {
                          b.posizione += shift;
                        }
                      }

                      for (final s in _state.strokeGlobali) {
                        if (s.punti.any((pt) => oldR.contains(pt.posizione))) {
                          for (final pt in s.punti) {
                            pt.posizione += shift;
                          }
                        }
                      }

                      _state.document.pagine[i] = newP;
                    }

                    if (_state.paginaAttiva == p ||
                        !_state.document.pagine.contains(_state.paginaAttiva)) {
                      _state.paginaAttiva = _state.document.pagine.first;
                    }
                  }

                  _state.paginaMenuAperto = false;
                  _state.paginaMenuPos = null;
                  _state.paginaMenuPageOffset = null;
                  _handleChanged();
                  setState(() {});

                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: const Text('Pagina eliminata'),
                      action: SnackBarAction(
                        label: 'Annulla',
                        onPressed: () {
                          _state.undo();
                          _handleChanged();
                          setState(() {});
                        },
                      ),
                    ),
                  );
                },
              ),
            FloatingColorPalette(
              session: widget.session,
              state: _state,
              onChanged: _handleChanged,
            ),
            if (selectedPath != null)
              Positioned(
                right: 12,
                top: 12,
                child: Material(
                  elevation: 3,
                  shape: const CircleBorder(),
                  color: Theme.of(context).colorScheme.surface,
                  child: IconButton(
                    tooltip: selectedPath.vertexLocked
                        ? 'Sblocca i vertici'
                        : 'Blocca la forma',
                    icon: Icon(
                      selectedPath.vertexLocked ? Icons.lock : Icons.lock_open,
                    ),
                    onPressed: () {
                      setState(
                        () => selectedPath.vertexLocked =
                            !selectedPath.vertexLocked,
                      );
                      _handleChanged();
                    },
                  ),
                ),
              ),
            if (_state.bollaMenuAperto &&
                _state.bollaMenuPos != null &&
                _state.bollaMenuContesto != null)
              _BollaMenuOverlay(
                worldPos: _state.bollaMenuPos!,
                transform: _state.transformation.value,
                bolla: _state.bollaMenuContesto!,
                onDismiss: () {
                  _state.bollaMenuAperto = false;
                  _state.bollaMenuContesto = null;
                  setState(() {});
                },
                onFitToText: () {
                  final bolla = _state.bollaMenuContesto;
                  _state.bollaMenuAperto = false;
                  _state.bollaMenuContesto = null;
                  setState(() {});
                  if (bolla != null) _adattaBollaAlTesto(bolla);
                },
                onCopy: () {
                  if (_state.bollaMenuContesto != null) {
                    _state.copiaBolla(_state.bollaMenuContesto!);
                  }
                  _state.bollaMenuAperto = false;
                  _state.bollaMenuContesto = null;
                  setState(() {});
                },
                onDuplicate: () {
                  _state.recordHistory();
                  final b = _state.bollaMenuContesto;
                  if (b != null) {
                    final nuovoId = const Uuid().v4();
                    final nuovaBolla = Bolla(
                      id: nuovoId,
                      posizione: b.posizione + const Offset(24, 24),
                      larghezza: b.larghezza,
                      altezza: b.altezza,
                      strokes: List.from(b.strokes),
                      coloreSfondo: b.coloreSfondo,
                      coloreGerarchico: b.coloreGerarchico,
                      connessioni: [],
                    );
                    _state.bolle.add(nuovaBolla);
                    _state.bolleSelezionate = {nuovoId};
                    _state.strokeSelezionati.clear();
                    _state.strokeSelezionatiInBolla.clear();
                    _state.mediaSelezionati.clear();
                    _state.lassoMenuPos = nuovaBolla.centro;
                    _state.lassoMenuAperto = true;
                  }
                  _state.bollaMenuAperto = false;
                  _state.bollaMenuContesto = null;
                  _handleChanged();
                },
                onCut: () {
                  _state.recordHistory();
                  if (_state.bollaMenuContesto != null) {
                    _state.copiaBolla(_state.bollaMenuContesto!);
                  }
                  _state.bolle.remove(_state.bollaMenuContesto);
                  _state.bollaMenuAperto = false;
                  _state.bollaMenuContesto = null;
                  _handleChanged();
                },
                onDelete: () {
                  _state.recordHistory();
                  _state.bolle.remove(_state.bollaMenuContesto);
                  _state.bollaMenuAperto = false;
                  _state.bollaMenuContesto = null;
                  _handleChanged();
                },
                onChangeColor: (color) {
                  _state.recordHistory();
                  final b = _state.bollaMenuContesto;
                  if (b != null) {
                    b.strokes = b.strokes
                        .map(
                          (s) => Stroke(
                            s.punti,
                            colore: color,
                            opacita: s.opacita,
                            spessoreBase: s.spessoreBase,
                            evidenziatore: s.evidenziatore,
                            filled: s.filled,
                            tipoPenna: s.tipoPenna,
                          ),
                        )
                        .toList();
                  }
                  _state.bollaMenuAperto = false;
                  _state.bollaMenuContesto = null;
                  _handleChanged();
                },
                onChangeSfondo: (color) {
                  _state.recordHistory();
                  _state.bollaMenuContesto?.coloreSfondo = color;
                  _state.bollaMenuAperto = false;
                  _state.bollaMenuContesto = null;
                  _handleChanged();
                },
                onPipettaSfondo: () {
                  final b = _state.bollaMenuContesto;
                  _state.bollaMenuAperto = false;
                  _state.bollaMenuContesto = null;
                  _state.pipetteAttiva = true;
                  _state.pipetteTarget = PipetteTarget.sfondoBolla;
                  _state.bollaPipetteTarget = b;
                  setState(() {});
                },
                onPaste: () {
                  _state.recordHistory();
                  final b = _state.bollaMenuContesto;
                  if (b != null) {
                    if (_state.clipboardStrokes.isNotEmpty) {
                      _state.incollaStrokesInBolla(
                        b,
                        _state.bollaMenuPos ?? b.centro,
                      );
                    }
                    if (_state.clipboardMedia.isNotEmpty) {
                      _state.incollaMediaInBolla(
                        b,
                        _state.bollaMenuPos ?? b.centro,
                      );
                    }
                    if (_state.clipboardStrokes.isEmpty &&
                        _state.clipboardMedia.isEmpty) {
                      _incollaTestoInBolla(b);
                    }
                  }
                  _state.bollaMenuAperto = false;
                  _state.bollaMenuContesto = null;
                  _handleChanged();
                },
                onPasteImage: () {
                  final bubble = _state.bollaMenuContesto;
                  final images = _state.clipboardMedia
                      .where((media) => media.kind == MediaObjectKind.image)
                      .toList();
                  if (bubble != null && images.isNotEmpty) {
                    _state.recordHistory();
                    _state.incollaMediaInBolla(
                      bubble,
                      _state.bollaMenuPos ?? bubble.centro,
                      media: images,
                    );
                    _handleChanged();
                  } else if (bubble != null) {
                    final position = _state.bollaMenuPos ?? bubble.centro;
                    _state.bollaMenuAperto = false;
                    _state.bollaMenuContesto = null;
                    setState(() {});
                    _aggiungiImmagine(position, parentBubble: bubble);
                    return;
                  }
                  _state.bollaMenuAperto = false;
                  _state.bollaMenuContesto = null;
                },
                onAddImage: () {
                  final b = _state.bollaMenuContesto;
                  final pos = _state.bollaMenuPos ?? b?.centro ?? Offset.zero;
                  _state.bollaMenuAperto = false;
                  _state.bollaMenuContesto = null;
                  setState(() {});
                  _aggiungiImmagine(pos, parentBubble: b);
                },
              ),
          ],
        );
      },
    );
  }
}

// overlay condiviso per i menu contestuali

class _ContextMenuOverlay extends StatelessWidget {
  final Offset screenPos;
  final Rect? anchorRect;
  final double preferredWidth;
  final List<_ContextMenuItem> items;
  final VoidCallback onDismiss;
  final bool dismissOnTapOutside;

  const _ContextMenuOverlay({
    required this.screenPos,
    this.anchorRect,
    this.preferredWidth = 184,
    required this.items,
    required this.onDismiss,
    this.dismissOnTapOutside = true,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        final menuWidth = math.min(preferredWidth, size.width - 16.0);
        return Stack(
          children: [
            if (dismissOnTapOutside)
              Positioned.fill(
                child: GestureDetector(
                  onTap: onDismiss,
                  behavior: HitTestBehavior.opaque,
                  child: const SizedBox.expand(),
                ),
              ),
            Positioned.fill(
              child: CustomSingleChildLayout(
                delegate: _ContextMenuLayoutDelegate(
                  viewport: size,
                  screenPos: screenPos,
                  anchorRect: anchorRect,
                  maxWidth: menuWidth,
                ),
                child: Material(
                  elevation: 8,
                  borderRadius: BorderRadius.circular(14),
                  color: Colors.white,
                  child: SingleChildScrollView(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: SizedBox(
                        width: menuWidth - 12,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: items.map((item) {
                            if (item.isColorPicker) {
                              return _ColorRow(
                                label: item.label,
                                colors: item.colors ?? _writingColors,
                                onColor: (c) {
                                  item.onColor?.call(c);
                                  onDismiss();
                                },
                              );
                            }
                            return InkWell(
                              onTap: item.onTap == null
                                  ? null
                                  : () {
                                      item.onTap?.call();
                                      if (item.dismissOnTap) {
                                        onDismiss();
                                      }
                                    },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 10,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      item.icon,
                                      size: 18,
                                      color: item.destructive
                                          ? Colors.red
                                          : Colors.black87,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        item.label,
                                        softWrap: true,
                                        style: TextStyle(
                                          fontSize: 14,
                                          color: item.destructive
                                              ? Colors.red
                                              : Colors.black87,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ContextMenuLayoutDelegate extends SingleChildLayoutDelegate {
  final Size viewport;
  final Offset screenPos;
  final Rect? anchorRect;
  final double maxWidth;

  const _ContextMenuLayoutDelegate({
    required this.viewport,
    required this.screenPos,
    required this.anchorRect,
    required this.maxWidth,
  });

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(
        maxWidth: math.max(0.0, math.min(maxWidth, viewport.width - 16.0)),
        maxHeight: math.max(0.0, viewport.height - 16.0),
      );

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final anchor = anchorRect;
    double left;
    double top;
    if (anchor != null) {
      const gap = 10.0;
      final roomRight = size.width - anchor.right - gap;
      final roomLeft = anchor.left - gap;
      if (roomRight >= childSize.width || roomRight >= roomLeft) {
        left = anchor.right + gap;
      } else {
        left = anchor.left - childSize.width - gap;
      }
      top = anchor.center.dy - childSize.height / 2;
    } else {
      left = screenPos.dx;
      top = screenPos.dy;
    }
    left = left.clamp(8.0, math.max(8.0, size.width - childSize.width - 8.0));
    top = top.clamp(8.0, math.max(8.0, size.height - childSize.height - 8.0));
    return Offset(left, top);
  }

  @override
  bool shouldRelayout(covariant _ContextMenuLayoutDelegate oldDelegate) =>
      oldDelegate.viewport != viewport ||
      oldDelegate.screenPos != screenPos ||
      oldDelegate.anchorRect != anchorRect ||
      oldDelegate.maxWidth != maxWidth;
}

class _ContextMenuItem {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool destructive;
  final bool isColorPicker;
  final void Function(Color)? onColor;
  final List<Color>? colors;
  final bool dismissOnTap;

  const _ContextMenuItem({
    this.icon = Icons.circle,
    this.label = '',
    this.onTap,
    this.destructive = false,
    this.isColorPicker = false,
    this.onColor,
    this.colors,
    this.dismissOnTap = true,
  });
}

const _writingColors = [
  Color(0xFF202124),
  Color(0xFFB3261E),
  Color(0xFF174EA6),
  Color(0xFF137333),
  Color(0xFFB06000),
  Color(0xFF8430CE),
];

const _pastelBubbleColors = [
  Color(0xFFFFF1C7),
  Color(0xFFFADADD),
  Color(0xFFDDEBF7),
  Color(0xFFDFF2E1),
  Color(0xFFE9DDF7),
  Color(0xFFFCE4D6),
];

class _ColorRow extends StatelessWidget {
  final String label;
  final List<Color> colors;
  final void Function(Color) onColor;
  const _ColorRow({
    required this.label,
    required this.colors,
    required this.onColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 4),
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final color in colors)
                  GestureDetector(
                    onTap: () => onColor(color),
                    onLongPress: () async {
                      final selected = await showDialog<Color>(
                        context: context,
                        builder: (_) => ColorWheelDialog(coloreIniziale: color),
                      );
                      if (context.mounted && selected != null) {
                        onColor(selected);
                      }
                    },
                    child: Container(
                      width: 22,
                      height: 22,
                      margin: const EdgeInsets.only(right: 6),
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.black12, width: 1),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Offset _worldToScreen(Offset worldPos, Matrix4 transform) {
  return MatrixUtils.transformPoint(transform, worldPos + const Offset(80, 80));
}

class _LassoMenuOverlay extends StatelessWidget {
  final Offset worldPos;
  final Matrix4 transform;
  final VoidCallback onDismiss;
  final VoidCallback onCopy;
  final VoidCallback onCut;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;
  final void Function(Color) onChangeColor;
  final bool showColorPicker;

  const _LassoMenuOverlay({
    required this.worldPos,
    required this.transform,
    required this.onDismiss,
    required this.onCopy,
    required this.onCut,
    required this.onDuplicate,
    required this.onDelete,
    required this.onChangeColor,
    this.showColorPicker = true,
  });

  @override
  Widget build(BuildContext context) {
    final screenPos = _worldToScreen(worldPos, transform);
    return _ContextMenuOverlay(
      screenPos: screenPos,
      onDismiss: onDismiss,
      dismissOnTapOutside: false,
      items: [
        _ContextMenuItem(
          icon: Icons.copy_outlined,
          label: 'Copia',
          onTap: onCopy,
        ),
        _ContextMenuItem(
          icon: Icons.content_cut,
          label: 'Taglia',
          onTap: onCut,
        ),
        _ContextMenuItem(
          icon: Icons.copy_all_outlined,
          label: 'Duplica',
          onTap: onDuplicate,
          dismissOnTap: false,
        ),
        _ContextMenuItem(
          icon: Icons.delete_outline,
          label: 'Elimina',
          onTap: onDelete,
          destructive: true,
        ),
        if (showColorPicker)
          _ContextMenuItem(
            isColorPicker: true,
            onColor: onChangeColor,
            icon: Icons.circle,
            label: '',
          ),
      ],
    );
  }
}

class _PaginaMenuOverlay extends StatelessWidget {
  final Offset worldPos;
  final Matrix4 transform;
  final VoidCallback onDismiss;
  final VoidCallback onDelete;

  const _PaginaMenuOverlay({
    required this.worldPos,
    required this.transform,
    required this.onDismiss,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final screenPos = _worldToScreen(worldPos, transform);
    return _ContextMenuOverlay(
      screenPos: screenPos,
      onDismiss: onDismiss,
      items: [
        _ContextMenuItem(
          icon: Icons.delete_outline,
          label: 'Elimina Pagina',
          onTap: onDelete,
          destructive: true,
        ),
      ],
    );
  }
}

class _BollaMenuOverlay extends StatelessWidget {
  final Offset worldPos;
  final Matrix4 transform;
  final Bolla bolla;
  final VoidCallback onDismiss;
  final VoidCallback onFitToText;
  final VoidCallback onCopy;
  final VoidCallback onCut;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;
  final VoidCallback onPaste;
  final VoidCallback onPasteImage;
  final VoidCallback onAddImage;
  final void Function(Color) onChangeColor;
  final void Function(Color) onChangeSfondo;
  final VoidCallback onPipettaSfondo;

  const _BollaMenuOverlay({
    required this.worldPos,
    required this.transform,
    required this.bolla,
    required this.onDismiss,
    required this.onFitToText,
    required this.onCopy,
    required this.onCut,
    required this.onDuplicate,
    required this.onDelete,
    required this.onPaste,
    required this.onPasteImage,
    required this.onAddImage,
    required this.onChangeColor,
    required this.onChangeSfondo,
    required this.onPipettaSfondo,
  });

  @override
  Widget build(BuildContext context) {
    final screenPos = _worldToScreen(worldPos, transform);
    final anchorRect = Rect.fromPoints(
      _worldToScreen(bolla.posizione, transform),
      _worldToScreen(
        bolla.posizione + Offset(bolla.larghezza, bolla.altezza),
        transform,
      ),
    );
    return _ContextMenuOverlay(
      screenPos: screenPos,
      anchorRect: anchorRect,
      preferredWidth: 220,
      onDismiss: onDismiss,
      items: [
        _ContextMenuItem(
          icon: Icons.fit_screen_outlined,
          label: 'Adatta al testo',
          onTap: onFitToText,
        ),
        _ContextMenuItem(
          icon: Icons.copy_outlined,
          label: 'Copia',
          onTap: onCopy,
        ),
        _ContextMenuItem(
          icon: Icons.content_cut,
          label: 'Taglia',
          onTap: onCut,
        ),
        _ContextMenuItem(
          icon: Icons.copy_all_outlined,
          label: 'Duplica',
          onTap: onDuplicate,
        ),
        _ContextMenuItem(
          icon: Icons.paste_outlined,
          label: 'Incolla',
          onTap: onPaste,
        ),
        _ContextMenuItem(
          icon: Icons.image_outlined,
          label: 'Incolla immagine',
          onTap: onPasteImage,
        ),
        _ContextMenuItem(
          icon: Icons.delete_outline,
          label: 'Elimina',
          onTap: onDelete,
          destructive: true,
        ),
        _ContextMenuItem(
          isColorPicker: true,
          onColor: onChangeColor,
          icon: Icons.circle,
          label: 'Colore scritta',
          colors: _writingColors,
        ),
        _ContextMenuItem(
          isColorPicker: true,
          onColor: onChangeSfondo,
          icon: Icons.circle,
          label: 'Sfondo bolla',
          colors: _pastelBubbleColors,
        ),
        _ContextMenuItem(
          icon: Icons.colorize,
          label: 'Pipetta sfondo',
          onTap: onPipettaSfondo,
        ),
        _ContextMenuItem(
          icon: Icons.add_photo_alternate_outlined,
          label: 'Aggiungi immagine',
          onTap: onAddImage,
        ),
      ],
    );
  }
}

class _SpazioVuotoMenuOverlay extends StatelessWidget {
  final Offset worldPos;
  final Matrix4 transform;
  final bool hasClipboard;
  final VoidCallback onDismiss;
  final VoidCallback onPaste;
  final VoidCallback onAddImage;

  const _SpazioVuotoMenuOverlay({
    required this.worldPos,
    required this.transform,
    required this.hasClipboard,
    required this.onDismiss,
    required this.onPaste,
    required this.onAddImage,
  });

  @override
  Widget build(BuildContext context) {
    final screenPos = _worldToScreen(worldPos, transform);
    final items = <_ContextMenuItem>[];

    if (hasClipboard) {
      items.add(
        _ContextMenuItem(
          icon: Icons.paste_outlined,
          label: 'Incolla',
          onTap: onPaste,
        ),
      );
    } else {
      // avvisa se gli appunti sono vuoti
      items.add(
        _ContextMenuItem(
          icon: Icons.info_outline,
          label: 'Clipboard vuoto',
          onTap: null,
        ),
      );
    }
    items.add(
      _ContextMenuItem(
        icon: Icons.image_outlined,
        label: 'Aggiungi Immagine',
        onTap: onAddImage,
      ),
    );

    return _ContextMenuOverlay(
      screenPos: screenPos,
      onDismiss: onDismiss,
      items: items,
    );
  }
}

class _InfiniteBackgroundPainter extends CustomPainter {
  final NoteDocument document;
  final Matrix4 transform;
  final bool isDark;

  _InfiniteBackgroundPainter({
    required this.document,
    required this.transform,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final bgColor =
        document.coloreSfondoCustom ??
        (isDark ? const Color(0xFF1E1E1E) : Colors.white);
    canvas.drawRect(Offset.zero & size, Paint()..color = bgColor);

    if (document.sfondo == SfondoDocumento.bianco) return;

    final luminance = bgColor.computeLuminance();
    final lineColor = (luminance < 0.5 ? Colors.white : Colors.black)
        .withValues(alpha: 0.2);

    final inversa = Matrix4.inverted(transform);
    final topLeft = MatrixUtils.transformPoint(inversa, Offset.zero);
    final bottomRight = MatrixUtils.transformPoint(
      inversa,
      Offset(size.width, size.height),
    );

    final scale = transform.getMaxScaleOnAxis().clamp(0.001, 100.0);
    double passo = 40.0;
    while (passo * scale < 16.0 && passo < 20480.0) {
      passo *= 2.0;
    }
    final startX = (topLeft.dx / passo).floor() * passo;
    final endX = (bottomRight.dx / passo).ceil() * passo;
    final startY = (topLeft.dy / passo).floor() * passo;
    final endY = (bottomRight.dy / passo).ceil() * passo;

    canvas.save();
    canvas.transform(transform.storage);

    if (document.sfondo == SfondoDocumento.puntini) {
      final points = <Offset>[];
      for (double x = startX; x <= endX; x += passo) {
        for (double y = startY; y <= endY; y += passo) {
          points.add(Offset(x, y));
        }
      }
      if (points.isNotEmpty) {
        canvas.drawPoints(
          ui.PointMode.points,
          points,
          Paint()
            ..color = lineColor
            ..strokeWidth = (3.0 / scale).clamp(1.5, 60.0)
            ..strokeCap = StrokeCap.round,
        );
      }
    } else if (document.sfondo == SfondoDocumento.quadretti) {
      final p = Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = (1.0 / scale).clamp(0.5, 20.0);
      for (double x = startX; x <= endX; x += passo) {
        canvas.drawLine(Offset(x, startY), Offset(x, endY), p);
      }
      for (double y = startY; y <= endY; y += passo) {
        canvas.drawLine(Offset(startX, y), Offset(endX, y), p);
      }
    } else if (document.sfondo == SfondoDocumento.righe) {
      final p = Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = (1.0 / scale).clamp(0.5, 20.0);
      for (double y = startY; y <= endY; y += passo) {
        canvas.drawLine(Offset(startX, y), Offset(endX, y), p);
      }
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _InfiniteBackgroundPainter old) =>
      old.transform != transform ||
      old.document.sfondo != document.sfondo ||
      old.document.coloreSfondoCustom != document.coloreSfondoCustom ||
      old.isDark != isDark;
}
