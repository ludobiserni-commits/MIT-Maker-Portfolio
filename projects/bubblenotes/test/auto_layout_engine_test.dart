import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'package:bubblenotes/canvas/auto_layout_engine.dart';
import 'package:bubblenotes/models/note_document.dart';
import 'package:bubblenotes/models/stroke.dart';

void main() {
  test('marks a directed self-connection as a loop', () {
    final bubble = Bolla(
      id: 'self',
      posizione: Offset.zero,
      connessioni: [Connessione('self')],
    );
    final document = NoteDocument.nuovo(
      titolo: 'Self loop',
      formato: CanvasFormato.infinito,
    )..bolle = [bubble];

    final positions = AutoLayoutEngine.compute(
      document: document,
      selected: [bubble],
      bounds: const Rect.fromLTWH(0, 0, 800, 600),
      variant: AutoLayoutVariant.graph,
    );

    expect(positions, contains('self'));
    expect(bubble.inLoop, isTrue);
  });

  test('does not mark a neutral self-connection as a directed loop', () {
    final bubble = Bolla(
      id: 'self',
      posizione: Offset.zero,
      connessioni: [Connessione('self', tipo: TipoFreccia.linea)],
    );
    final document = NoteDocument.nuovo(
      titolo: 'Neutral self edge',
      formato: CanvasFormato.infinito,
    )..bolle = [bubble];

    AutoLayoutEngine.compute(
      document: document,
      selected: [bubble],
      bounds: const Rect.fromLTWH(0, 0, 800, 600),
      variant: AutoLayoutVariant.graph,
    );

    expect(bubble.inLoop, isFalse);
  });
}
