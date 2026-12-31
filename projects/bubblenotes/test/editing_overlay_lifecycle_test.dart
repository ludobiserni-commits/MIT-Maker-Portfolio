import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:bubblenotes/models/media_object.dart';
import 'package:bubblenotes/widgets/tabella_edit_overlay.dart';

void main() {
  testWidgets(
    'table overlay replaces controllers when the edited table changes',
    (tester) async {
      MediaObject table(String id, String text) => MediaObject(
        id: id,
        posizione: Offset.zero,
        larghezza: 240,
        altezza: 100,
        imagePath: '',
        kind: MediaObjectKind.tabella,
        righeTabella: 1,
        colonneTabella: 1,
        celleTabella: [
          <String>[text],
        ],
      );

      Widget editor(MediaObject media) => MaterialApp(
        home: Scaffold(
          body: Stack(
            children: [
              TabellaEditOverlay(
                media: media,
                transform: Matrix4.identity(),
                canvasInset: Offset.zero,
                onChanged: (_) {},
                onDismiss: () {},
              ),
            ],
          ),
        ),
      );

      await tester.pumpWidget(editor(table('first', 'old value')));
      Finder textWithValue(String value) => find.byWidgetPredicate(
        (widget) => widget is TextField && widget.controller?.text == value,
      );

      expect(textWithValue('old value'), findsOneWidget);

      await tester.pumpWidget(editor(table('second', 'new value')));
      expect(textWithValue('new value'), findsOneWidget);
      expect(textWithValue('old value'), findsNothing);
    },
  );
}
