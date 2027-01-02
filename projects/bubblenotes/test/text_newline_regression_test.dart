import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:bubblenotes/models/media_object.dart';
import 'package:bubblenotes/widgets/tabella_edit_overlay.dart';
import 'package:bubblenotes/widgets/testo_edit_overlay.dart';

void main() {
  testWidgets('il testo multilinea conserva Invio e il salvataggio', (
    tester,
  ) async {
    final media = MediaObject(
      id: 'testo',
      posizione: Offset.zero,
      larghezza: 300,
      altezza: 180,
      imagePath: '',
      kind: MediaObjectKind.testo,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Stack(
            children: [
              TestoEditOverlay(
                media: media,
                transform: Matrix4.identity(),
                canvasInset: const Offset(20, 20),
                onChanged: (text) => media.testo = text,
                onDismiss: () {},
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.keyboardType, TextInputType.multiline);
    expect(field.textInputAction, TextInputAction.newline);
    await tester.enterText(find.byType(TextField), 'Prima\nSeconda');
    await tester.pump();
    expect(media.testo, 'Prima\nSeconda');
    final restored = MediaObject.fromJson(
      jsonDecode(jsonEncode(media.toJson())) as Map<String, dynamic>,
    );
    expect(restored.testo, 'Prima\nSeconda');
  });

  testWidgets('le celle conservano le nuove righe', (tester) async {
    final media = MediaObject(
      id: 'tabella',
      posizione: Offset.zero,
      larghezza: 300,
      altezza: 180,
      imagePath: '',
      kind: MediaObjectKind.tabella,
      righeTabella: 1,
      colonneTabella: 1,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TabellaEditOverlay(
            media: media,
            transform: Matrix4.identity(),
            canvasInset: const Offset(20, 20),
            onChanged: (_) {},
            onDismiss: () {},
          ),
        ),
      ),
    );
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.keyboardType, TextInputType.multiline);
    expect(field.textInputAction, TextInputAction.newline);
    await tester.enterText(find.byType(TextField), 'Uno\nDue');
    await tester.pump();
    final restored = MediaObject.fromJson(
      jsonDecode(jsonEncode(media.toJson())) as Map<String, dynamic>,
    );
    expect(restored.celleTabella[0][0], 'Uno\nDue');
  });
}
