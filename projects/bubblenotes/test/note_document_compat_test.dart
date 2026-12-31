import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bubblenotes/models/note_document.dart';
import 'package:bubblenotes/models/stroke.dart';
import 'package:bubblenotes/services/note_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loads and preserves fields from an older document payload', () async {
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final root = await Directory.systemTemp.createTemp('bubble_notes_legacy_');
    addTearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      if (await root.exists()) await root.delete(recursive: true);
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => root.path);

    final directory = Directory('${root.path}/bubble_notes_files');
    await directory.create();
    final payload = {
      'id': 'legacy-note',
      'title': 'Appunti di progetto',
      'format': 'a4_orizzontale',
      'sfondo': 'quadretti',
      'updatedAt': '2024-06-15T10:30:00.000',
      'bubbles': [],
      'globalStrokes': [],
      'enabledArrowTypes': ['linea', 'freccia'],
      'pagine': [
        {'x': 0, 'y': 0},
        {'x': 1, 'y': 0},
      ],
      'folder': 'Lavoro',
    };
    await File(
      '${directory.path}/legacy-note.json',
    ).writeAsString(jsonEncode(payload));

    final documents = await NoteStorage.caricaTutti();
    expect(documents, hasLength(1));
    final document = documents.single;

    expect(document.titolo, 'Appunti di progetto');
    expect(document.formato, CanvasFormato.a4Orizzontale);
    expect(document.pagine, hasLength(2));
    expect(document.cartella, 'Lavoro');

    final saved = document.toJson();
    expect(saved['format'], 'a4_orizzontale');
    expect(saved['pages'], hasLength(2));
    expect(saved['folder'], 'Lavoro');

    await NoteStorage.salva(document);
    final reloaded = (await NoteStorage.caricaTutti()).single;
    expect(reloaded.titolo, 'Appunti di progetto');
    expect(reloaded.formato, CanvasFormato.a4Orizzontale);
    expect(reloaded.pagine, hasLength(2));
  });

  test('uses unique entity ids for documents and strokes', () {
    final first = NoteDocument.nuovo(
      titolo: 'First',
      formato: CanvasFormato.infinito,
    );
    final second = NoteDocument.nuovo(
      titolo: 'Second',
      formato: CanvasFormato.infinito,
    );
    final firstStroke = Stroke([]);
    final secondStroke = Stroke([]);

    expect(first.id, isNot(second.id));
    expect(firstStroke.id, isNot(secondStroke.id));
  });

  test('tolerates malformed optional fields without losing valid content', () {
    final document = NoteDocument.fromJson({
      'id': 'partially-damaged',
      'title': 17,
      'format': 'a4_orizzontale',
      'updatedAt': false,
      'pages': 'invalid',
      'bubbles': [
        null,
        {
          'id': 'valid-bubble',
          'x': 'invalid',
          'y': 12,
          'strokes': [null],
          'connections': [false],
          'pins': ['invalid'],
          'alwaysVisible': 'yes',
        },
      ],
      'globalStrokes': [
        null,
        {'points': 'invalid', 'color': 'invalid'},
      ],
      'media': [
        'invalid',
        {
          'id': 'valid-media',
          'x': null,
          'width': 'invalid',
          'height': 42,
          'kind': 9,
          'cropRect': {'x': 'invalid'},
          'pathPoints': [
            null,
            {'x': 'invalid'},
          ],
          'celleTabella': [
            false,
            ['kept', 2],
          ],
        },
      ],
      'customPenColors': 'invalid',
      'backgroundImageCrop': ['invalid'],
    });

    expect(document.titolo, 'Senza titolo');
    expect(document.formato, CanvasFormato.a4Orizzontale);
    expect(document.pagine, [Offset.zero]);
    expect(document.bolle, hasLength(1));
    expect(document.bolle.single.posizione, const Offset(0, 12));
    expect(document.bolle.single.strokes, isEmpty);
    expect(document.strokeGlobali, hasLength(1));
    expect(document.strokeGlobali.single.punti, isEmpty);
    expect(document.media, hasLength(1));
    expect(document.media.single.larghezza, 0);
    expect(document.media.single.altezza, 42);
    expect(document.media.single.pathPoints, isEmpty);
    expect(document.media.single.celleTabella, [
      <String>['kept'],
    ]);
    expect(document.backgroundImageCrop, isNull);
  });
}
