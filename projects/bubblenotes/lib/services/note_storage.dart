import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart' show compute, kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfx/pdfx.dart' as pdfx;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/stroke.dart';
import '../models/note_document.dart';
import '../models/media_object.dart';
import '../painters/canvas_painter.dart';
import 'package:uuid/uuid.dart';

class NoteStorage {
  static Directory? _directory;

  static Rect _unionRect(Rect? current, Rect next) =>
      current == null ? next : current.expandToInclude(next);

  static Future<Uint8List?> _renderPageImage(
    NoteDocument document,
    Offset origin,
    Size size, {
    Offset? page,
  }) async {
    final imageCache = <String, ui.Image>{};
    final pdfPageCache = <int, ui.Image>{};
    final paths = <String>{
      if (document.backgroundImagePath != null) document.backgroundImagePath!,
      for (final media in document.media)
        if (media.kind == MediaObjectKind.image) media.imagePath,
    };
    for (final path in paths) {
      try {
        final file = File(path);
        if (!await file.exists()) continue;
        final codec = await ui.instantiateImageCodec(await file.readAsBytes());
        try {
          final frame = await codec.getNextFrame();
          imageCache[path] = frame.image;
        } finally {
          codec.dispose();
        }
      } catch (_) {
        // salta solo l'immagine non leggibile
      }
    }

    if (page != null && document.backgroundPdfPath != null) {
      pdfx.PdfDocument? source;
      pdfx.PdfPage? sourcePage;
      try {
        source = await pdfx.PdfDocument.openFile(document.backgroundPdfPath!);
        final pageIndex = document.pagine.indexOf(page);
        if (pageIndex >= 0 && pageIndex < source.pagesCount) {
          sourcePage = await source.getPage(pageIndex + 1);
          final rendered = await sourcePage.render(
            width: (sourcePage.width * 2).clamp(1, 5200),
            height: (sourcePage.height * 2).clamp(1, 5200),
            format: pdfx.PdfPageImageFormat.png,
          );
          if (rendered != null) {
            final codec = await ui.instantiateImageCodec(rendered.bytes);
            try {
              pdfPageCache[pageIndex + 1] = (await codec.getNextFrame()).image;
            } finally {
              codec.dispose();
            }
          }
        }
      } catch (_) {
        // il PDF di sfondo mancante non impedisce di esportare il resto della pagina
      } finally {
        try {
          await sourcePage?.close();
        } catch (_) {}
        try {
          await source?.close();
        } catch (_) {}
      }
    }

    final pixelRatio = math.min(
      1.5,
      5200.0 / math.max(size.width, size.height),
    );
    final rasterSize = Size(size.width * pixelRatio, size.height * pixelRatio);
    ui.Picture? picture;
    ui.Image? image;
    try {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder, Offset.zero & rasterSize);
      final painter = CanvasPainter(
        document: document,
        canvasSize: size,
        strokeGlobali: document.strokeGlobali,
        strokeCorrente: const [],
        bollaAttiva: null,
        bolle: document.bolle,
        stileBolla: const StileBolla(),
        cachedImages: imageCache,
        cachedPdfPages: pdfPageCache,
        formatoFinito: document.formato != CanvasFormato.infinito,
        transform: Matrix4.translationValues(-origin.dx, -origin.dy, 0),
        viewportSize: size,
        modalitaStudio: false,
        includeRecognizedText: false,
        renderForExport: true,
      );
      canvas.save();
      canvas.scale(pixelRatio);
      canvas.translate(-origin.dx, -origin.dy);
      painter.paint(canvas, size);
      canvas.restore();
      picture = recorder.endRecording();
      image = await picture.toImage(
        math.max(1, (size.width * pixelRatio).round()),
        math.max(1, (size.height * pixelRatio).round()),
      );
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data?.buffer.asUint8List();
    } finally {
      image?.dispose();
      picture?.dispose();
      for (final cached in imageCache.values) {
        cached.dispose();
      }
      for (final cached in pdfPageCache.values) {
        cached.dispose();
      }
    }
  }

  static Future<Directory> _getDirectory() async {
    if (_directory != null) return _directory!;
    final base = await getApplicationDocumentsDirectory();
    _directory = Directory(
      '${base.path}${Platform.pathSeparator}bubble_notes_files',
    );
    if (!await _directory!.exists()) {
      await _directory!.create(recursive: true);
    }
    return _directory!;
  }

  static Future<String> salvaAssetPermanente(String path) async {
    final source = File(path);
    if (!await source.exists()) {
      throw FileSystemException('File non trovato', path);
    }
    final directory = await _getDirectory();
    final normalizedSource = source.absolute.path.toLowerCase();
    if (normalizedSource.startsWith(
      '${directory.absolute.path.toLowerCase()}${Platform.pathSeparator}',
    )) {
      return source.path;
    }
    final extension = source.uri.pathSegments.last.contains('.')
        ? source.uri.pathSegments.last.split('.').last.toLowerCase()
        : 'bin';
    final name = 'asset_${const Uuid().v4()}.$extension';
    final destination = File('${directory.path}${Platform.pathSeparator}$name');
    await source.copy(destination.path);
    return destination.path;
  }

  static const _webStorageKey = 'bubble_notes_web_docs_v1';

  static Future<List<NoteDocument>> caricaTutti() async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_webStorageKey);
      if (raw == null || raw.isEmpty) return [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      final documents = <NoteDocument>[];
      for (final item in decoded) {
        try {
          if (item is Map<String, dynamic>) {
            documents.add(NoteDocument.fromJson(item));
          }
        } catch (_) {}
      }
      documents.sort((a, b) => b.aggiornatoIl.compareTo(a.aggiornatoIl));
      return documents;
    }
    final directory = await _getDirectory();

    final documents = <NoteDocument>[];
    await for (final entity in directory.list()) {
      if (entity is! File || !entity.path.endsWith('.json')) continue;
      try {
        final json = jsonDecode(await entity.readAsString());
        documents.add(NoteDocument.fromJson(json as Map<String, dynamic>));
      } catch (_) {}
    }
    documents.sort((a, b) => b.aggiornatoIl.compareTo(a.aggiornatoIl));
    return documents;
  }

  static Future<void> salva(NoteDocument document) async {
    document.aggiornatoIl = DateTime.now();
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      final docs = await caricaTutti();
      final idx = docs.indexWhere((d) => d.id == document.id);
      if (idx >= 0) {
        docs[idx] = document;
      } else {
        docs.add(document);
      }
      await prefs.setString(
        _webStorageKey,
        jsonEncode(docs.map((d) => d.toJson()).toList()),
      );
      return;
    }
    final directory = await _getDirectory();
    final file = File(_pathFor(directory, document.id));
    final temp = File('${file.path}.${const Uuid().v4()}.tmp');
    final backup = File('${file.path}.bak');
    const encoder = JsonEncoder.withIndent('  ');
    if (await backup.exists()) {
      if (!await file.exists()) {
        await backup.rename(file.path);
      } else {
        await backup.delete();
      }
    }
    try {
      await temp.writeAsString(encoder.convert(document.toJson()));
      if (await file.exists()) await file.rename(backup.path);
      try {
        await temp.rename(file.path);
        if (await backup.exists()) await backup.delete();
      } catch (_) {
        if (await backup.exists() && !await file.exists()) {
          await backup.rename(file.path);
        }
        rethrow;
      }
    } finally {
      if (await temp.exists()) await temp.delete();
    }
  }

  static Future<void> elimina(String id) async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      final docs = await caricaTutti();
      docs.removeWhere((d) => d.id == id);
      await prefs.setString(
        _webStorageKey,
        jsonEncode(docs.map((d) => d.toJson()).toList()),
      );
      return;
    }
    final directory = await _getDirectory();
    final file = File(_pathFor(directory, id));
    if (await file.exists()) {
      await file.delete();
    }
  }

  static String _pathFor(Directory directory, String id) =>
      '${directory.path}${Platform.pathSeparator}${Uri.encodeComponent(id)}.json';

  static Future<String> exportBnote(NoteDocument document) async {
    final tempDir = await getTemporaryDirectory();
    final safeName = document.titolo.replaceAll(RegExp(r'[^\w\s-]'), '_');
    final file = File(
      '${tempDir.path}${Platform.pathSeparator}${safeName}_${document.id}.bnote',
    );
    const encoder = JsonEncoder.withIndent('  ');
    await file.writeAsString(encoder.convert(await toPortableJson(document)));
    return file.path;
  }

  static Future<Map<String, dynamic>> toPortableJson(
    NoteDocument document,
  ) async {
    final json = document.toJson();
    if (kIsWeb) return json;

    final paths = <String, String>{};
    void addPath(String key, String? path) {
      if (path != null && path.isNotEmpty) paths[key] = path;
    }

    addPath('cover', document.coverImagePath);
    addPath('backgroundImage', document.backgroundImagePath);
    addPath('backgroundPdf', document.backgroundPdfPath);
    for (final media in document.media) {
      if (media.kind == MediaObjectKind.image) {
        addPath('media:${media.id}', media.imagePath);
      }
    }

    final assets = <String, dynamic>{};
    for (final entry in paths.entries) {
      final file = File(entry.value);
      if (!await file.exists()) continue;
      late final Uint8List bytes;
      try {
        bytes = await file.readAsBytes();
      } on FileSystemException {
        continue;
      }
      final originalName = file.uri.pathSegments.last;
      final extension = originalName.contains('.')
          ? originalName.split('.').last.toLowerCase()
          : 'bin';
      assets[entry.key] = {
        'name': originalName,
        'extension': extension,
        'data': base64Encode(bytes),
      };
    }
    if (assets.isNotEmpty) json['_embeddedAssets'] = assets;
    return json;
  }

  static Future<NoteDocument> fromPortableJson(
    Map<String, dynamic> json,
  ) async {
    final document = NoteDocument.fromJson(json);
    final assets = json['_embeddedAssets'];
    if (assets is! Map) return document;

    final directory = await _getDirectory();
    Future<String?> restore(String key) async {
      final asset = assets[key];
      if (asset is! Map || asset['data'] is! String) return null;
      final extension =
          (asset['extension'] is String ? asset['extension'] as String : 'bin')
              .replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
      final name =
          'asset_${const Uuid().v4()}.${extension.isEmpty ? 'bin' : extension}';
      final destination = File(
        '${directory.path}${Platform.pathSeparator}$name',
      );
      try {
        await destination.writeAsBytes(base64Decode(asset['data'] as String));
        return destination.path;
      } on FormatException {
        return null;
      } on FileSystemException {
        return null;
      }
    }

    document.coverImagePath = await restore('cover') ?? document.coverImagePath;
    document.backgroundImagePath =
        await restore('backgroundImage') ?? document.backgroundImagePath;
    document.backgroundPdfPath =
        await restore('backgroundPdf') ?? document.backgroundPdfPath;
    for (final media in document.media) {
      if (media.kind != MediaObjectKind.image) continue;
      media.imagePath = await restore('media:${media.id}') ?? media.imagePath;
    }
    return document;
  }

  static Future<NoteDocument?> importBnote(String path) async {
    final file = File(path);
    if (!await file.exists()) return null;
    final decoded = jsonDecode(await file.readAsString());
    if (decoded is! Map<String, dynamic>) return null;
    final json = decoded;
    final imported = await fromPortableJson(json);
    final importId = const Uuid().v4();
    return NoteDocument(
      id: importId,
      titolo: imported.titolo,
      formato: imported.formato,
      sfondo: imported.sfondo,
      aggiornatoIl: DateTime.now(),
      bolle: imported.bolle,
      strokeGlobali: imported.strokeGlobali,
      strokeGlobaliTestoRiconosciuto: imported.strokeGlobaliTestoRiconosciuto,
      strokeGlobaliTestoPosizione: imported.strokeGlobaliTestoPosizione,
      coloriPennaCustom: imported.coloriPennaCustom,
      coloriEvidenziatoreCustom: imported.coloriEvidenziatoreCustom,
      tipiFrecciaAbilitati: imported.tipiFrecciaAbilitati,
      tema: imported.tema,
      pagine: imported.pagine,
      media: imported.media,
      backgroundImagePath: imported.backgroundImagePath,
      backgroundImageCrop: imported.backgroundImageCrop,
      backgroundImageGrain: imported.backgroundImageGrain,
      backgroundPdfPath: imported.backgroundPdfPath,
      paginaAttiva: imported.paginaAttiva,
      coloreSfondoCustom: imported.coloreSfondoCustom,
      larghezzaPagina: imported.larghezzaPagina,
      altezzaPagina: imported.altezzaPagina,
      cartella: imported.cartella,
      coverImagePath: imported.coverImagePath,
      autoLayoutState: imported.autoLayoutState,
      canvasToolPrefs: imported.canvasToolPrefs,
      studioDepthColors: imported.studioDepthColors,
      studioBranchColors: imported.studioBranchColors,
    );
  }

  static Future<String> exportPdf(
    NoteDocument document, {
    List<Offset>? pageOrder,
  }) async {
    final renderedPages = <Map<String, Object>>[];
    final pageSize = document.pageSize;
    final isInfinite = document.formato == CanvasFormato.infinito;
    Rect? infiniteBounds;
    if (isInfinite) {
      for (final bubble in document.bolle) {
        infiniteBounds = _unionRect(
          infiniteBounds,
          Rect.fromLTWH(
            bubble.posizione.dx,
            bubble.posizione.dy,
            bubble.larghezza,
            bubble.altezza,
          ),
        );
        for (final stroke in bubble.strokes) {
          for (final point in stroke.punti) {
            infiniteBounds = _unionRect(
              infiniteBounds,
              Rect.fromLTWH(
                bubble.posizione.dx + point.posizione.dx,
                bubble.posizione.dy + point.posizione.dy,
                1,
                1,
              ),
            );
          }
        }
      }
      for (final media in document.media) {
        infiniteBounds = _unionRect(
          infiniteBounds,
          Rect.fromLTWH(
            media.posizione.dx,
            media.posizione.dy,
            media.larghezza,
            media.altezza,
          ),
        );
      }
      for (final stroke in document.strokeGlobali) {
        for (final point in stroke.punti) {
          infiniteBounds = _unionRect(
            infiniteBounds,
            Rect.fromLTWH(point.posizione.dx, point.posizione.dy, 1, 1),
          );
        }
      }
      infiniteBounds = infiniteBounds?.inflate(24);
    }
    final infiniteOrigin = infiniteBounds?.topLeft ?? Offset.zero;
    final infiniteSize = infiniteBounds == null
        ? const Size(595, 842)
        : Size(
            infiniteBounds.width.clamp(120, 20000),
            infiniteBounds.height.clamp(120, 20000),
          );
    final pages = isInfinite
        ? [Offset.zero]
        : (pageOrder == null
              ? List<Offset>.from(document.pagine)
              : List<Offset>.from(pageOrder));
    if (pageOrder == null && !isInfinite) {
      pages.sort(
        (a, b) => a.dy != b.dy ? a.dy.compareTo(b.dy) : a.dx.compareTo(b.dx),
      );
    }

    for (final page in pages) {
      final canvasSize = isInfinite ? infiniteSize : pageSize;
      final origin = isInfinite
          ? infiniteOrigin
          : Offset(
              page.dx * (pageSize.width + NoteDocument.gapPagine),
              page.dy * (pageSize.height + NoteDocument.gapPagine),
            );
      final pageRaster = await _renderPageImage(
        document,
        origin,
        canvasSize,
        page: isInfinite ? null : page,
      );

      renderedPages.add({
        'width': canvasSize.width,
        'height': canvasSize.height,
        'background':
            (document.coloreSfondoCustom ?? document.colorePagina.colore)
                .toARGB32(),
        'image': ?pageRaster,
      });
    }

    final tempDir = await getTemporaryDirectory();
    final safeName = document.titolo.replaceAll(RegExp(r'[^\w\s-]'), '_');
    final file = File(
      '${tempDir.path}${Platform.pathSeparator}${safeName}_${document.id}.pdf',
    );
    final pdfBytes = await compute(_composePdf, renderedPages);
    await file.writeAsBytes(pdfBytes);
    return file.path;
  }
}

Future<Uint8List> _composePdf(List<Map<String, Object>> pages) {
  final pdf = pw.Document();
  for (final page in pages) {
    final width = page['width']! as double;
    final height = page['height']! as double;
    final background = page['background']! as int;
    final image = page['image'] as Uint8List?;
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat(width, height, marginAll: 0),
        build: (context) => pw.Stack(
          children: [
            pw.Positioned.fill(
              child: pw.Container(color: PdfColor.fromInt(background)),
            ),
            if (image != null)
              pw.Positioned.fill(
                child: pw.Image(
                  pw.MemoryImage(image),
                  width: width,
                  height: height,
                  fit: pw.BoxFit.fill,
                ),
              ),
          ],
        ),
      ),
    );
  }
  return pdf.save(enableEventLoopBalancing: true);
}
