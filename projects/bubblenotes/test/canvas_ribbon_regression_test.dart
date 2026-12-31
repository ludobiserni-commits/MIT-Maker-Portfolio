import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:bubblenotes/canvas/bubble_animator.dart';
import 'package:bubblenotes/canvas/canvas_gestures.dart';
import 'package:bubblenotes/canvas/canvas_state.dart';
import 'package:bubblenotes/models/canvas_tool.dart';
import 'package:bubblenotes/models/media_object.dart';
import 'package:bubblenotes/models/note_document.dart';
import 'package:bubblenotes/models/stroke.dart';
import 'package:bubblenotes/painters/canvas_painter.dart';
import 'package:bubblenotes/services/document_session.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('il drag della bolla resta nei quattro bordi della pagina', () {
    final document = NoteDocument.nuovo(
      titolo: 'Bounds',
      formato: CanvasFormato.a4,
    );
    final state = CanvasState(document);
    final session = DocumentSession();
    final gestures = CanvasGestures(
      state: state,
      animator: BubbleAnimator(),
      session: session,
      onChanged: () {},
    );
    addTearDown(gestures.dispose);
    addTearDown(session.dispose);
    addTearDown(state.dispose);

    final bubble = Bolla(id: 'drag-target', posizione: const Offset(40, 50));
    state.document.bolle = [bubble];
    state.bollaGesto = bubble;
    state.offsetDrag = Offset.zero;
    state.modoDito = ModoDito.spostaBolla;
    final page = gestures.rectPagina(state.paginaAttiva);

    void moveTo(Offset worldPosition) {
      final canvasPosition = worldPosition + const Offset(80, 80);
      gestures.handlePointerMove(
        PointerMoveEvent(
          pointer: 1,
          position: MatrixUtils.transformPoint(
            state.transformation.value,
            canvasPosition,
          ),
        ),
      );
    }

    moveTo(const Offset(100, 120));
    expect(bubble.posizione, const Offset(100, 120));
    moveTo(const Offset(-100, -100));
    expect(bubble.posizione, page.topLeft);
    moveTo(const Offset(5000, 5000));
    expect(
      bubble.posizione,
      Offset(page.right - bubble.larghezza, page.bottom - bubble.altezza),
    );

    state.transformation.value = Matrix4.identity()
      ..scaleByDouble(1.75, 1.75, 1.75, 1)
      ..setTranslationRaw(240, -125, 0);
    moveTo(const Offset(-400, 5000));
    expect(bubble.posizione.dx, page.left);
    expect(bubble.posizione.dy, page.bottom - bubble.altezza);

    bubble
      ..larghezza = page.width + 100
      ..altezza = page.height + 100;
    moveTo(const Offset(5000, 5000));
    expect(bubble.posizione, page.topLeft);
  });

  test(
    'rilascio e cancel dei pointer touch chiudono il gesto multi-finger',
    () {
      final document = NoteDocument.nuovo(
        titolo: 'Pointers',
        formato: CanvasFormato.a4,
      );
      final bubble = Bolla(id: 'touch-target', posizione: const Offset(20, 20));
      document.bolle = [bubble];
      final state = CanvasState(document)..scritturaColDito = true;
      final session = DocumentSession();
      final gestures = CanvasGestures(
        state: state,
        animator: BubbleAnimator(),
        session: session,
        onChanged: () {},
      );
      addTearDown(gestures.dispose);
      addTearDown(session.dispose);
      addTearDown(state.dispose);

      PointerDownEvent down(int pointer, Offset world) => PointerDownEvent(
        pointer: pointer,
        kind: PointerDeviceKind.touch,
        position: world + const Offset(80, 80),
      );

      gestures.handlePointerDown(down(11, const Offset(60, 60)));
      gestures.handlePointerDown(down(12, const Offset(80, 80)));
      expect(state.tocchiAttivi, containsAll([11, 12]));

      gestures.handlePointerUp(
        PointerUpEvent(
          pointer: 11,
          kind: PointerDeviceKind.touch,
          position: const Offset(140, 140),
        ),
      );
      expect(state.tocchiAttivi, isEmpty);
      expect(state.modoDito, ModoDito.niente);

      gestures.handlePointerCancel(
        PointerCancelEvent(
          pointer: 12,
          kind: PointerDeviceKind.touch,
          position: const Offset(160, 160),
        ),
      );
      expect(state.tocchiAttivi, isEmpty);
      expect(state.modoDito, ModoDito.niente);
    },
  );

  test('un dito rilasciato lascia attivo solo il pointer rimanente', () {
    final document = NoteDocument.nuovo(
      titolo: 'Studio pointers',
      formato: CanvasFormato.a4,
    );
    document.bolle = [];
    final state = CanvasState(document)
      ..modalitaStudio = true
      ..scritturaColDito = true;
    final session = DocumentSession();
    final gestures = CanvasGestures(
      state: state,
      animator: BubbleAnimator(),
      session: session,
      onChanged: () {},
    );
    addTearDown(gestures.dispose);
    addTearDown(session.dispose);
    addTearDown(state.dispose);

    PointerDownEvent down(int pointer) => PointerDownEvent(
      pointer: pointer,
      kind: PointerDeviceKind.touch,
      position: Offset(240 + pointer.toDouble(), 240),
    );

    gestures.handlePointerDown(down(21));
    gestures.handlePointerDown(down(22));
    expect(state.tocchiAttivi, containsAll([21, 22]));

    gestures.handlePointerUp(
      const PointerUpEvent(
        pointer: 21,
        kind: PointerDeviceKind.touch,
        position: Offset(261, 240),
      ),
    );
    expect(state.tocchiAttivi, {22});

    gestures.handlePointerCancel(
      const PointerCancelEvent(
        pointer: 22,
        kind: PointerDeviceKind.touch,
        position: Offset(262, 240),
      ),
    );
    expect(state.tocchiAttivi, isEmpty);
  });

  group('penna stilografica e pennello', () {
    for (final tipo in [TipoPenna.stilografica, TipoPenna.pennello]) {
      test('$tipo gestisce tratti vuoti, singoli e con pressione', () async {
        Future<List<int>> render(List<PuntoInk> points) async {
          final recorder = ui.PictureRecorder();
          final canvas = Canvas(recorder);
          CanvasPainter.drawStrokePoints(
            canvas,
            points,
            tipoPenna: tipo,
            spessoreBase: 6,
            sensibilitaPressione: 1.5,
          );
          final picture = recorder.endRecording();
          final image = await picture.toImage(96, 64);
          final data = await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          );
          image.dispose();
          picture.dispose();
          return data!.buffer.asUint8List().toList();
        }

        int alphaPixels(List<int> pixels) {
          var count = 0;
          for (var index = 3; index < pixels.length; index += 4) {
            if (pixels[index] != 0) count++;
          }
          return count;
        }

        final empty = await render(const []);
        final single = await render([PuntoInk(Offset(12, 12), 0.5)]);
        expect(alphaPixels(empty), 0);
        expect(alphaPixels(single), 0);

        final constantPressure = await render([
          PuntoInk(Offset(12, 12), 0.5),
          PuntoInk(Offset(36, 20), 0.5),
          PuntoInk(Offset(54, 42), 0.5),
          PuntoInk(Offset(80, 46), 0.5),
        ]);
        final variedPressure = await render([
          PuntoInk(Offset(12, 12), 0.2),
          PuntoInk(Offset(36, 20), 0.7),
          PuntoInk(Offset(54, 42), 1.0),
          PuntoInk(Offset(80, 46), 0.4),
        ]);
        expect(alphaPixels(constantPressure), greaterThan(0));
        expect(alphaPixels(variedPressure), greaterThan(0));
        expect(variedPressure, isNot(equals(constantPressure)));
      });
    }
  });

  group('blocchi del canvas al rilascio', () {
    (CanvasState, CanvasGestures) prepara() {
      final document = NoteDocument.nuovo(
        titolo: 'Blocchi',
        formato: CanvasFormato.a4,
      );
      document.bolle = [];
      final state = CanvasState(document)..scritturaColDito = true;
      final session = DocumentSession();
      final gestures = CanvasGestures(
        state: state,
        animator: BubbleAnimator(),
        session: session,
        onChanged: () {},
      );
      addTearDown(state.dispose);
      addTearDown(session.dispose);
      addTearDown(gestures.dispose);
      return (state, gestures);
    }

    const margine = Offset(80, 80);

    void giu(CanvasGestures g, int p, Offset w, PointerDeviceKind k) =>
        g.handlePointerDown(
          PointerDownEvent(pointer: p, kind: k, position: w + margine),
        );
    void su(CanvasGestures g, int p, Offset w, PointerDeviceKind k) =>
        g.handlePointerUp(
          PointerUpEvent(pointer: p, kind: k, position: w + margine),
        );
    void traccia(CanvasGestures g, int p, PointerDeviceKind k) {
      giu(g, p, const Offset(400, 500), k);
      for (final punto in const [Offset(430, 520), Offset(470, 540)]) {
        g.handlePointerMove(
          PointerMoveEvent(pointer: p, kind: k, position: punto + margine),
        );
      }
      su(g, p, const Offset(470, 540), k);
    }

    test('in studio il dito evidenzia dopo un tap su un\'immagine', () {
      final (state, gestures) = prepara();
      state
        ..modalitaStudio = true
        ..strumentoAttivo = Strumento.evidenziatore
        ..evidenziatoreFuoriBolle = true;
      state.document.media = [
        MediaObject(
          id: 'img',
          posizione: const Offset(100, 100),
          larghezza: 200,
          altezza: 150,
          imagePath: '',
          kind: MediaObjectKind.image,
        ),
      ];

      giu(gestures, 31, const Offset(150, 150), PointerDeviceKind.touch);
      su(gestures, 31, const Offset(150, 150), PointerDeviceKind.touch);
      traccia(gestures, 32, PointerDeviceKind.touch);

      expect(state.strokeGlobali, hasLength(1));
    });

    test('la penna disegna dopo il contagocce con due dita', () {
      final (state, gestures) = prepara();
      final bolla = Bolla(id: 'b', posizione: const Offset(20, 20));
      state.document.bolle = [bolla];
      state
        ..pipetteAttiva = true
        ..pipetteTarget = PipetteTarget.sfondoBolla
        ..bollaPipetteTarget = bolla;

      giu(gestures, 41, const Offset(60, 60), PointerDeviceKind.touch);
      giu(gestures, 42, const Offset(80, 80), PointerDeviceKind.touch);
      su(gestures, 41, const Offset(60, 60), PointerDeviceKind.touch);
      su(gestures, 42, const Offset(80, 80), PointerDeviceKind.touch);
      traccia(gestures, 43, PointerDeviceKind.stylus);

      expect(state.strokeGlobali, hasLength(1));
    });
  });
}
