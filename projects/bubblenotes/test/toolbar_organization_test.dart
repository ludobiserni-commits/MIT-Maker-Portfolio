import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bubblenotes/canvas/canvas_state.dart';
import 'package:bubblenotes/models/canvas_tool.dart';
import 'package:bubblenotes/models/note_document.dart';
import 'package:bubblenotes/models/toolbar_organization.dart';
import 'package:bubblenotes/screens/settings_screen.dart';
import 'package:bubblenotes/services/document_session.dart';
import 'package:bubblenotes/widgets/canvas_toolbar.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('ToolbarOrganization model & DocumentSession', () {
    test('le liste predefinite coprono tutti i 17 tool senza duplicati', () {
      final all = <ToolbarToolId>[];
      for (final def in defaultToolListDefinitions) {
        expect(def.defaultTools, isNotEmpty);
        expect(def.defaultTools, contains(def.defaultMostUseful));
        all.addAll(def.defaultTools);
      }
      expect(all.toSet().length, ToolbarToolId.values.length);
      expect(all.length, ToolbarToolId.values.length);
    });

    test('ordinamento alfabetico, personalizzato e lastUsed', () async {
      final session = DocumentSession();
      addTearDown(session.dispose);
      await session.initialized;

      expect(session.lastUsedForList('scrittura'), ToolbarToolId.penna);
      expect(session.lastUsedForList('cancellazione'), ToolbarToolId.gomma);
      expect(session.lastUsedForList('contenuti'), ToolbarToolId.testo);
      expect(session.lastUsedForList('bolle'), ToolbarToolId.bollaLibera);
      expect(session.lastUsedForList('layout'), ToolbarToolId.lasso);

      session.setToolListOrderMode(ToolListOrderMode.alfabetico);
      expect(session.toolsForList('cancellazione'), [
        ToolbarToolId.gommaEvidenziatore,
        ToolbarToolId.eliminaBolla,
        ToolbarToolId.eliminaConnessione,
        ToolbarToolId.gomma,
      ]);

      session.setToolListOrderMode(ToolListOrderMode.lastUsed);
      session.recordToolUsed(ToolbarToolId.eliminaBolla);
      expect(
        session.lastUsedForList('cancellazione'),
        ToolbarToolId.eliminaBolla,
      );
      expect(
        session.toolsForList('cancellazione').first,
        ToolbarToolId.eliminaBolla,
      );

      session.setToolListOrderMode(ToolListOrderMode.personalizzato);
      final moved = session.moveCustomTool(
        tool: ToolbarToolId.evidenziatore,
        targetListId: 'contenuti',
        targetIndex: 1,
      );
      expect(moved, isTrue);
      expect(session.toolsForList('contenuti'), [
        ToolbarToolId.testo,
        ToolbarToolId.evidenziatore,
        ToolbarToolId.tabella,
        ToolbarToolId.aggiungiImmagine,
      ]);
      expect(session.toolsForList('scrittura'), [
        ToolbarToolId.penna,
        ToolbarToolId.secchiello,
      ]);

      expect(
        session.moveCustomTool(
          tool: ToolbarToolId.penna,
          targetListId: 'contenuti',
          targetIndex: 0,
        ),
        isTrue,
      );
      expect(
        session.moveCustomTool(
          tool: ToolbarToolId.secchiello,
          targetListId: 'contenuti',
          targetIndex: 0,
        ),
        isFalse,
      );
    });
  });

  group('Widget tests CanvasToolbar & SettingsScreen', () {
    testWidgets('SettingsScreen non mostra piu ordinamento strumenti', (
      tester,
    ) async {
      final session = DocumentSession();
      addTearDown(session.dispose);
      await tester.pumpWidget(
        MaterialApp(home: SettingsScreen(session: session)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Ordine strumenti nelle liste'), findsNothing);
      expect(find.text('Personalizzato'), findsNothing);
    });

    testWidgets(
      'Toolbar piatta attiva strumenti e apre impostazioni con pressione lunga',
      (tester) async {
        final doc = NoteDocument.nuovo(
          titolo: 'Test',
          formato: CanvasFormato.a4,
        );
        final state = CanvasState(doc);
        final session = DocumentSession();
        addTearDown(state.dispose);
        addTearDown(session.dispose);
        Strumento? optionsOpenedFor;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: CanvasToolbar(
                state: state,
                session: session,
                onChanged: () {},
                onShowOptions: ([s]) {
                  optionsOpenedFor = s ?? state.strumentoAttivo;
                },
                onAddBubble: () {},
                onAddImage: () {},
                onAutoLayout: () {},
                onAutoResize: () {},
                onUndo: () {},
                onRedo: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Gomma'));
        await tester.pumpAndSettle();
        expect(state.strumentoAttivo, Strumento.gomma);

        await tester.longPress(find.byTooltip('Elimina bolla'));
        await tester.pumpAndSettle();
        expect(optionsOpenedFor, Strumento.eliminaBolla);
      },
    );
  });
}
