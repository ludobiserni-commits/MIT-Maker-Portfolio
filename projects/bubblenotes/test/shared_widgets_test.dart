import 'package:bubblenotes/widgets/format_bar_shell.dart';
import 'package:bubblenotes/widgets/rename_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('rename dialog returns the edited text or null', (tester) async {
    String? result = 'untouched';
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showRenameDialog(
              context,
              title: 'Rinomina',
              initialValue: 'Vecchio',
            ),
            child: const Text('apri'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('apri'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Nuovo');
    await tester.tap(find.text('Salva'));
    await tester.pumpAndSettle();
    expect(result, 'Nuovo');

    await tester.tap(find.text('apri'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Annulla'));
    await tester.pumpAndSettle();
    expect(result, isNull);
  });

  testWidgets('format bar shell shows its children and reports done', (
    tester,
  ) async {
    var done = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FormatBarShell(
            onDone: () => done++,
            children: const [Text('contenuto')],
          ),
        ),
      ),
    );

    expect(find.text('contenuto'), findsOneWidget);
    await tester.tap(find.byTooltip('Fine'));
    expect(done, 1);
  });
}
