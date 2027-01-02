import 'dart:io';

import 'package:flutter/services.dart';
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
import 'package:bubblenotes/services/document_session.dart';
import 'package:bubblenotes/services/note_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('il resize della bolla conserva il contenuto locale', () async {
    SharedPreferences.setMockInitialValues({});
    final document = NoteDocument.nuovo(
      titolo: 'Resize',
      formato: CanvasFormato.infinito,
    );
    final stroke = Stroke([PuntoInk(const Offset(20, 30), 1)]);
    final bubble = Bolla(
      id: 'bubble',
      posizione: const Offset(100, 100),
      strokes: [stroke],
      spilliRelativi: [const Offset(10, 20)],
    );
    final media = MediaObject(
      id: 'text',
      posizione: const Offset(130, 140),
      larghezza: 80,
      altezza: 40,
      imagePath: '',
      kind: MediaObjectKind.testo,
      parentBubbleId: bubble.id,
      fontSize: 24,
      pathPoints: [const Offset(5, 6)],
    );
    document.bolle = [bubble];
    document.media = [media];
    final state = CanvasState(document);
    final session = DocumentSession();
    await session.initialized;
    final gestures = CanvasGestures(
      state: state,
      animator: BubbleAnimator(),
      session: session,
      onChanged: () {},
    );
    addTearDown(gestures.dispose);
    addTearDown(session.dispose);
    addTearDown(state.dispose);

    void down(Offset world) => gestures.handlePointerDown(
      PointerDownEvent(
        pointer: 1,
        kind: PointerDeviceKind.touch,
        position: world + const Offset(80, 80),
      ),
    );
    void move(Offset world) => gestures.handlePointerMove(
      PointerMoveEvent(
        pointer: 1,
        kind: PointerDeviceKind.touch,
        position: world + const Offset(80, 80),
      ),
    );

    down(const Offset(319, 229));
    expect(state.modoDito, ModoDito.ridimensiona);
    move(const Offset(379, 269));
    expect(Size(bubble.larghezza, bubble.altezza), const Size(280, 170));
    expect(stroke.punti.single.posizione, const Offset(20, 30));
    expect(bubble.spilliRelativi, [const Offset(10, 20)]);
    expect(media.posizione, const Offset(130, 140));
    expect(Size(media.larghezza, media.altezza), const Size(80, 40));
    expect(media.fontSize, 24);
    expect(media.pathPoints, [const Offset(5, 6)]);
    final restored = NoteDocument.fromJson(document.toJson());
    expect(restored.bolle.single.larghezza, 280);
    expect(
      restored.bolle.single.strokes.single.punti.single.posizione,
      const Offset(20, 30),
    );
    expect(restored.media.single.fontSize, 24);

    gestures.handlePointerUp(
      const PointerUpEvent(
        pointer: 1,
        kind: PointerDeviceKind.touch,
        position: Offset(459, 349),
      ),
    );
    down(const Offset(135, 105));
    expect(state.modoDito, ModoDito.ridimensiona);
    move(const Offset(115, 90));
    expect(bubble.posizione, const Offset(80, 85));
    expect(Size(bubble.larghezza, bubble.altezza), const Size(300, 185));
    expect(stroke.punti.single.posizione, const Offset(20, 30));
    expect(bubble.spilliRelativi, [const Offset(10, 20)]);
    expect(media.posizione, const Offset(110, 125));
    expect(Size(media.larghezza, media.altezza), const Size(80, 40));
    expect(media.fontSize, 24);
    expect(media.pathPoints, [const Offset(5, 6)]);
    expect(gestures.bollaContenente(const Offset(85, 90)), same(bubble));
    expect(gestures.bollaContenente(const Offset(390, 280)), isNull);
    expect(gestures.mediaContenente(const Offset(145, 145)), same(media));

    final root = await Directory.systemTemp.createTemp('bubble_resize_');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => root.path);
    try {
      final path = await NoteStorage.exportBnote(document);
      final imported = (await NoteStorage.importBnote(path))!;
      expect(imported.bolle.single.posizione, bubble.posizione);
      expect(imported.bolle.single.larghezza, bubble.larghezza);
      expect(
        imported.bolle.single.strokes.single.punti.single.posizione,
        const Offset(20, 30),
      );
      expect(imported.media.single.posizione, media.posizione);
      expect(imported.media.single.fontSize, 24);
      final pdf = await File(
        await NoteStorage.exportPdf(document),
      ).readAsBytes();
      expect(String.fromCharCodes(pdf.take(4)), '%PDF');
      expect(pdf.length, greaterThan(100));
    } finally {
      messenger.setMockMethodCallHandler(channel, null);
      await root.delete(recursive: true);
    }
  });

  test('la fascia di espansione raddoppia mantenendo lo zoom', () {
    final animator = BubbleAnimator();
    Bolla bubble() =>
        Bolla(id: 'edge', posizione: Offset.zero, larghezza: 400, altezza: 300);
    final normal = bubble();
    animator.expandIfNeeded(normal, const Offset(345, 150));
    expect(normal.larghezza, 408);
    final zoomed = bubble();
    animator.expandIfNeeded(zoomed, const Offset(370, 150), zoomScale: 4);
    expect(zoomed.larghezza, 400);
    animator.expandIfNeeded(zoomed, const Offset(380, 150), zoomScale: 4);
    expect(zoomed.larghezza, 408);
  });
}
