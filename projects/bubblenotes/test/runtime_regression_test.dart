import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:bubblenotes/canvas/bubble_animator.dart';
import 'package:bubblenotes/canvas/canvas_gestures.dart';
import 'package:bubblenotes/canvas/canvas_state.dart';

import 'package:bubblenotes/models/note_document.dart';
import 'package:bubblenotes/models/stroke.dart';
import 'package:bubblenotes/services/document_session.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  (CanvasState, CanvasGestures, DocumentSession) createCanvas() {
    SharedPreferences.setMockInitialValues({});
    final document = NoteDocument.nuovo(
      titolo: 'Runtime',
      formato: CanvasFormato.infinito,
    )..bolle = [];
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
    return (state, gestures, session);
  }

  void down(CanvasGestures gestures, int pointer, Offset world) =>
      gestures.handlePointerDown(
        PointerDownEvent(
          pointer: pointer,
          kind: PointerDeviceKind.touch,
          position: world + const Offset(80, 80),
        ),
      );

  void up(CanvasGestures gestures, int pointer, Offset world) =>
      gestures.handlePointerUp(
        PointerUpEvent(
          pointer: pointer,
          kind: PointerDeviceKind.touch,
          position: world + const Offset(80, 80),
        ),
      );

  for (final fingerDrawing in [false, true]) {
    test('redo a tre dita con scrittura $fingerDrawing', () async {
      final (state, gestures, session) = createCanvas();
      await session.initialized;
      state
        ..scritturaColDito = fingerDrawing
        ..pennaScriviFuoriBolle = true;
      state.recordHistory();
      state.bolle.add(Bolla(id: 'redo', posizione: Offset.zero));
      expect(state.undo(), isTrue);
      const points = [Offset(300, 300), Offset(330, 300), Offset(360, 300)];
      for (var i = 0; i < points.length; i++) {
        down(gestures, i + 1, points[i]);
      }
      for (var i = 0; i < points.length; i++) {
        up(gestures, i + 1, points[i]);
      }
      expect(state.bolle.map((b) => b.id), contains('redo'));
      expect(state.strokeGlobali, isEmpty);
    });
  }

  for (final fingerDrawing in [false, true]) {
    test('redo a tre dita sulle bolle con scrittura $fingerDrawing', () async {
      final (state, gestures, session) = createCanvas();
      await session.initialized;
      state.scritturaColDito = fingerDrawing;
      state.document.bolle = [
        Bolla(id: 'base', posizione: const Offset(100, 100)),
      ];
      state.recordHistory();
      state.bolle.add(Bolla(id: 'redo', posizione: const Offset(500, 100)));
      expect(state.undo(), isTrue);
      const points = [Offset(150, 140), Offset(190, 140), Offset(230, 140)];
      for (var i = 0; i < points.length; i++) {
        down(gestures, i + 1, points[i]);
      }
      for (var i = 0; i < points.length; i++) {
        up(gestures, i + 1, points[i]);
      }
      expect(state.bolle.map((b) => b.id), contains('redo'));
    });
  }

  test('un tocco annullato non elimina il redo', () async {
    final (state, gestures, session) = createCanvas();
    await session.initialized;
    state
      ..scritturaColDito = true
      ..pennaScriviFuoriBolle = true;
    state.recordHistory();
    state.bolle.add(Bolla(id: 'redo', posizione: Offset.zero));
    expect(state.undo(), isTrue);
    down(gestures, 1, const Offset(300, 300));
    gestures.handlePointerCancel(
      const PointerCancelEvent(pointer: 1, kind: PointerDeviceKind.touch),
    );
    expect(state.redo(), isTrue);
  });

  test('il tocco usa i soli tipi di freccia abilitati', () async {
    final (state, gestures, session) = createCanvas();
    await session.initialized;
    final connection = Connessione('b', tipo: TipoFreccia.linea);
    state.document
      ..tipiFrecciaAbilitati = {TipoFreccia.diamante}
      ..bolle = [
        Bolla(id: 'a', posizione: Offset.zero, connessioni: [connection]),
        Bolla(id: 'b', posizione: const Offset(600, 0)),
      ];
    down(gestures, 1, const Offset(400, 65));
    up(gestures, 1, const Offset(400, 65));
    expect(connection.tipo, TipoFreccia.diamante);
  });

  test('hit test segue la curva visibile vicino alla partenza', () async {
    final (state, gestures, session) = createCanvas();
    await session.initialized;
    final connection = Connessione('b');
    state.document.bolle = [
      Bolla(id: 'a', posizione: Offset.zero, connessioni: [connection]),
      Bolla(id: 'b', posizione: const Offset(500, 350)),
    ];
    expect(
      gestures.connessioneToccata(const Offset(272, 86))?.conn,
      same(connection),
    );
  });

  test('un cancel estraneo non interrompe il drag attivo', () async {
    final (state, gestures, session) = createCanvas();
    await session.initialized;
    final bubble = Bolla(id: 'b', posizione: const Offset(100, 100));
    state.document.bolle = [bubble];
    down(gestures, 1, const Offset(200, 160));
    gestures.handlePointerCancel(
      const PointerCancelEvent(pointer: 99, kind: PointerDeviceKind.touch),
    );
    gestures.handlePointerMove(
      const PointerMoveEvent(
        pointer: 1,
        kind: PointerDeviceKind.touch,
        position: Offset(310, 260),
      ),
    );
    up(gestures, 1, const Offset(230, 180));
    expect(bubble.posizione, const Offset(130, 120));
  });

  test('dopo il menu e il cancel la bolla accetta un nuovo drag', () async {
    final (state, gestures, session) = createCanvas();
    await session.initialized;
    final bubble = Bolla(id: 'b', posizione: const Offset(100, 100));
    state.document.bolle = [bubble];
    down(gestures, 1, const Offset(200, 160));
    await Future<void>.delayed(const Duration(milliseconds: 600));
    expect(state.bollaMenuAperto, isTrue);
    gestures.handlePointerCancel(
      const PointerCancelEvent(
        pointer: 1,
        kind: PointerDeviceKind.touch,
        position: Offset(280, 240),
      ),
    );
    state.bollaMenuAperto = false;
    state.bollaMenuContesto = null;
    down(gestures, 2, const Offset(200, 160));
    gestures.handlePointerMove(
      const PointerMoveEvent(
        pointer: 2,
        kind: PointerDeviceKind.touch,
        position: Offset(310, 260),
      ),
    );
    up(gestures, 2, const Offset(230, 180));
    expect(bubble.posizione, const Offset(130, 120));
  });
}
