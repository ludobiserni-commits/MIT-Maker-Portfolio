import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

import 'package:bubblenotes/canvas/canvas_state.dart';
import 'package:bubblenotes/models/media_object.dart';
import 'package:bubblenotes/models/note_document.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'loads media once, requests a repaint, and clears cached images on dispose',
    () async {
      final directory = await Directory.systemTemp.createTemp('canvas_images_');
      final recorder = ui.PictureRecorder();
      CanvasState? state;
      ui.Image? sourceImage;
      ui.Canvas(
        recorder,
      ).drawColor(const ui.Color(0xFF336699), ui.BlendMode.src);
      final picture = recorder.endRecording();

      try {
        sourceImage = await picture.toImage(2, 2);
        final bytes = await sourceImage.toByteData(
          format: ui.ImageByteFormat.png,
        );
        final imageFile = File('${directory.path}/sample.png');
        await imageFile.writeAsBytes(bytes!.buffer.asUint8List());

        final loaded = Completer<void>();
        var notifications = 0;
        final document = NoteDocument.nuovo(
          titolo: 'Image cache',
          formato: CanvasFormato.infinito,
        );
        state = CanvasState(
          document,
          onImageCacheChanged: () {
            notifications++;
            if (!loaded.isCompleted) loaded.complete();
          },
        );

        state.addMedia(
          MediaObject(
            id: 'image-1',
            posizione: ui.Offset.zero,
            larghezza: 2,
            altezza: 2,
            imagePath: imageFile.path,
            kind: MediaObjectKind.image,
          ),
        );
        state.addMedia(
          MediaObject(
            id: 'image-2',
            posizione: const ui.Offset(4, 0),
            larghezza: 2,
            altezza: 2,
            imagePath: imageFile.path,
            kind: MediaObjectKind.image,
          ),
        );

        await loaded.future.timeout(const Duration(seconds: 3));
        expect(state.cachedImages, contains(imageFile.path));
        expect(notifications, 1);

        state.dispose();
        expect(state.cachedImages, isEmpty);
        expect(state.cachedPdfPages, isEmpty);
      } finally {
        state?.dispose();
        picture.dispose();
        sourceImage?.dispose();
        await directory.delete(recursive: true);
      }
    },
  );
}
