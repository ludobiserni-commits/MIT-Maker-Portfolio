import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:bubblenotes/l10n/app_localizations.dart';
import 'package:bubblenotes/models/note_document.dart';
import 'package:bubblenotes/screens/home_screen.dart';
import 'package:bubblenotes/services/document_session.dart';
import 'package:bubblenotes/services/note_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _LibrarySession extends DocumentSession {
  final documents = [
    NoteDocument.nuovo(titolo: 'Documento', formato: CanvasFormato.a4),
  ];

  @override
  Future<List<NoteDocument>> loadLibrary() async => List.of(documents);

  @override
  Future<void> saveNow(NoteDocument doc) async {
    final index = documents.indexWhere((item) => item.id == doc.id);
    documents[index] = NoteDocument.fromJson(doc.toJson());
  }
}

void main() {
  testWidgets('crea una cartella dal menu e aggiorna subito la libreria', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final session = _LibrarySession();
    await session.initialized;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: HomeScreen(session: session),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cartella'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Lavoro/Esami');
    await tester.tap(find.text('Salva'));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(session.documents.single.cartella, 'Lavoro/Esami');
    expect(find.text('Lavoro  /  Esami'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    session.dispose();
  });

  test('la cartella del documento viene salvata e ricaricata', () async {
    final root = await Directory.systemTemp.createTemp('bubble_folder_');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => root.path);
    try {
      final document = NoteDocument.nuovo(
        titolo: 'Documento',
        formato: CanvasFormato.a4,
      )..cartella = 'Lavoro/Esami';
      await NoteStorage.salva(document);
      final saved = (await NoteStorage.caricaTutti()).single;
      expect(saved.cartella, 'Lavoro/Esami');
      saved.cartella = null;
      await NoteStorage.salva(saved);
      expect((await NoteStorage.caricaTutti()).single.cartella, isNull);
    } finally {
      messenger.setMockMethodCallHandler(channel, null);
      await root.delete(recursive: true);
    }
  });

  testWidgets('riusa una cartella esistente e consente di rimuoverla', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final session = _LibrarySession();
    await session.initialized;
    session.documents.add(
      NoteDocument.nuovo(titolo: 'Altro', formato: CanvasFormato.a4)
        ..cartella = 'Lavoro',
    );
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: HomeScreen(session: session),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> openFolder() async {
      await tester.tap(find.byIcon(Icons.more_vert).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cartella'));
      await tester.pumpAndSettle();
    }

    await openFolder();
    await tester.enterText(find.byType(TextField), ' Lavoro ');
    await tester.tap(find.text('Salva'));
    await tester.pumpAndSettle();
    expect(session.documents.first.cartella, 'Lavoro');
    expect(find.widgetWithText(ChoiceChip, 'Lavoro'), findsOneWidget);

    await openFolder();
    await tester.enterText(find.byType(TextField), '');
    await tester.tap(find.text('Salva'));
    await tester.pumpAndSettle();
    expect(session.documents.first.cartella, isNull);
    expect(session.documents.last.cartella, 'Lavoro');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    session.dispose();
  });
}
