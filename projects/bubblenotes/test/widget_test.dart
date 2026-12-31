import 'package:flutter_test/flutter_test.dart';
import 'dart:io';
import 'package:flutter/services.dart';

import 'package:archive/archive.dart';

import 'package:bubblenotes/app.dart';
import 'package:bubblenotes/screens/home_screen.dart';
import 'package:bubblenotes/models/media_object.dart';
import 'package:bubblenotes/models/note_document.dart';
import 'package:bubblenotes/services/note_storage.dart';
import 'package:bubblenotes/services/pptx_export_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory testDirectory;

  setUp(() async {
    testDirectory = await Directory.systemTemp.createTemp('bubble_notes_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          pathProviderChannel,
          (_) async => testDirectory.path,
        );
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
    if (await testDirectory.exists()) {
      await testDirectory.delete(recursive: true);
    }
  });
  testWidgets('mostra il menu iniziale di Bubble Notes', (tester) async {
    await tester.pumpWidget(const BubbleNotesApp());

    expect(find.byType(HomeScreen), findsOneWidget);
  });

  test('PDF e .bnote esportano i contenuti di testo e tabelle', () async {
    final doc =
        NoteDocument.nuovo(titolo: 'Verifica', formato: CanvasFormato.a4)
          ..media = [
            MediaObject(
              id: 'text',
              posizione: const Offset(100, 100),
              larghezza: 240,
              altezza: 60,
              imagePath: '',
              kind: MediaObjectKind.testo,
              testo: 'contenuto di prova',
            ),
            MediaObject(
              id: 'table',
              posizione: const Offset(100, 200),
              larghezza: 240,
              altezza: 100,
              imagePath: '',
              kind: MediaObjectKind.tabella,
              righeTabella: 1,
              colonneTabella: 1,
              celleTabella: [
                <String>['cella di prova'],
              ],
            ),
          ];

    final pdfPath = await NoteStorage.exportPdf(doc);
    final pdfFile = File(pdfPath);
    expect(await pdfFile.exists(), isTrue);
    expect(await pdfFile.length(), greaterThan(100));

    final bnotePath = await NoteStorage.exportBnote(doc);
    final portable = await NoteStorage.toPortableJson(doc);
    expect((portable['media'] as List).length, 2);

    final pptx = await PptxExportService.exportToPptx(doc);
    final pptxArchive = ZipDecoder().decodeBytes(await pptx.readAsBytes());
    expect(pptxArchive.findFile('ppt/slides/slide1.xml'), isNotNull);

    await pdfFile.delete();
    await File(bnotePath).delete();
    await pptx.delete();
  });
}
