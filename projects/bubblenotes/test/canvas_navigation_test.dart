import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bubblenotes/canvas/canvas_state.dart';
import 'package:bubblenotes/canvas/canvas_view.dart';
import 'package:bubblenotes/canvas/stroke_smoother.dart';
import 'package:bubblenotes/models/canvas_tool.dart';
import 'package:bubblenotes/models/note_document.dart';
import 'package:bubblenotes/models/stroke.dart';
import 'package:bubblenotes/services/document_session.dart';
import 'package:bubblenotes/widgets/tool_options_sheet.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('CanvasState schema bounds & pan cycling', () {
    test(
      'espande pagine adiacenti alla pagina attiva in tutte le direzioni',
      () {
        for (final side in LatoBolla.values) {
          final doc =
              NoteDocument.nuovo(titolo: 'Pagine', formato: CanvasFormato.a4)
                ..pagine = [
                  const Offset(0, 0),
                  const Offset(1, 0),
                  const Offset(1, 1),
                ]
                ..paginaAttiva = const Offset(1, 1);
          final state = CanvasState(doc);
          addTearDown(state.dispose);
          state.espandiCanvas(side);
          final expected = switch (side) {
            LatoBolla.sopra => const Offset(1, 0),
            LatoBolla.destro => const Offset(2, 1),
            LatoBolla.basso => const Offset(1, 2),
            LatoBolla.sinistro => const Offset(0, 1),
          };
          expect(doc.pagine, contains(expected), reason: side.name);
        }
      },
    );

    test('identifica schemi connessi e cicla il pan mantenendo lo zoom', () {
      final b1 = Bolla(
        id: '1',
        posizione: const Offset(1000, 1000),
        connessioni: [Connessione('2')],
      );
      final b2 = Bolla(id: '2', posizione: const Offset(1300, 1000));
      final b3 = Bolla(id: '3', posizione: const Offset(5000, 5000));

      final doc = NoteDocument.nuovo(
        titolo: 'Infinito',
        formato: CanvasFormato.infinito,
      )..bolle = [b1, b2, b3];

      final state = CanvasState(doc);
      addTearDown(state.dispose);
      state.transformation.value = Matrix4.identity()
        ..scaleByDouble(1.5, 1.5, 1.5, 1.0)
        ..setTranslationRaw(-20000, -20000, 0);

      final schemas = state.computeSchemaBounds();
      expect(schemas.length, 2);

      const viewport = Size(800, 600);

      final idx1 = state.cycleToNextSchema(viewport);
      expect(idx1, 0);
      expect(
        state.transformation.value.getMaxScaleOnAxis(),
        closeTo(1.5, 0.001),
      );
      final p0 = MatrixUtils.transformPoint(
        state.transformation.value,
        schemas[0].center + const Offset(80, 80),
      );
      expect(p0.dx, closeTo(400, 1.0));
      expect(p0.dy, closeTo(300, 1.0));

      final idx2 = state.cycleToNextSchema(viewport);
      expect(idx2, 1);
      expect(
        state.transformation.value.getMaxScaleOnAxis(),
        closeTo(1.5, 0.001),
      );
      final p1 = MatrixUtils.transformPoint(
        state.transformation.value,
        schemas[1].center + const Offset(80, 80),
      );
      expect(p1.dx, closeTo(400, 1.0));
      expect(p1.dy, closeTo(300, 1.0));

      final idx3 = state.cycleToNextSchema(viewport);
      expect(idx3, 0);
    });
  });

  group('CanvasView A4 limit & infinito return-to-schema button', () {
    testWidgets('A4 blocca il pan oltre i bordi e non mostra tasto schema', (
      tester,
    ) async {
      final doc = NoteDocument.nuovo(titolo: 'A4', formato: CanvasFormato.a4)
        ..pagine = [const Offset(0, 0), const Offset(1, 0)];
      final session = DocumentSession();
      addTearDown(session.dispose);
      final key = GlobalKey<CanvasViewState>();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CanvasView(key: key, document: doc, session: session),
          ),
        ),
      );
      await tester.pump();

      final viewState = key.currentState!;
      viewState.canvasState.transformation.value = Matrix4.identity()
        ..setTranslationRaw(50000, 50000, 0);
      await tester.pump();

      final dx = viewState.canvasState.transformation.value.storage[12];
      final dy = viewState.canvasState.transformation.value.storage[13];
      expect(dx, lessThan(50000));
      expect(dy, lessThan(50000));

      final before = viewState.canvasState.transformation.value.clone();
      viewState.canvasState.paginaAttiva = const Offset(1, 0);
      viewState.refresh();
      await tester.pump();
      expect(
        viewState.canvasState.transformation.value.storage[12],
        closeTo(before.storage[12], 0.01),
      );
      expect(find.byIcon(Icons.my_location), findsNothing);
    });

    testWidgets('Infinito mostra tasto ritorno allo schema e cicla al tap', (
      tester,
    ) async {
      final b1 = Bolla(id: '1', posizione: const Offset(1000, 1000));
      final b2 = Bolla(id: '2', posizione: const Offset(4000, 4000));
      final doc = NoteDocument.nuovo(
        titolo: 'Infinito',
        formato: CanvasFormato.infinito,
      )..bolle = [b1, b2];
      final session = DocumentSession();
      addTearDown(session.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CanvasView(document: doc, session: session),
          ),
        ),
      );
      await tester.pump();

      final iv = tester.widget<InteractiveViewer>(
        find.byType(InteractiveViewer),
      );
      expect(iv.boundaryMargin, const EdgeInsets.all(double.infinity));
      expect(find.text('Schema 1/2'), findsOneWidget);

      await tester.tap(find.text('Schema 1/2'));
      await tester.pump();
      expect(find.text('Schema 2/2'), findsOneWidget);

      await tester.tap(find.text('Schema 2/2'));
      await tester.pump();
      expect(find.text('Schema 1/2'), findsOneWidget);
    });
  });

  group('Formati An e proporzione penne', () {
    test(
      'testo OCR e coordinate layout temporanee serializzano senza salvare il layout casuale',
      () {
        final doc = NoteDocument.nuovo(titolo: 'OCR', formato: CanvasFormato.a4)
          ..bolle.first.posizione = const Offset(30, 40)
          ..strokeGlobaliTestoRiconosciuto = 'appunti riconosciuti'
          ..strokeGlobaliTestoPosizione = const Offset(70, 90)
          ..transientLayoutPositions = {'0': const Offset(30, 40)};
        doc.bolle.first.posizione = const Offset(500, 600);
        final saved = doc.toJson();
        expect(saved['bubbles'][0]['x'], 30);
        expect(saved['bubbles'][0]['y'], 40);
        final restored = NoteDocument.fromJson(saved);
        expect(restored.strokeGlobaliTestoRiconosciuto, 'appunti riconosciuti');
        expect(restored.strokeGlobaliTestoPosizione, const Offset(70, 90));
      },
    );

    test('le palette della modalità Studio restano nel progetto', () {
      final doc =
          NoteDocument.nuovo(
              titolo: 'Palette Studio',
              formato: CanvasFormato.a4,
            )
            ..studioDepthColors = const [
              Color(0xFFEADCF7),
              Color(0xFFD8E9FC),
              Color(0xFFFFDFD2),
            ]
            ..studioBranchColors = const [
              Color(0xFFEADCF7),
              Color(0xFFD8E9FC),
              Color(0xFFFFDFD2),
              Color(0xFFD9EFDF),
              Color(0xFFD9F0F0),
              Color(0xFFF9DCEC),
              Color(0xFFF0DADA),
              Color(0xFFF4E7CE),
              Color(0xFFE6E2F8),
            ];

      final loaded = NoteDocument.fromJson(doc.toJson());
      expect(loaded.studioDepthColors, doc.studioDepthColors);
      expect(loaded.studioBranchColors, doc.studioBranchColors);
    });

    test(
      'tutti i formati An serializzano correttamente e rispettano i rapporti ISO 216',
      () {
        for (final f in CanvasFormato.values) {
          final doc = NoteDocument.nuovo(titolo: f.label, formato: f);
          final roundtrip = NoteDocument.fromJson(doc.toJson());
          expect(roundtrip.formato, f);
        }

        expect(NoteDocument.a2Size.width / NoteDocument.a4Size.width, 2.0);
        expect(NoteDocument.a4Size.width / NoteDocument.a6Size.width, 2.0);
        expect(NoteDocument.a0Size.width / NoteDocument.a2Size.width, 2.0);
        expect(NoteDocument.a1Size.width / NoteDocument.a3Size.width, 2.0);
        expect(NoteDocument.a3Size.width / NoteDocument.a5Size.width, 2.0);
      },
    );

    test(
      'la stessa penna in fitToView appare grande esattamente il doppio sul foglio grande la meta',
      () {
        const viewport = Size(800, 1200);
        final stateA4 = CanvasState(
          NoteDocument.nuovo(titolo: 'A4', formato: CanvasFormato.a4),
        );
        final stateA6 = CanvasState(
          NoteDocument.nuovo(titolo: 'A6', formato: CanvasFormato.a6),
        );
        final stateA2 = CanvasState(
          NoteDocument.nuovo(titolo: 'A2', formato: CanvasFormato.a2),
        );
        addTearDown(stateA4.dispose);
        addTearDown(stateA6.dispose);
        addTearDown(stateA2.dispose);

        stateA4.fitToView(viewport);
        stateA6.fitToView(viewport);
        stateA2.fitToView(viewport);

        final scaleA4 = stateA4.transformation.value.storage[0];
        final scaleA6 = stateA6.transformation.value.storage[0];
        final scaleA2 = stateA2.transformation.value.storage[0];

        final apparentPenA6 = stateA6.spessorePenna * scaleA6;
        final apparentPenA4 = stateA4.spessorePenna * scaleA4;
        final apparentPenA2 = stateA2.spessorePenna * scaleA2;

        expect(apparentPenA6 / apparentPenA4, closeTo(2.0, 0.001));
        expect(apparentPenA4 / apparentPenA2, closeTo(2.0, 0.001));
      },
    );

    test(
      'auto resize lascia la stessa distanza tra tratto e bordo su tutti i lati',
      () {
        final bolla = Bolla(
          id: 'b1',
          posizione: const Offset(100, 100),
          strokes: [
            Stroke([
              PuntoInk(const Offset(50, 30), 0.5),
              PuntoInk(const Offset(250, 90), 0.5),
            ], spessoreBase: 4.0),
          ],
        );
        final doc = NoteDocument.nuovo(
          titolo: 'Test Resize',
          formato: CanvasFormato.infinito,
        )..bolle = [bolla];

        final state = CanvasState(doc);
        addTearDown(state.dispose);
        expect(state.fitBollaToText(bolla), isTrue);

        final halfW = 4.0 / 2.0;
        final p0 = bolla.strokes.first.punti.first.posizione;
        final p1 = bolla.strokes.first.punti.last.posizione;

        final distLeft = p0.dx - halfW;
        final distRight = bolla.larghezza - (p1.dx + halfW);
        final distTop = p0.dy - halfW;
        final distBottom = bolla.altezza - (p1.dy + halfW);

        expect(distLeft, closeTo(20.0, 0.001));
        expect(distRight, closeTo(20.0, 0.001));
        expect(distTop, closeTo(20.0, 0.001));
        expect(distBottom, closeTo(20.0, 0.001));
      },
    );

    testWidgets(
      'scrittura col dito + scrivi fuori bolle OFF consente il pan fuori dalle bolle',
      (tester) async {
        final doc = NoteDocument.nuovo(
          titolo: 'Pan fuori bolle',
          formato: CanvasFormato.infinito,
        );
        final session = DocumentSession();
        addTearDown(session.dispose);
        final key = GlobalKey<CanvasViewState>();

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: CanvasView(key: key, document: doc, session: session),
            ),
          ),
        );
        await tester.pump();

        final viewState = key.currentState!;
        viewState.canvasState.scritturaColDito = true;
        viewState.canvasState.pennaScriviFuoriBolle = false;
        viewState.refresh();
        await tester.pump();

        var iv = tester.widget<InteractiveViewer>(
          find.byType(InteractiveViewer),
        );
        expect(iv.panEnabled, isTrue);

        viewState.canvasState.pennaScriviFuoriBolle = true;
        viewState.refresh();
        await tester.pump();

        iv = tester.widget<InteractiveViewer>(find.byType(InteractiveViewer));
        expect(iv.panEnabled, isFalse);

        viewState.canvasState.pennaAttiva = true;
        viewState.canvasState.tocchiAttivi.add(1);
        viewState.refresh();
        await tester.pump();

        iv = tester.widget<InteractiveViewer>(find.byType(InteractiveViewer));
        expect(iv.scaleEnabled, isTrue);
      },
    );

    testWidgets(
      'resize dal vertice top-left con scrittura col dito non scrive e mantiene ancorato bottom-right',
      (tester) async {
        final bolla = Bolla(
          id: 'b1',
          posizione: const Offset(200, 200),
          larghezza: 240,
          altezza: 160,
        );
        final doc = NoteDocument.nuovo(
          titolo: 'Test TopLeft Resize',
          formato: CanvasFormato.infinito,
        )..bolle = [bolla];
        final session = DocumentSession();
        addTearDown(session.dispose);
        final key = GlobalKey<CanvasViewState>();

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: CanvasView(key: key, document: doc, session: session),
            ),
          ),
        );
        await tester.pump();

        final viewState = key.currentState!;
        viewState.canvasState.scritturaColDito = true;
        viewState.canvasState.transformation.value = Matrix4.identity();
        viewState.refresh();
        await tester.pump();

        final gesture = await tester.startGesture(const Offset(285, 285));
        await tester.pump();
        await gesture.moveBy(const Offset(-40, -30));
        await tester.pump();
        await gesture.up();
        await tester.pump();

        expect(bolla.strokes, isEmpty);
        expect(bolla.posizione.dx + bolla.larghezza, closeTo(440.0, 2.0));
        expect(bolla.posizione.dy + bolla.altezza, closeTo(360.0, 2.0));
        expect(bolla.larghezza, closeTo(280.0, 2.0));
        expect(bolla.altezza, closeTo(190.0, 2.0));
        await tester.pump(const Duration(milliseconds: 1300));
      },
    );

    testWidgets(
      'scrivere nella bolla la mantiene selezionata durante il pan e deseleziona solo cliccando fuori',
      (tester) async {
        final bolla = Bolla(
          id: 'b1',
          posizione: const Offset(200, 200),
          larghezza: 240,
          altezza: 160,
        );
        final doc = NoteDocument.nuovo(
          titolo: 'Test Selezione',
          formato: CanvasFormato.infinito,
        )..bolle = [bolla];
        final session = DocumentSession();
        addTearDown(session.dispose);
        final key = GlobalKey<CanvasViewState>();

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: CanvasView(key: key, document: doc, session: session),
            ),
          ),
        );
        await tester.pump();

        final viewState = key.currentState!;
        viewState.canvasState.scritturaColDito = true;
        viewState.canvasState.pennaScriviFuoriBolle = false;
        viewState.canvasState.transformation.value = Matrix4.identity();
        viewState.refresh();
        await tester.pump();

        final drawGesture = await tester.startGesture(const Offset(400, 360));
        await tester.pump();
        await drawGesture.moveBy(const Offset(30, 10));
        await tester.pump();
        await drawGesture.up();
        await tester.pump();

        expect(viewState.canvasState.lastSelectedBubble?.id, 'b1');

        final panGesture = await tester.startGesture(const Offset(50, 50));
        await tester.pump();
        await panGesture.moveBy(const Offset(60, 40));
        await tester.pump();
        await panGesture.up();
        await tester.pump();

        expect(viewState.canvasState.lastSelectedBubble?.id, 'b1');

        await tester.tapAt(const Offset(50, 50));
        await tester.pump();
        expect(viewState.canvasState.lastSelectedBubble, isNull);

        await tester.pump(const Duration(milliseconds: 1300));
      },
    );

    testWidgets('slider penna mostra punto reale in A4/An ma non in infinito', (
      tester,
    ) async {
      final docA4 = NoteDocument.nuovo(titolo: 'A4', formato: CanvasFormato.a4);
      final stateA4 = CanvasState(docA4);
      addTearDown(stateA4.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => showToolOptionsSheet(
                  ctx,
                  strumento: Strumento.penna,
                  state: stateA4,
                  document: docA4,
                  onChanged: () {},
                ),
                child: const Text('Apri A4'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Apri A4'));
      await tester.pumpAndSettle();
      expect(find.text('Reale (0.8 mm)'), findsOneWidget);

      await tester.tap(find.text('Reale (0.8 mm)'));
      await tester.pump();
      expect(stateA4.spessorePenna, NoteDocument.pennaA4Fine);

      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      final docInf = NoteDocument.nuovo(
        titolo: 'Infinito',
        formato: CanvasFormato.infinito,
      );
      final stateInf = CanvasState(docInf);
      addTearDown(stateInf.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => showToolOptionsSheet(
                  ctx,
                  strumento: Strumento.penna,
                  state: stateInf,
                  document: docInf,
                  onChanged: () {},
                ),
                child: const Text('Apri Infinito'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Apri Infinito'));
      await tester.pumpAndSettle();
      expect(find.text('Reale (0.5 mm)'), findsNothing);
    });

    testWidgets(
      'tutti i tipi di penna serializzano e sono selezionabili nelle opzioni',
      (tester) async {
        for (final tipo in TipoPenna.values) {
          final s = Stroke([
            PuntoInk(const Offset(0, 0), 0.5),
            PuntoInk(const Offset(50, 20), 0.8),
          ], tipoPenna: tipo);
          final decoded = Stroke.fromJson(s.toJson());
          expect(decoded.tipoPenna, tipo);
        }

        final doc = NoteDocument.nuovo(
          titolo: 'Penne',
          formato: CanvasFormato.a4,
        );
        final state = CanvasState(doc);
        addTearDown(state.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (ctx) => ElevatedButton(
                  onPressed: () => showToolOptionsSheet(
                    ctx,
                    strumento: Strumento.penna,
                    state: state,
                    document: doc,
                    onChanged: () {},
                  ),
                  child: const Text('Apri Penna'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Apri Penna'));
        await tester.pumpAndSettle();

        for (final tipo in TipoPenna.values) {
          expect(find.text(tipo.label), findsOneWidget);
        }

        await tester.tap(find.text('Matita'));
        await tester.pump();
        expect(state.tipoPenna, TipoPenna.matita);

        await tester.tap(find.text('Pennarello'));
        await tester.pump();
        expect(state.tipoPenna, TipoPenna.pennarello);
      },
    );

    test(
      'StrokeSmoother scarta punti inutili su linea retta e mantiene i punti di svolta',
      () {
        final straight = [
          for (int i = 0; i <= 20; i++)
            PuntoInk(Offset(i * 10.0, i * 5.0), 0.5),
        ];
        final simplified = StrokeSmoother.smoothAndSimplify(straight);
        expect(simplified.length, 2);
        expect(simplified.first.posizione, const Offset(0, 0));
        expect(simplified.last.posizione, const Offset(200, 100));

        final corner = [
          for (int i = 0; i <= 10; i++) PuntoInk(Offset(i * 10.0, 0), 0.5),
          for (int j = 1; j <= 10; j++) PuntoInk(Offset(100, j * 10.0), 0.5),
        ];
        final simplifiedCorner = StrokeSmoother.smoothAndSimplify(corner);
        expect(simplifiedCorner.length, 3);
        expect(simplifiedCorner[0].posizione, const Offset(0, 0));
        expect(simplifiedCorner[1].posizione, const Offset(100, 0));
        expect(simplifiedCorner[2].posizione, const Offset(100, 100));

        final curve = [
          for (int i = 0; i <= 16; i++)
            PuntoInk(
              Offset(
                100 + 40 * (1 - ((i - 8) / 8.0) * ((i - 8) / 8.0)),
                i * 6.0,
              ),
              0.5,
            ),
        ];
        final smoothedCurve = StrokeSmoother.smoothAndSimplify(curve);
        expect(smoothedCurve.length, greaterThanOrEqualTo(15));
      },
    );
  });
}
