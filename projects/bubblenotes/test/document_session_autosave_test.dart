import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bubblenotes/models/note_document.dart';
import 'package:bubblenotes/services/document_session.dart';
import 'package:bubblenotes/services/note_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('explicit save persists edits made while autosave is pending', () async {
    SharedPreferences.setMockInitialValues({});
    final root = await Directory.systemTemp.createTemp('bubble_autosave_');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => root.path);

    final session = DocumentSession();
    await session.initialized;
    final document = NoteDocument.nuovo(
      titolo: 'Initial',
      formato: CanvasFormato.a4,
    );

    try {
      await NoteStorage.salva(document);
      await session.openDocument(document);
      document.titolo = 'Autosave value';
      session.scheduleAutoSave(document);
      await Future<void>.delayed(const Duration(milliseconds: 1250));

      document.titolo = 'Final value';
      await session.saveNow(document);

      final saved = (await NoteStorage.caricaTutti()).singleWhere(
        (item) => item.id == document.id,
      );
      expect(saved.titolo, 'Final value');
    } finally {
      session.dispose();
      messenger.setMockMethodCallHandler(channel, null);
      await root.delete(recursive: true);
    }
  });
}
