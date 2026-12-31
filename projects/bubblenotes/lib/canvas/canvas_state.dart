import 'dart:async';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

import 'dart:ui' as ui;
import 'dart:io';
import '../models/canvas_tool.dart';
import '../models/color_palette.dart';
import '../models/note_document.dart';
import '../models/stroke.dart';
import '../models/media_object.dart';
import 'auto_layout_engine.dart';
import 'selezione.dart';
import 'package:pdfx/pdfx.dart' as pdfx;
import 'package:uuid/uuid.dart';

enum PipetteTarget { pennaColore, evidenziatoreColore, sfondoBolla }

enum StudioColorMode { none, depth, branches }

Color coloreGerarchico(int depth, double intensita) {
  const toni = [
    Color(0xFFFFF2B8),
    Color(0xFFFFE0B2),
    Color(0xFFF8C8B2),
    Color(0xFFF3C1D9),
    Color(0xFFDCC6F2),
  ];
  final tono = toni[depth.clamp(0, toni.length - 1)];
  return Color.lerp(Colors.white, tono, intensita) ?? tono;
}

// stato mutabile del canvas per un singolo documento
class CanvasState {
  final NoteDocument document;
  final VoidCallback? onImageCacheChanged;
  final TransformationController transformation = TransformationController();

  List<Stroke> strokeGlobali;
  List<PuntoInk> strokeCorrente = [];
  bool pennaAttiva = false;
  final Set<int> tocchiAttivi = {};

  List<Bolla> get bolle => document.bolle;
  List<MediaObject> get media => document.media;
  Bolla? bollaAttiva;
  Bolla? lastSelectedBubble;

  bool pipetteAttiva = false;
  PipetteTarget pipetteTarget = PipetteTarget.pennaColore;
  Bolla? bollaPipetteTarget;

  // cache for rendering images synchronously
  final Map<String, ui.Image> cachedImages = {};
  final Map<int, ui.Image> cachedPdfPages = {};
  final Map<String, Future<ui.Image?>> _imageLoads = {};
  bool _isLoadingBackgrounds = false;
  bool _disposed = false;

  ModoDito modoDito = ModoDito.niente;
  Bolla? bollaGesto;
  Offset? offsetDrag;
  Bolla? bollaInCreazione;
  LatoBolla? latoNuovaBolla;
  Bolla? bollaSorgenteConnessione;
  int? spilloSorgenteConnessioneIndex;
  bool autoLayoutTuttaPagina = false;

  bool scritturaColDito = false;
  Strumento strumentoAttivo = Strumento.penna;
  TipoPenna tipoPenna = TipoPenna.biro;
  Color coloreCorrente = Colors.black;
  double spessorePenna = 1.2;
  double sensibilitaPressione = 1.5;
  double densitaMatita = 1.0;
  double opacitaPennarello = 0.85;
  double spessoreEvidenziatore = 10.0;
  double spessoreGomma = 40.0;
  Offset? posizioneGomma;

  Color coloreEvidenziatore = ColorPalette.evidenziatorePreset.first;
  double opacitaEvidenziatore = 0.4;
  bool modalitaStudio = false;
  StudioColorMode modalitaColorazioneStudio = StudioColorMode.none;
  int studioColorSeed = DateTime.now().microsecondsSinceEpoch & 0x7fffffff;

  void randomizeStudioColorSeed() {
    studioColorSeed = math.Random().nextInt(1 << 30);
  }

  bool applyStudioColorsToEdit() {
    if (modalitaColorazioneStudio == StudioColorMode.none || bolle.isEmpty) {
      return false;
    }
    final colors = computeStudioBubbleColors(
      bolle,
      modalitaColorazioneStudio,
      studioColorSeed,
    );
    if (colors.isEmpty) return false;
    recordHistory();
    for (final b in bolle) {
      final c = colors[b.id];
      if (c != null) {
        b.coloreSfondo = c;
        b.coloreGerarchico = false;
      }
    }
    syncToDocument();
    return true;
  }

  // colori pastello per il gradiente attivo in Studio
  static Map<String, Color> computeStudioBubbleColors(
    List<Bolla> bolle,
    StudioColorMode mode,
    int seed,
  ) {
    if (mode == StudioColorMode.none || bolle.isEmpty) return const {};
    if (mode == StudioColorMode.depth) {
      return _computeDepthColors(bolle, seed);
    }
    return _computeBranchColors(bolle, seed);
  }

  static Color _chillPastel(
    double hue, {
    double sat = 0.52,
    double light = 0.80,
  }) {
    final h = ((hue % 360.0) + 360.0) % 360.0;
    return HSLColor.fromAHSL(
      1.0,
      h,
      sat.clamp(0.36, 0.62),
      light.clamp(0.74, 0.87),
    ).toColor();
  }

  static Color _lerpHslPastel(Color a, Color b, double t) {
    final ha = HSLColor.fromColor(a);
    final hb = HSLColor.fromColor(b);
    var dh = hb.hue - ha.hue;
    if (dh > 180.0) dh -= 360.0;
    if (dh < -180.0) dh += 360.0;
    final h = ((ha.hue + dh * t) % 360.0 + 360.0) % 360.0;
    final s = (ha.saturation + (hb.saturation - ha.saturation) * t).clamp(
      0.36,
      0.62,
    );
    final l = (ha.lightness + (hb.lightness - ha.lightness) * t).clamp(
      0.74,
      0.87,
    );
    return HSLColor.fromAHSL(1.0, h, s, l).toColor();
  }

  static Map<String, Color> _computeDepthColors(List<Bolla> bolle, int seed) {
    final map = {for (final b in bolle) b.id: b};
    final targetIds = <String>{
      for (final b in bolle)
        for (final c in b.connessioni) c.idDestinazione,
    };
    final roots = bolle.where((b) => !targetIds.contains(b.id)).toList();
    if (roots.isEmpty) roots.add(bolle.first);

    final depths = <String, int>{};
    final queue = <(Bolla, int)>[];
    for (final r in roots) {
      queue.add((r, 0));
      depths[r.id] = 0;
    }
    while (queue.isNotEmpty) {
      final (curr, depth) = queue.removeAt(0);
      for (final c in curr.connessioni) {
        final child = map[c.idDestinazione];
        if (child != null && !depths.containsKey(child.id)) {
          depths[child.id] = depth + 1;
          queue.add((child, depth + 1));
        }
      }
    }

    var maxDepth = 0;
    for (final b in bolle) {
      final d = depths[b.id] ?? 0;
      if (d > maxDepth) maxDepth = d;
    }

    final rng = math.Random(seed);
    final startHue = rng.nextDouble() * 360.0;
    final dir = rng.nextBool() ? 1.0 : -1.0;
    final totalSweep = maxDepth <= 1
        ? 38.0
        : math.min(185.0, 32.0 + maxDepth * 26.0);
    final startSat = 0.48 + rng.nextDouble() * 0.12;
    final endSat = 0.42 + rng.nextDouble() * 0.14;
    final startLight = 0.77 + rng.nextDouble() * 0.05;
    final endLight = 0.80 + rng.nextDouble() * 0.06;

    final colors = <String, Color>{};
    for (final b in bolle) {
      final d = depths[b.id] ?? 0;
      final t = maxDepth == 0 ? 0.0 : d / maxDepth;
      colors[b.id] = _chillPastel(
        startHue + dir * totalSweep * t,
        sat: startSat + (endSat - startSat) * t,
        light: startLight + (endLight - startLight) * t,
      );
    }
    return colors;
  }

  static Map<String, Color> _computeBranchColors(List<Bolla> bolle, int seed) {
    final colors = <String, Color>{};
    final map = {for (final b in bolle) b.id: b};
    final incoming = <String>{
      for (final b in bolle)
        for (final c in b.connessioni)
          if (c.idDestinazione != b.id) c.idDestinazione,
    };
    final roots = bolle.where((b) => !incoming.contains(b.id)).toList();
    if (roots.isEmpty) roots.add(bolle.first);

    final treeChildren = <String, List<String>>{
      for (final b in bolle) b.id: <String>[],
    };
    final visited = <String>{};
    final bfs = <String>[];
    for (final r in roots) {
      if (visited.add(r.id)) bfs.add(r.id);
    }
    var head = 0;
    while (head < bfs.length) {
      final currId = bfs[head++];
      final curr = map[currId];
      if (curr == null) continue;
      for (final c in curr.connessioni) {
        final nextId = c.idDestinazione;
        if (nextId == currId || !map.containsKey(nextId)) continue;
        if (visited.add(nextId)) {
          treeChildren[currId]!.add(nextId);
          bfs.add(nextId);
        }
      }
      if (head == bfs.length && visited.length < bolle.length) {
        for (final b in bolle) {
          if (visited.add(b.id)) {
            roots.add(b);
            bfs.add(b.id);
            break;
          }
        }
      }
    }

    final subtreeHeight = <String, int>{};
    for (var i = bfs.length - 1; i >= 0; i--) {
      final id = bfs[i];
      final kids = treeChildren[id]!;
      if (kids.isEmpty) {
        subtreeHeight[id] = 0;
      } else {
        var maxH = 0;
        for (final k in kids) {
          final kh = (subtreeHeight[k] ?? 0) + 1;
          if (kh > maxH) maxH = kh;
        }
        subtreeHeight[id] = maxH;
      }
    }

    final rng = math.Random(seed);
    final baseHue = rng.nextDouble() * 360.0;
    final chains = <String, Color>{};

    for (var rIdx = 0; rIdx < roots.length; rIdx++) {
      final root = roots[rIdx];
      final rootHue =
          (baseHue + rIdx * (360.0 / math.max(1, roots.length))) % 360.0;
      final rootColor = _chillPastel(rootHue, sat: 0.56, light: 0.78);
      colors[root.id] = rootColor;
      chains[root.id] = rootColor;
    }

    for (final parentId in bfs) {
      final chain = chains[parentId];
      final kids = treeChildren[parentId]!;
      if (chain == null || kids.isEmpty) continue;

      final currentHue = HSLColor.fromColor(chain).hue;
      final orderedKids = List<String>.from(kids)
        ..sort(
          (a, b) => (subtreeHeight[b] ?? 0).compareTo(subtreeHeight[a] ?? 0),
        );

      final siblingCount = orderedKids.length;
      final direction = rng.nextBool() ? 1.0 : -1.0;

      for (var i = 0; i < orderedKids.length; i++) {
        final childId = orderedKids[i];

        // spread siblings evenly through a narrow hue arc around their parent's color
        final offset = siblingCount == 1
            ? 38.0 * direction
            : -60.0 + 120.0 * i / (siblingCount - 1);
        final newHue = (currentHue + direction * offset + 360.0) % 360.0;
        final newSat = 0.46 + rng.nextDouble() * 0.14;
        final newLight = 0.77 + rng.nextDouble() * 0.08;
        final targetColor = _chillPastel(newHue, sat: newSat, light: newLight);
        // ogni fratello sfuma dal padre della stessa quantità
        final nextColor = _lerpHslPastel(chain, targetColor, 0.68);
        colors[childId] = nextColor;
        chains[childId] = nextColor;
      }
    }
    return colors;
  }

  Offset? righelloPuntoA;
  Offset? righelloPuntoB;
  final List<String> studioHighlighterStrokeIds = [];
  // chiave del RepaintBoundary che avvolge il contenuto del canvas
  final GlobalKey canvasBoundaryKey = GlobalKey();
  bool evidenziatoreLineaRetta = false;
  bool pennaScriviFuoriBolle = true;
  bool evidenziatoreFuoriBolle = false;
  bool altriStrumentiFuoriBolle = false;
  bool gommaPerPunti = false;
  double arrotondamentoPennino = 0.78;
  int profonditaVisibile = 99;
  double intensitaGradienteGerarchico = 0.45;
  Color coloreSecchiello = ColorPalette.pennaPreset.first;
  bool secchielloFuoriBolle = false;
  bool testoScriviFuoriBolle = true;
  // tabella  Righe/colonne di default per la prossima tabella creata
  int tabellaRigheDefault = 3;
  int tabellaColonneDefault = 3;
  // stile di default applicato alle NUOVE caselle di testo create
  double testoFontSizeDefault = 18.0;
  bool testoGrassettoDefault = false;
  bool testoCorsivoDefault = false;
  bool testoSottolineatoDefault = false;
  Color testoColoreDefault = const Color(0xFF000000);
  TextAlign testoAllineamentoDefault = TextAlign.left;
  // rettangolo di anteprima mentre si trascina per creare una nuova casella di testo
  Rect? testoCreazionePreview;
  // id della MediaObject attualmente in modifica con tastiera
  String? mediaInModificaTestoId;
  List<Offset> lassoPercorso = [];
  bool lassoAttivo = false;
  Set<String> bolleSelezionate = {};
  List<Stroke> strokeSelezionati = []; // stroke globali selezionati
  Map<String, List<Stroke>> strokeSelezionatiInBolla = {};
  Offset? lassoMenuPos; // posizione menu contestuale in coord canvas
  bool lassoMenuAperto = false;
  bool lassoSelezionaPerLinee = false;
  bool lassoFormaQuadrato = false;

  Bolla? bollaMenuContesto;
  Offset? bollaMenuPos;
  bool bollaMenuAperto = false;

  bool spazioVuotoMenuAperto = false;
  Offset? spazioVuotoMenuPos;

  bool paginaMenuAperto = false;
  Offset? paginaMenuPos;
  Offset? paginaMenuPageOffset;

  List<Bolla> clipboardBolle = [];
  List<Stroke> clipboardStrokes = [];
  List<MediaObject> clipboardMedia = [];
  // se true, il clipboard contiene bolle
  bool get clipboardHasBolle => clipboardBolle.isNotEmpty;
  bool get hasClipboardData =>
      clipboardBolle.isNotEmpty ||
      clipboardStrokes.isNotEmpty ||
      clipboardMedia.isNotEmpty;

  // drag / Resize selezione lasso
  bool lassoDragAttivo = false;
  bool lassoProntoAlDrag =
      false; // Diventa true dopo long-press per feedback/animazione
  Offset? lassoDragStart; // posizione world al momento del touch-down
  Map<String, Offset> lassoDragOriginalPos =
      {}; // id bolla → posizione originale
  List<Stroke> lassoDragOriginalStrokes = []; // copia degli stroke originali
  Map<String, List<Stroke>> lassoDragOriginalStrokesInBolla = {};
  Rect? lassoResizeOriginalBounds;
  Map<String, ({Offset pos, Size size, List<Stroke> strokes})>
  lassoResizeOriginalBolle = {};
  Map<
    String,
    ({Offset pos, Size size, List<Offset> pathPoints, double fontSize})
  >
  lassoResizeOriginalMedia = {};
  List<Stroke> lassoResizeOriginalStrokes = [];
  Map<String, List<Stroke>> lassoResizeOriginalStrokesInBolla = {};
  bool clipboardIsInternalToBubble = false;
  List<MediaObject> mediaSelezionati = [];
  Map<String, Offset> mediaOriginalPositions = {};

  bool get haSelezioneLasso =>
      bolleSelezionate.isNotEmpty ||
      strokeSelezionati.isNotEmpty ||
      strokeSelezionatiInBolla.isNotEmpty ||
      mediaSelezionati.isNotEmpty;

  // computes the union world-space bounding box of all lasso-selected items
  Rect? lassoSelectionBounds() => ingombroSelezione(
    bolle,
    bolleSelezionate,
    strokeSelezionati,
    strokeSelezionatiInBolla,
    mediaSelezionati,
  );

  bool puntoContenutoInSelezione(Offset p) {
    final bounds = lassoSelectionBounds();
    if (bounds != null && bounds.inflate(10).contains(p)) {
      return true;
    }
    for (final id in bolleSelezionate) {
      final idx = bolle.indexWhere((b) => b.id == id);
      if (idx >= 0) {
        final b = bolle[idx];
        final rect = Rect.fromLTWH(
          b.posizione.dx - 12,
          b.posizione.dy - 12,
          b.larghezza + 24,
          b.altezza + 24,
        );
        if (rect.contains(p)) return true;
      }
    }
    for (final s in strokeSelezionati) {
      for (final pt in s.punti) {
        if ((pt.posizione - p).distanceSquared <= 576.0) {
          return true;
        }
      }
    }
    for (final entry in strokeSelezionatiInBolla.entries) {
      final idx = bolle.indexWhere((b) => b.id == entry.key);
      if (idx < 0) continue;
      final bPos = bolle[idx].posizione;
      for (final s in entry.value) {
        for (final pt in s.punti) {
          if (((pt.posizione + bPos) - p).distanceSquared <= 576.0) {
            return true;
          }
        }
      }
    }
    for (final m in mediaSelezionati) {
      final rect = Rect.fromLTWH(
        m.posizione.dx - 12,
        m.posizione.dy - 12,
        m.larghezza + 24,
        m.altezza + 24,
      );
      if (rect.contains(p)) return true;
    }
    // fallback se c'era ancora un lassoPercorso attivo
    if (lassoContiene(p)) return true;
    return false;
  }

  String? bollaAncoraId; // ID of the anchored bubble
  Offset? bollaAncoraPos;

  MediaObject? mediaGesto;
  Offset? mediaOriginalPos;
  Size? mediaOriginalSize;
  Offset? mediaDragOffset;
  String? mediaSelezionatoId;

  String? testoSelezioneMediaId;
  int? testoSelezioneStart;
  int? testoSelezioneEnd;
  bool testoSelezioneMenuAperto = false;
  Offset? testoSelezioneMenuPos;

  void clearTestoSelezione() {
    testoSelezioneMediaId = null;
    testoSelezioneStart = null;
    testoSelezioneEnd = null;
    testoSelezioneMenuAperto = false;
    testoSelezioneMenuPos = null;
  }

  bool get spostaMedia => modoDito == ModoDito.spostaMedia;
  bool get ridimensionaMedia => modoDito == ModoDito.ridimensionaMedia;

  final StileBolla stileBolla = const StileBolla();
  final List<Map<String, dynamic>> _undoStack = [];
  final List<Map<String, dynamic>> _redoStack = [];

  late Offset paginaAttiva;
  int? spilloPartenzaNuovaBollaIndex;
  bool modalitaTastiera = false;
  String? bollaSelezionataTastieraId;
  bool laserStudioAttivo = false;
  bool laserStudioSciaAttiva = false;
  Offset? laserStudioPosizione;
  final List<List<({Offset pos, int ts})>> laserStudioScia = [];
  Timer? _laserFadeTimer;
  Timer? _layoutAnimationTimer;

  static const int laserHoldMs = 800;
  static const int laserFadeMs = 700;

  void addLaserTrailPoint(
    Offset pos, {
    required bool newStroke,
    required VoidCallback onTick,
  }) {
    if (!laserStudioSciaAttiva) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (newStroke || laserStudioScia.isEmpty) {
      laserStudioScia.add([(pos: pos, ts: now)]);
    } else {
      final current = laserStudioScia.last;
      if (current.isEmpty || (current.last.pos - pos).distance >= 2.0) {
        current.add((pos: pos, ts: now));
      }
    }
    _ensureLaserFadeTimer(onTick);
  }

  void _ensureLaserFadeTimer(VoidCallback onTick) {
    _laserFadeTimer?.cancel();
    _laserFadeTimer = Timer.periodic(const Duration(milliseconds: 33), (timer) {
      if (laserStudioScia.isEmpty) {
        timer.cancel();
        if (identical(_laserFadeTimer, timer)) _laserFadeTimer = null;
        return;
      }
      final cutoff =
          DateTime.now().millisecondsSinceEpoch - (laserHoldMs + laserFadeMs);
      for (final seg in laserStudioScia) {
        seg.removeWhere((p) => p.ts < cutoff);
      }
      laserStudioScia.removeWhere((seg) => seg.isEmpty);
      onTick();
      if (laserStudioScia.isEmpty) {
        timer.cancel();
        if (identical(_laserFadeTimer, timer)) _laserFadeTimer = null;
      }
    });
  }

  void clearLaserTrail() {
    _laserFadeTimer?.cancel();
    _laserFadeTimer = null;
    _layoutAnimationTimer?.cancel();
    _layoutAnimationTimer = null;
    laserStudioScia.clear();
  }

  CanvasState(this.document, {this.onImageCacheChanged})
    : strokeGlobali = List<Stroke>.from(document.strokeGlobali) {
    paginaAttiva =
        document.paginaAttiva ??
        document.pagine.firstOrNull ??
        const Offset(0, 0);
    unawaited(_loadBackgroundAndMedia());
  }

  Future<void> _loadBackgroundAndMedia() async {
    if (_disposed || _isLoadingBackgrounds) return;
    _isLoadingBackgrounds = true;
    try {
      for (final m in document.media) {
        if (m.imagePath.isNotEmpty) await _loadImage(m.imagePath);
        if (_disposed) return;
      }
      final bgImgPath = document.backgroundImagePath;
      if (bgImgPath != null) await _loadImage(bgImgPath);
      if (_disposed) return;
      final pdfPath = document.backgroundPdfPath;
      if (pdfPath != null && cachedPdfPages.isEmpty) {
        final file = File(pdfPath);
        if (await file.exists()) {
          if (_disposed) return;
          final docPdf = await pdfx.PdfDocument.openFile(pdfPath);
          try {
            final pageCount = docPdf.pagesCount;
            final paginePdf = <Offset>[];
            for (int i = 1; i <= pageCount; i++) {
              if (_disposed) return;
              final page = await docPdf.getPage(i);
              try {
                final pageImage = await page.render(
                  width: page.width * 2,
                  height: page.height * 2,
                  format: pdfx.PdfPageImageFormat.png,
                );
                if (_disposed) return;
                if (pageImage != null) {
                  final codec = await ui.instantiateImageCodec(pageImage.bytes);
                  try {
                    final frameInfo = await codec.getNextFrame();
                    if (_disposed) {
                      frameInfo.image.dispose();
                      return;
                    }
                    cachedPdfPages[i] = frameInfo.image;
                    paginePdf.add(Offset(0, (i - 1).toDouble()));
                    onImageCacheChanged?.call();
                  } finally {
                    codec.dispose();
                  }
                }
              } finally {
                await page.close();
              }
            }
            if (!_disposed && document.pagine.length < pageCount) {
              document.pagine
                ..clear()
                ..addAll(paginePdf);
              paginaAttiva = document.pagine.first;
            }
          } finally {
            await docPdf.close();
          }
        }
      }
    } catch (_) {
      // A broken background must not prevent the document from opening.
    } finally {
      _isLoadingBackgrounds = false;
    }
  }

  Size get canvasSize => document.dimensioneCanvas;

  void syncToDocument() {
    document.strokeGlobali = List<Stroke>.from(strokeGlobali);
    document.paginaAttiva = paginaAttiva;
    document.aggiornatoIl = DateTime.now();
  }

  void espandiCanvas(LatoBolla lato) {
    if (document.formato == CanvasFormato.infinito) return;

    recordHistory();

    final baseSize = document.pageSize;
    final gap = NoteDocument.gapPagine;

    final p0 = paginaAttiva;
    Offset newPage;

    if (lato == LatoBolla.destro) {
      newPage = Offset(p0.dx + 1, p0.dy);
      document.pagine.add(newPage);
      paginaAttiva = newPage;
    } else if (lato == LatoBolla.basso) {
      newPage = Offset(p0.dx, p0.dy + 1);
      document.pagine.add(newPage);
      paginaAttiva = newPage;
    } else if (lato == LatoBolla.sinistro) {
      newPage = Offset(p0.dx - 1, p0.dy);
      document.pagine.add(newPage);
      final newMinX = document.pagine.map((p) => p.dx).reduce(math.min);
      if (newMinX < 0) {
        final shift = -newMinX;
        for (int i = 0; i < document.pagine.length; i++) {
          document.pagine[i] = Offset(
            document.pagine[i].dx + shift,
            document.pagine[i].dy,
          );
        }
        _shiftContent(Offset((baseSize.width + gap) * shift, 0));
        paginaAttiva = Offset(newPage.dx + shift, newPage.dy);
      } else {
        paginaAttiva = newPage;
      }
    } else if (lato == LatoBolla.sopra) {
      newPage = Offset(p0.dx, p0.dy - 1);
      document.pagine.add(newPage);
      final newMinY = document.pagine.map((p) => p.dy).reduce(math.min);
      if (newMinY < 0) {
        final shift = -newMinY;
        for (int i = 0; i < document.pagine.length; i++) {
          document.pagine[i] = Offset(
            document.pagine[i].dx,
            document.pagine[i].dy + shift,
          );
        }
        _shiftContent(Offset(0, (baseSize.height + gap) * shift));
        paginaAttiva = Offset(newPage.dx, newPage.dy + shift);
      } else {
        paginaAttiva = newPage;
      }
    }
  }

  void _shiftContent(Offset delta) {
    for (final b in bolle) {
      b.posizione += delta;
      for (final s in b.strokes) {
        for (int i = 0; i < s.punti.length; i++) {
          s.punti[i] = PuntoInk(
            s.punti[i].posizione + delta,
            s.punti[i].pressione,
          );
        }
      }
    }
    for (final s in strokeGlobali) {
      for (int i = 0; i < s.punti.length; i++) {
        s.punti[i] = PuntoInk(
          s.punti[i].posizione + delta,
          s.punti[i].pressione,
        );
      }
    }
  }

  void addMedia(MediaObject obj) {
    recordHistory();
    document.media.add(obj);
    if (!cachedImages.containsKey(obj.imagePath) && obj.imagePath.isNotEmpty) {
      unawaited(_loadImage(obj.imagePath));
    }
    syncToDocument();
  }

  void addShape(MediaObject obj) {
    addMedia(obj);
  }

  MediaObject? mediaById(String id) {
    for (final m in document.media) {
      if (m.id == id) return m;
    }
    return null;
  }

  void toggleMediaFilled(MediaObject media, {Color? fillColor}) {
    recordHistory();
    media.filled = !media.filled;
    if (fillColor != null) {
      media.fillColor = fillColor;
    } else {
      media.fillColor ??= media.strokeColor.withValues(alpha: 0.22);
    }
    syncToDocument();
  }

  int profonditaBolla(String id) {
    final roots = bolle.where((b) => b.connessioni.isEmpty).toList();
    final queue = <(String, int)>[];
    final seen = <String>{};
    for (final r in roots) {
      queue.add((r.id, 0));
      seen.add(r.id);
    }
    final map = {for (final b in bolle) b.id: b};
    while (queue.isNotEmpty) {
      final (curr, depth) = queue.removeAt(0);
      if (curr == id) return depth;
      final b = map[curr];
      if (b == null) continue;
      for (final c in b.connessioni) {
        if (seen.add(c.idDestinazione)) {
          queue.add((c.idDestinazione, depth + 1));
        }
      }
    }
    return 0;
  }

  Color coloreGerarchicoPerProfondita(int depth) =>
      coloreGerarchico(depth, intensitaGradienteGerarchico);

  Future<ui.Image?> _loadImage(String path) {
    if (_disposed) return Future.value(null);
    final cached = cachedImages[path];
    if (cached != null) return Future.value(cached);
    return _imageLoads.putIfAbsent(path, () async {
      ui.Image? image;
      try {
        final file = File(path);
        if (!await file.exists() || _disposed) return null;
        final bytes = await file.readAsBytes();
        if (_disposed) return null;
        final codec = await ui.instantiateImageCodec(bytes);
        try {
          if (_disposed) return null;
          final frame = await codec.getNextFrame();
          image = frame.image;
          if (_disposed) {
            image.dispose();
            image = null;
            return null;
          }
          cachedImages[path] = image;
          onImageCacheChanged?.call();
          return image;
        } finally {
          codec.dispose();
        }
      } catch (_) {
        image?.dispose();
        return null;
      } finally {
        _imageLoads.remove(path);
      }
    });
  }

  void removeMedia(String id) {
    recordHistory();
    document.media.removeWhere((m) => m.id == id);
    syncToDocument();
  }

  bool fitBollaToText(Bolla bolla) {
    const minW = 120.0;
    const minH = 72.0;
    const double uniformPad = 20.0;

    final testo = bolla.testoRiconosciuto?.trim();
    Size? targetSize;
    double? strokeMinX;
    double? strokeMinY;
    double? strokeContentW;
    double? strokeContentH;

    if (testo != null && testo.isNotEmpty) {
      final maxWidth = document.formato == CanvasFormato.infinito
          ? 760.0
          : math.max(240.0, document.pageSize.width * 0.72);
      final tp = TextPainter(
        text: TextSpan(
          text: testo,
          style: const TextStyle(
            fontSize: 18,
            height: 1.28,
            color: Colors.black,
            fontFamily: 'Roboto',
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: maxWidth);
      targetSize = Size(tp.width + uniformPad * 2, tp.height + uniformPad * 2);
    } else if (bolla.strokes.isNotEmpty) {
      double minX = double.infinity;
      double minY = double.infinity;
      double maxX = -double.infinity;
      double maxY = -double.infinity;
      for (final stroke in bolla.strokes) {
        final halfW = stroke.spessoreBase / 2.0;
        for (final p in stroke.punti) {
          minX = math.min(minX, p.posizione.dx - halfW);
          minY = math.min(minY, p.posizione.dy - halfW);
          maxX = math.max(maxX, p.posizione.dx + halfW);
          maxY = math.max(maxY, p.posizione.dy + halfW);
        }
      }
      if (minX.isFinite && minY.isFinite && maxX.isFinite && maxY.isFinite) {
        final contentW = math.max(1.0, maxX - minX);
        final contentH = math.max(1.0, maxY - minY);
        strokeMinX = minX;
        strokeMinY = minY;
        strokeContentW = contentW;
        strokeContentH = contentH;
        targetSize = Size(contentW + uniformPad * 2, contentH + uniformPad * 2);
      }
    }

    if (targetSize == null) return false;

    Rect? pageRect;
    if (document.formato != CanvasFormato.infinito) {
      final pageSize = document.pageSize;
      final pageStep = pageSize.width + NoteDocument.gapPagine;
      final pageStepY = pageSize.height + NoteDocument.gapPagine;
      final bubbleCenter = bolla.centro;
      Offset? bubblePage;
      for (final page in document.pagine) {
        final rect = Rect.fromLTWH(
          page.dx * pageStep,
          page.dy * pageStepY,
          pageSize.width,
          pageSize.height,
        );
        if (rect.contains(bubbleCenter)) {
          bubblePage = page;
          break;
        }
      }
      if (bubblePage == null && document.pagine.isNotEmpty) {
        bubblePage = document.pagine.reduce((nearest, page) {
          final nearestCenter = Offset(
            nearest.dx * pageStep + pageSize.width / 2,
            nearest.dy * pageStepY + pageSize.height / 2,
          );
          final candidateCenter = Offset(
            page.dx * pageStep + pageSize.width / 2,
            page.dy * pageStepY + pageSize.height / 2,
          );
          return (candidateCenter - bubbleCenter).distanceSquared <
                  (nearestCenter - bubbleCenter).distanceSquared
              ? page
              : nearest;
        });
      }
      bubblePage ??= paginaAttiva;
      pageRect = Rect.fromLTWH(
        bubblePage.dx * pageStep,
        bubblePage.dy * pageStepY,
        pageSize.width,
        pageSize.height,
      );
    }

    final newWidth = targetSize.width.clamp(
      minW,
      pageRect == null ? 2000.0 : math.max(minW, pageRect.width - 24.0),
    );
    final newHeight = targetSize.height.clamp(
      minH,
      pageRect == null ? 2000.0 : math.max(minH, pageRect.height - 24.0),
    );

    if (strokeMinX != null &&
        strokeMinY != null &&
        strokeContentW != null &&
        strokeContentH != null) {
      final padX = (newWidth - strokeContentW) / 2.0;
      final padY = (newHeight - strokeContentH) / 2.0;
      final shiftX = strokeMinX - padX;
      final shiftY = strokeMinY - padY;
      if (shiftX != 0.0 || shiftY != 0.0) {
        for (final stroke in bolla.strokes) {
          for (int i = 0; i < stroke.punti.length; i++) {
            stroke.punti[i] = PuntoInk(
              stroke.punti[i].posizione - Offset(shiftX, shiftY),
              stroke.punti[i].pressione,
            );
          }
        }
      }
    }

    bolla.larghezza = newWidth.toDouble();
    bolla.altezza = newHeight.toDouble();

    if (pageRect != null) {
      bolla.posizione = Offset(
        bolla.posizione.dx.clamp(
          pageRect.left,
          math.max(pageRect.left, pageRect.right - bolla.larghezza),
        ),
        bolla.posizione.dy.clamp(
          pageRect.top,
          math.max(pageRect.top, pageRect.bottom - bolla.altezza),
        ),
      );
    }
    return true;
  }

  bool autoResizeBolle({Bolla? targetBolla}) {
    recordHistory();
    bool anyChanged = false;

    final bolleDaModificare = targetBolla != null
        ? [targetBolla]
        : (bolleSelezionate.isNotEmpty
              ? bolle.where((b) => bolleSelezionate.contains(b.id)).toList()
              : (autoLayoutTuttaPagina
                    ? bolle
                    : bolle.where((b) => !b.isAnchored).toList()));

    for (final b in bolleDaModificare) {
      if (fitBollaToText(b)) {
        anyChanged = true;
      }
    }

    if (anyChanged) {
      syncToDocument();
    }
    return anyChanged;
  }

  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;
  void recordHistory() {
    _undoStack.add(_snapshot());
    if (_undoStack.length > 20) {
      _undoStack.removeAt(0);
    }
    _redoStack.clear();
  }

  bool undo() {
    if (_undoStack.isEmpty) return false;
    _redoStack.add(_snapshot());
    _restore(_undoStack.removeLast());
    return true;
  }

  bool redo() {
    if (_redoStack.isEmpty) return false;
    _undoStack.add(_snapshot());
    _restore(_redoStack.removeLast());
    return true;
  }

  Map<String, dynamic> _snapshot() => {
    'bubbles': document.bolle.map((b) => b.toJson()).toList(),
    'globalStrokes': strokeGlobali.map((s) => s.toJson()).toList(),
    'media': document.media.map((m) => m.toJson()).toList(),
    'paginaAttiva': {'x': paginaAttiva.dx, 'y': paginaAttiva.dy},
    'autoLayoutState': document.autoLayoutState,
  };

  void _restore(Map<String, dynamic> snapshot) {
    clearLasso();
    clearTestoSelezione();
    mediaSelezionatoId = null;
    document.bolle
      ..clear()
      ..addAll(
        (snapshot['bubbles'] as List<dynamic>).map(
          (b) => Bolla.fromJson(b as Map<String, dynamic>),
        ),
      );
    strokeGlobali = (snapshot['globalStrokes'] as List<dynamic>)
        .map((s) => Stroke.fromJson(s as Map<String, dynamic>))
        .toList();
    if (snapshot['media'] != null) {
      document.media
        ..clear()
        ..addAll(
          (snapshot['media'] as List<dynamic>).map(
            (m) => MediaObject.fromJson(m as Map<String, dynamic>),
          ),
        );
    }
    if (snapshot['pages'] != null) {
      document.pagine
        ..clear()
        ..addAll(
          (snapshot['pages'] as List<dynamic>).map(
            (p) =>
                Offset((p['x'] as num).toDouble(), (p['y'] as num).toDouble()),
          ),
        );
    }
    if (snapshot['paginaAttiva'] != null) {
      paginaAttiva = Offset(
        (snapshot['paginaAttiva']['x'] as num).toDouble(),
        (snapshot['paginaAttiva']['y'] as num).toDouble(),
      );
    }
    document.autoLayoutState =
        snapshot['autoLayoutState'] as Map<String, dynamic>?;
    strokeCorrente = [];
    bollaAttiva = null;
    posizioneGomma = null;
    modoDito = ModoDito.niente;
    bollaGesto = null;
    offsetDrag = null;
    bollaInCreazione = null;
    latoNuovaBolla = null;
    syncToDocument();
  }

  bool applyAutoLayout(Size viewportSize, {VoidCallback? onTick}) {
    final pageBounds = _activeLayoutBounds(viewportSize);
    final selection = _autoLayoutSelection(pageBounds);
    if (selection.where((b) => !b.isAnchored).isEmpty) return false;

    final state = document.autoLayoutState;
    final sameScope =
        state != null &&
        state['scope'] == (autoLayoutTuttaPagina ? 'page' : 'component') &&
        _sameIds(state['ids'], selection.map((b) => b.id).toSet());

    var nextIndex = sameScope
        ? ((state['index'] as num? ?? 0).toInt() + 1) % 2
        : 1;
    final zero = sameScope
        ? _positionsFromJson(state['zero'])
        : {for (final b in selection) b.id: b.posizione};

    recordHistory();

    final targetPositions = <String, Offset>{};
    if (nextIndex == 0) {
      for (final b in selection) {
        final p = zero[b.id];
        if (p != null && !b.isAnchored) {
          targetPositions[b.id] = _clampBolla(p, b, pageBounds);
        }
      }
    } else {
      final variant = switch (nextIndex) {
        1 => AutoLayoutVariant.tree,
        2 => AutoLayoutVariant.radial,
        _ => AutoLayoutVariant.graph,
      };
      final positions = AutoLayoutEngine.compute(
        document: document,
        selected: selection,
        bounds: pageBounds,
        variant: variant,
      );
      for (final b in selection) {
        final p = positions[b.id];
        if (p != null) {
          targetPositions[b.id] = _clampBolla(p, b, pageBounds);
        }
      }
    }

    final startPositions = {for (final b in selection) b.id: b.posizione};
    final attachedMedia = <({MediaObject media, String bollaId, Offset rel})>[];
    for (final m in media) {
      final parentId = m.parentBubbleId;
      if (parentId == null || !targetPositions.containsKey(parentId)) continue;
      attachedMedia.add((
        media: m,
        bollaId: parentId,
        rel: m.posizione - startPositions[parentId]!,
      ));
    }
    final startTime = DateTime.now().millisecondsSinceEpoch;
    const durationMs = 350;

    _layoutAnimationTimer?.cancel();
    _layoutAnimationTimer = Timer.periodic(const Duration(milliseconds: 16), (
      timer,
    ) {
      final elapsed = DateTime.now().millisecondsSinceEpoch - startTime;
      final t = (elapsed / durationMs).clamp(0.0, 1.0);
      final curveT = Curves.easeOutCubic.transform(t);

      for (final b in selection) {
        final start = startPositions[b.id];
        final target = targetPositions[b.id];
        if (start != null && target != null) {
          b.posizione = Offset.lerp(start, target, curveT)!;
        }
      }
      for (final item in attachedMedia) {
        final b = selection.where((x) => x.id == item.bollaId).firstOrNull;
        if (b != null) {
          item.media.posizione = b.posizione + item.rel;
        }
      }

      for (final b in bolle) {
        for (final c in b.connessioni) {
          final target = bolle
              .where((x) => x.id == c.idDestinazione)
              .firstOrNull;
          if (target == null) continue;
          c.latoPartenza = b.latoVerso(target.centro);
          c.latoArrivo = target.latoVerso(b.centro);
        }
      }

      onTick?.call();

      if (t >= 1.0) {
        timer.cancel();
        _layoutAnimationTimer = null;
        syncToDocument();
      }
    });

    document.autoLayoutState = {
      'index': nextIndex,
      'scope': autoLayoutTuttaPagina ? 'page' : 'component',
      'pageX': paginaAttiva.dx,
      'pageY': paginaAttiva.dy,
      'ids': selection.map((b) => b.id).toList(),
      'zero': zero.map((id, p) => MapEntry(id, {'x': p.dx, 'y': p.dy})),
    };
    syncToDocument();
    return true;
  }

  void markManualBubbleLayoutEdit() {
    document.autoLayoutState = null;
  }

  Rect _activeLayoutBounds(Size viewportSize) {
    if (document.formato != CanvasFormato.infinito) {
      final base = document.pageSize;
      final gap = NoteDocument.gapPagine;
      return Rect.fromLTWH(
        paginaAttiva.dx * (base.width + gap),
        paginaAttiva.dy * (base.height + gap),
        base.width,
        base.height,
      ).deflate(24);
    }
    final inv = Matrix4.inverted(transformation.value);
    final tl = MatrixUtils.transformPoint(inv, Offset.zero);
    final br = MatrixUtils.transformPoint(
      inv,
      Offset(viewportSize.width, viewportSize.height),
    );
    return Rect.fromPoints(tl, br).deflate(40);
  }

  List<Bolla> _autoLayoutSelection(Rect bounds) {
    final pageBubbles = bolle.where((b) {
      if (document.formato == CanvasFormato.infinito) return true;
      return bounds.inflate(24).contains(b.centro);
    }).toList();
    if (autoLayoutTuttaPagina || pageBubbles.isEmpty) return pageBubbles;
    final seed =
        lastSelectedBubble != null &&
            pageBubbles.any((b) => b.id == lastSelectedBubble!.id)
        ? lastSelectedBubble!
        : pageBubbles.first;
    final ids = _connectedComponent(
      seed.id,
      pageBubbles.map((b) => b.id).toSet(),
    );
    return pageBubbles.where((b) => ids.contains(b.id)).toList();
  }

  Set<String> _connectedComponent(String seed, Set<String> allowed) {
    final seen = <String>{seed};
    final queue = <String>[seed];
    while (queue.isNotEmpty) {
      final id = queue.removeAt(0);
      final b = bolle.where((x) => x.id == id).firstOrNull;
      if (b != null) {
        for (final c in b.connessioni) {
          if (allowed.contains(c.idDestinazione) &&
              seen.add(c.idDestinazione)) {
            queue.add(c.idDestinazione);
          }
        }
      }
      for (final other in bolle) {
        if (!allowed.contains(other.id)) continue;
        if (other.connessioni.any((c) => c.idDestinazione == id) &&
            seen.add(other.id)) {
          queue.add(other.id);
        }
      }
    }
    return seen;
  }

  bool _sameIds(Object? raw, Set<String> ids) {
    final other = _idsFromJson(raw);
    return other.length == ids.length && other.containsAll(ids);
  }

  Set<String> _idsFromJson(Object? raw) =>
      raw is List ? raw.map((e) => e.toString()).toSet() : <String>{};

  Map<String, Offset> _positionsFromJson(Object? raw) {
    if (raw is! Map) return {};
    return raw.map((key, value) {
      final p = value as Map;
      return MapEntry(
        key.toString(),
        Offset((p['x'] as num).toDouble(), (p['y'] as num).toDouble()),
      );
    });
  }

  Offset _clampBolla(Offset p, Bolla b, Rect bounds) => Offset(
    p.dx.clamp(bounds.left, math.max(bounds.left, bounds.right - b.larghezza)),
    p.dy.clamp(bounds.top, math.max(bounds.top, bounds.bottom - b.altezza)),
  );

  void fitToView(Size viewport) {
    if (document.formato != CanvasFormato.infinito) {
      final canvas = canvasSize;
      // fit normale senza rotazione - usa tutto lo spazio disponibile con più margine
      final scaleX = viewport.width / canvas.width;
      final scaleY = viewport.height / canvas.height;
      final scale =
          (scaleX < scaleY ? scaleX : scaleY) * 0.85; // Aumentato il margine
      final dx = (viewport.width - canvas.width * scale) / 2;
      final dy = (viewport.height - canvas.height * scale) / 2;
      transformation.value = _viewportMatrix(dx: dx, dy: dy, scale: scale);
    } else {
      const scale = 1.0;
      final anchor = document.bolle.isNotEmpty
          ? document.bolle.first.posizione
          : const Offset(100, 150);
      final dx = viewport.width * 0.15 - anchor.dx * scale;
      final dy = viewport.height * 0.2 - anchor.dy * scale;
      transformation.value = _viewportMatrix(dx: dx, dy: dy, scale: scale);
    }
  }

  int schemaCycleIndex = 0;

  // restituisce i rettangoli di ciascuno schema
  List<Rect> computeSchemaBounds() {
    if (document.bolle.isNotEmpty) {
      final byId = {for (final b in document.bolle) b.id: b};
      final adj = <String, Set<String>>{
        for (final b in document.bolle) b.id: <String>{},
      };
      for (final b in document.bolle) {
        for (final c in b.connessioni) {
          if (byId.containsKey(c.idDestinazione)) {
            adj[b.id]!.add(c.idDestinazione);
            adj[c.idDestinazione]!.add(b.id);
          }
        }
      }

      final visited = <String>{};
      final result = <Rect>[];
      for (final b in document.bolle) {
        if (!visited.add(b.id)) continue;
        final queue = <String>[b.id];
        Rect? bounds;
        while (queue.isNotEmpty) {
          final id = queue.removeAt(0);
          final node = byId[id]!;
          final r = Rect.fromLTWH(
            node.posizione.dx,
            node.posizione.dy,
            node.larghezza,
            node.altezza,
          );
          bounds = bounds == null ? r : bounds.expandToInclude(r);
          for (final next in adj[id]!) {
            if (visited.add(next)) {
              queue.add(next);
            }
          }
        }
        if (bounds != null) result.add(bounds);
      }
      return result;
    }

    if (document.media.isNotEmpty) {
      Rect? bounds;
      for (final m in document.media) {
        final r = Rect.fromLTWH(
          m.posizione.dx,
          m.posizione.dy,
          m.larghezza,
          m.altezza,
        );
        bounds = bounds == null ? r : bounds.expandToInclude(r);
      }
      if (bounds != null) return [bounds];
    }

    if (document.strokeGlobali.isNotEmpty) {
      double? minX, minY, maxX, maxY;
      for (final s in document.strokeGlobali) {
        for (final p in s.punti) {
          minX = minX == null ? p.posizione.dx : math.min(minX, p.posizione.dx);
          minY = minY == null ? p.posizione.dy : math.min(minY, p.posizione.dy);
          maxX = maxX == null ? p.posizione.dx : math.max(maxX, p.posizione.dx);
          maxY = maxY == null ? p.posizione.dy : math.max(maxY, p.posizione.dy);
        }
      }
      if (minX != null && minY != null && maxX != null && maxY != null) {
        return [Rect.fromLTRB(minX, minY, maxX, maxY)];
      }
    }

    return const [Rect.fromLTWH(200000, 200000, 200, 120)];
  }

  int cycleToNextSchema(Size viewport) {
    final schemas = computeSchemaBounds();
    if (schemas.isEmpty) return 0;

    schemaCycleIndex = schemaCycleIndex % schemas.length;
    final currentCenter =
        schemas[schemaCycleIndex].center + const Offset(80, 80);
    final screenPoint = MatrixUtils.transformPoint(
      transformation.value,
      currentCenter,
    );
    final visibleRect = Offset.zero & viewport;
    if (schemas.length > 1 && visibleRect.contains(screenPoint)) {
      schemaCycleIndex = (schemaCycleIndex + 1) % schemas.length;
    }

    final targetCenter =
        schemas[schemaCycleIndex].center + const Offset(80, 80);
    final rawScale = transformation.value.storage[0];
    final scale = rawScale > 0 ? rawScale : 1.0;
    final dx = viewport.width / 2 - targetCenter.dx * scale;
    final dy = viewport.height / 2 - targetCenter.dy * scale;
    transformation.value = _viewportMatrix(dx: dx, dy: dy, scale: scale);
    return schemaCycleIndex;
  }

  Matrix4 _viewportMatrix({
    required double dx,
    required double dy,
    required double scale,
  }) {
    final matrix = Matrix4.identity();
    matrix[0] = scale;
    matrix[5] = scale;
    matrix[12] = dx;
    matrix[13] = dy;
    return matrix;
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _laserFadeTimer?.cancel();
    _layoutAnimationTimer?.cancel();
    for (final image in cachedImages.values) {
      image.dispose();
    }
    for (final image in cachedPdfPages.values) {
      image.dispose();
    }
    cachedImages.clear();
    cachedPdfPages.clear();
    _imageLoads.clear();
    transformation.dispose();
  }

  void calcolaSelezioneLasso() {
    // per il rettangolo bastano 2 punti
    if (lassoFormaQuadrato) {
      if (lassoPercorso.length < 2) return;
    } else {
      // a mano libera ne servono almeno 3
      if (lassoPercorso.length < 3) return;
    }

    bolleSelezionate.clear();
    strokeSelezionati.clear();
    strokeSelezionatiInBolla.clear();
    mediaSelezionati.clear();

    // calculate selection bounds for square mode
    Rect? selectionBounds;
    if (lassoFormaQuadrato && lassoPercorso.length >= 2) {
      final p1 = lassoPercorso[0];
      final p2 = lassoPercorso[1];
      selectionBounds = Rect.fromPoints(p1, p2);
    }

    // punto dentro la selezione
    bool pointInSelection(Offset p) {
      if (lassoFormaQuadrato && selectionBounds != null) {
        return selectionBounds.contains(p);
      }
      return _lassoContienePoint(p);
    }

    // tratto selezionato
    bool strokeSelected(Stroke stroke, Offset offset) {
      return stroke.punti.any((p) => pointInSelection(p.posizione + offset));
    }

    // media o casella di testo selezionati
    bool mediaSelected(MediaObject m) {
      final r = Rect.fromLTWH(
        m.posizione.dx,
        m.posizione.dy,
        m.larghezza,
        m.altezza,
      );
      if (selectionBounds != null && selectionBounds.overlaps(r)) return true;
      return pointInSelection(r.center) ||
          pointInSelection(r.topLeft) ||
          pointInSelection(r.topRight) ||
          pointInSelection(r.bottomLeft) ||
          pointInSelection(r.bottomRight) ||
          lassoPercorso.any((p) => r.contains(p));
    }

    // prima controlla se il lasso è completamente dentro una bolla
    for (final bolla in document.bolle) {
      final bollaBounds = Rect.fromLTWH(
        bolla.posizione.dx,
        bolla.posizione.dy,
        bolla.larghezza,
        bolla.altezza,
      );

      // verifica se tutti i punti del lasso sono dentro la bolla
      final lassoDentroBolla = lassoPercorso.every(
        (p) => bollaBounds.contains(p),
      );

      if (lassoDentroBolla) {
        // il lasso è dentro questa bolla
        final strokeInBolla = <Stroke>[];
        for (final stroke in bolla.strokes) {
          if (strokeSelected(stroke, bolla.posizione)) {
            strokeInBolla.add(stroke);
          }
        }
        if (strokeInBolla.isNotEmpty) {
          strokeSelezionatiInBolla[bolla.id] = strokeInBolla;
        }
        for (final m in document.media) {
          if (m.kind == MediaObjectKind.testo && mediaSelected(m)) {
            mediaSelezionati.add(m);
          }
        }
        lassoPercorso.clear();
        lassoAttivo = false;
        return; // Non selezionare bolle se il lasso è dentro una bolla
      }
    }

    // se il lasso esce dalle bolle, seleziona le bolle
    for (final bolla in document.bolle) {
      final bollaBounds = Rect.fromLTWH(
        bolla.posizione.dx,
        bolla.posizione.dy,
        bolla.larghezza,
        bolla.altezza,
      );
      final lassoEsceDallaBolla = lassoPercorso.any(
        (p) => !bollaBounds.contains(p),
      );
      final toccaBolla =
          pointInSelection(bolla.centro) ||
          pointInSelection(bollaBounds.topLeft) ||
          pointInSelection(bollaBounds.topRight) ||
          pointInSelection(bollaBounds.bottomLeft) ||
          pointInSelection(bollaBounds.bottomRight) ||
          lassoPercorso.any((p) => bollaBounds.contains(p));
      if (lassoEsceDallaBolla && toccaBolla) {
        bolleSelezionate.add(bolla.id);
      }
    }

    for (final stroke in strokeGlobali) {
      if (strokeSelected(stroke, Offset.zero)) {
        strokeSelezionati.add(stroke);
      }
    }

    for (final m in document.media) {
      if (mediaSelected(m)) {
        mediaSelezionati.add(m);
      }
    }

    // il percorso del lasso scompare
    lassoPercorso.clear();
    lassoAttivo = false;
  }

  bool _lassoContienePoint(Offset p) {
    if (lassoPercorso.length < 3) return false;
    final path = _lassoPath;
    return path.contains(p);
  }

  bool lassoContiene(Offset p) {
    if (lassoPercorso.length < 2) return false;
    if (lassoFormaQuadrato) {
      final rect = Rect.fromPoints(lassoPercorso.first, lassoPercorso.last);
      return rect.contains(p);
    }
    final path = Path()..moveTo(lassoPercorso.first.dx, lassoPercorso.first.dy);
    for (final pt in lassoPercorso.skip(1)) {
      path.lineTo(pt.dx, pt.dy);
    }
    path.close();
    return path.contains(p);
  }

  Path get _lassoPath {
    if (lassoFormaQuadrato && lassoPercorso.length >= 2) {
      return Path()
        ..addRect(Rect.fromPoints(lassoPercorso[0], lassoPercorso[1]));
    }
    final path = Path()..moveTo(lassoPercorso.first.dx, lassoPercorso.first.dy);
    for (final p in lassoPercorso.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    if (!lassoAttivo) path.close();
    return path;
  }

  void clearLasso() {
    lassoPercorso.clear();
    lassoAttivo = false;
    bolleSelezionate.clear();
    strokeSelezionati.clear();
    strokeSelezionatiInBolla.clear();
    mediaSelezionati.clear();
    lassoMenuPos = null;
    lassoMenuAperto = false;
    lassoDragAttivo = false;
    lassoProntoAlDrag = false;
    lassoDragStart = null;
    lassoDragOriginalPos.clear();
    mediaSelezionati = [];
    mediaOriginalPositions = {};
    lassoDragOriginalStrokes.clear();
    lassoDragOriginalStrokesInBolla.clear();
  }

  void copiaSelezioneLasso() {
    clipboardBolle.clear();
    clipboardStrokes.clear();
    clipboardMedia.clear();
    clipboardIsInternalToBubble = false;

    // la selezione sta tutta dentro una bolla?
    final isInternal =
        bolleSelezionate.isEmpty &&
        strokeSelezionati.isEmpty &&
        strokeSelezionatiInBolla.length == 1;

    if (isInternal) {
      clipboardIsInternalToBubble = true;
      final bubbleId = strokeSelezionatiInBolla.keys.first;
      final idx = bolle.indexWhere((b) => b.id == bubbleId);
      if (idx >= 0) {
        final bolla = bolle[idx];
        for (final stroke in strokeSelezionatiInBolla[bubbleId]!) {
          clipboardStrokes.add(
            Stroke(
              stroke.punti
                  .map(
                    (p) => PuntoInk(p.posizione + bolla.posizione, p.pressione),
                  )
                  .toList(),
              colore: stroke.colore,
              opacita: stroke.opacita,
              spessoreBase: stroke.spessoreBase,
              evidenziatore: stroke.evidenziatore,
              filled: stroke.filled,
              tipoPenna: stroke.tipoPenna,
            ),
          );
        }
      }
      return;
    }

    for (final id in bolleSelezionate) {
      final idx = bolle.indexWhere((b) => b.id == id);
      if (idx >= 0) {
        final bolla = bolle[idx];
        clipboardBolle.add(
          Bolla(
            id: bolla.id,
            posizione: bolla.posizione,
            larghezza: bolla.larghezza,
            altezza: bolla.altezza,
            strokes: List.from(bolla.strokes),
            connessioni: List.from(
              bolla.connessioni.map(
                (c) => Connessione(c.idDestinazione, tipo: c.tipo),
              ),
            ),
            testoRiconosciuto: bolla.testoRiconosciuto,
          ),
        );
      }
    }

    clipboardStrokes.addAll(strokeSelezionati);

    for (final m in mediaSelezionati) {
      clipboardMedia.add(MediaObject.fromJson(m.toJson()));
    }

    // copy selected strokes inside bubbles
    for (final entry in strokeSelezionatiInBolla.entries) {
      final idx = bolle.indexWhere((b) => b.id == entry.key);
      if (idx >= 0) {
        for (final stroke in entry.value) {
          clipboardStrokes.add(stroke);
        }
      }
    }
  }

  void copiaBolla(Bolla bolla) {
    clipboardBolle.clear();
    clipboardStrokes.clear();
    clipboardBolle.add(
      Bolla(
        id: bolla.id,
        posizione: bolla.posizione,
        larghezza: bolla.larghezza,
        altezza: bolla.altezza,
        strokes: List.from(bolla.strokes),
        coloreSfondo: bolla.coloreSfondo,
        coloreGerarchico: bolla.coloreGerarchico,
        connessioni: List.from(
          bolla.connessioni.map(
            (c) => Connessione(c.idDestinazione, tipo: c.tipo),
          ),
        ),
        testoRiconosciuto: bolla.testoRiconosciuto,
      ),
    );
  }

  void incollaStrokesInBolla(Bolla destinazione, Offset position) {
    if (clipboardStrokes.isEmpty) return;
    double minX = double.infinity, minY = double.infinity;
    double maxX = -double.infinity, maxY = -double.infinity;
    for (final s in clipboardStrokes) {
      for (final p in s.punti) {
        if (p.posizione.dx < minX) minX = p.posizione.dx;
        if (p.posizione.dy < minY) minY = p.posizione.dy;
        if (p.posizione.dx > maxX) maxX = p.posizione.dx;
        if (p.posizione.dy > maxY) maxY = p.posizione.dy;
      }
    }
    final center = Offset((minX + maxX) / 2, (minY + maxY) / 2);
    final contentW = math.max(1.0, maxX - minX);
    final contentH = math.max(1.0, maxY - minY);
    final padding = math.max(
      6.0,
      clipboardStrokes
              .map((s) => s.spessoreBase / 2)
              .fold<double>(0.0, math.max) +
          2.0,
    );
    final scale = math.min(
      1.0,
      math.min(
        math.max(1.0, destinazione.larghezza - padding * 2) / contentW,
        math.max(1.0, destinazione.altezza - padding * 2) / contentH,
      ),
    );
    final localDesired = position - destinazione.posizione;
    final halfW = contentW * scale / 2;
    final halfH = contentH * scale / 2;
    final localCenter = Offset(
      localDesired.dx.clamp(
        padding + halfW,
        destinazione.larghezza - padding - halfW,
      ),
      localDesired.dy.clamp(
        padding + halfH,
        destinazione.altezza - padding - halfH,
      ),
    );
    final incollati = <Stroke>[];
    for (final stroke in clipboardStrokes) {
      final newPunti = stroke.punti
          .map(
            (p) => PuntoInk(
              (p.posizione - center) * scale + localCenter,
              p.pressione,
            ),
          )
          .toList();
      final nuovo = Stroke(
        newPunti,
        colore: stroke.colore,
        opacita: stroke.opacita,
        spessoreBase: stroke.spessoreBase,
        evidenziatore: stroke.evidenziatore,
        filled: stroke.filled,
        tipoPenna: stroke.tipoPenna,
      );
      destinazione.strokes.add(nuovo);
      incollati.add(nuovo);
    }
    strokeSelezionati.clear();
    bolleSelezionate.clear();
    strokeSelezionatiInBolla.clear();
    strokeSelezionatiInBolla[destinazione.id] = incollati;
  }

  void incollaMediaInBolla(
    Bolla destinazione,
    Offset position, {
    List<MediaObject>? media,
  }) {
    final sorgenti = media ?? clipboardMedia;
    if (sorgenti.isEmpty) return;
    var left = double.infinity;
    var top = double.infinity;
    var right = -double.infinity;
    var bottom = -double.infinity;
    for (final m in sorgenti) {
      left = math.min(left, m.posizione.dx);
      top = math.min(top, m.posizione.dy);
      right = math.max(right, m.posizione.dx + m.larghezza);
      bottom = math.max(bottom, m.posizione.dy + m.altezza);
    }
    final contentW = math.max(1.0, right - left);
    final contentH = math.max(1.0, bottom - top);
    const padding = 24.0;
    final scale = math.min(
      1.0,
      math.min(
        math.max(1.0, destinazione.larghezza - padding * 2) / contentW,
        math.max(1.0, destinazione.altezza - padding * 2) / contentH,
      ),
    );
    final desiredCenter = position - destinazione.posizione;
    final center = Offset(
      desiredCenter.dx.clamp(
        padding + contentW * scale / 2,
        destinazione.larghezza - padding - contentW * scale / 2,
      ),
      desiredCenter.dy.clamp(
        padding + contentH * scale / 2,
        destinazione.altezza - padding - contentH * scale / 2,
      ),
    );
    mediaSelezionati = [];
    for (var i = 0; i < sorgenti.length; i++) {
      final source = sorgenti[i];
      final json = source.toJson()..['id'] = const Uuid().v4();
      final copy = MediaObject.fromJson(json);
      copy.parentBubbleId = destinazione.id;
      copy.posizione =
          destinazione.posizione +
          center +
          Offset(
            (source.posizione.dx - left - contentW / 2) * scale,
            (source.posizione.dy - top - contentH / 2) * scale,
          );
      copy.larghezza = math.max(1.0, source.larghezza * scale);
      copy.altezza = math.max(1.0, source.altezza * scale);
      copy.fontSize = source.fontSize * scale;
      if (source.pathPoints.isNotEmpty) {
        copy.pathPoints = source.pathPoints
            .map((p) => Offset(p.dx * scale, p.dy * scale))
            .toList();
      }
      document.media.add(copy);
      mediaSelezionati.add(copy);
    }
    mediaSelezionatoId = mediaSelezionati.length == 1
        ? mediaSelezionati.first.id
        : null;
    strokeSelezionati.clear();
    bolleSelezionate.clear();
    strokeSelezionatiInBolla.clear();
  }

  void incollaBolle(Offset position) {
    if (clipboardBolle.isEmpty && clipboardMedia.isNotEmpty) {
      final incollatiMedia = <MediaObject>[];
      final basePos = clipboardMedia.first.posizione;
      for (int i = 0; i < clipboardMedia.length; i++) {
        final m = clipboardMedia[i];
        final json = m.toJson();
        json['id'] = const Uuid().v4();
        final nuovo = MediaObject.fromJson(json);
        nuovo.posizione = position + (m.posizione - basePos);
        document.media.add(nuovo);
        incollatiMedia.add(nuovo);
      }
      mediaSelezionati = incollatiMedia;
      if (incollatiMedia.length == 1) {
        mediaSelezionatoId = incollatiMedia.first.id;
      }
      bolleSelezionate.clear();
      strokeSelezionati.clear();
      strokeSelezionatiInBolla.clear();
      return;
    }

    if (clipboardBolle.isEmpty && clipboardStrokes.isNotEmpty) {
      double minX = double.infinity, minY = double.infinity;
      double maxX = -double.infinity, maxY = -double.infinity;
      for (final s in clipboardStrokes) {
        for (final p in s.punti) {
          if (p.posizione.dx < minX) minX = p.posizione.dx;
          if (p.posizione.dy < minY) minY = p.posizione.dy;
          if (p.posizione.dx > maxX) maxX = p.posizione.dx;
          if (p.posizione.dy > maxY) maxY = p.posizione.dy;
        }
      }
      final center = Offset((minX + maxX) / 2, (minY + maxY) / 2);
      final incollati = <Stroke>[];
      for (final stroke in clipboardStrokes) {
        final newPunti = stroke.punti
            .map((p) => PuntoInk(p.posizione - center + position, p.pressione))
            .toList();
        final nuovo = Stroke(
          newPunti,
          colore: stroke.colore,
          opacita: stroke.opacita,
          spessoreBase: stroke.spessoreBase,
          evidenziatore: stroke.evidenziatore,
          filled: stroke.filled,
          tipoPenna: stroke.tipoPenna,
        );
        strokeGlobali.add(nuovo);
        incollati.add(nuovo);
      }
      bolleSelezionate.clear();
      strokeSelezionatiInBolla.clear();
      strokeSelezionati = incollati;
      return;
    }

    if (clipboardBolle.isEmpty) return;

    final idMap = <String, String>{};
    for (final bolla in clipboardBolle) {
      idMap[bolla.id] = const Uuid().v4();
    }

    final nuoveBolleIds = <String>{};
    Offset centerAccum = Offset.zero;
    for (final bolla in clipboardBolle) {
      final newId = idMap[bolla.id]!;
      nuoveBolleIds.add(newId);
      final nuova = Bolla(
        id: newId,
        posizione:
            position + (bolla.posizione - clipboardBolle.first.posizione),
        larghezza: bolla.larghezza,
        altezza: bolla.altezza,
        strokes: bolla.strokes
            .map(
              (s) => Stroke(
                s.punti.map((p) => PuntoInk(p.posizione, p.pressione)).toList(),
                colore: s.colore,
                opacita: s.opacita,
                spessoreBase: s.spessoreBase,
                evidenziatore: s.evidenziatore,
                filled: s.filled,
                tipoPenna: s.tipoPenna,
              ),
            )
            .toList(),
        connessioni: bolla.connessioni
            .where((c) => idMap.containsKey(c.idDestinazione))
            .map((c) => Connessione(idMap[c.idDestinazione]!, tipo: c.tipo))
            .toList(),
        testoRiconosciuto: bolla.testoRiconosciuto,
      );
      bolle.add(nuova);
      centerAccum += nuova.centro;
    }

    final incollatiGlobali = <Stroke>[];
    for (final stroke in clipboardStrokes) {
      final offset = position - clipboardBolle.first.posizione;
      final newPunti = stroke.punti
          .map((p) => PuntoInk(p.posizione + offset, p.pressione))
          .toList();
      final nuovo = Stroke(
        newPunti,
        colore: stroke.colore,
        opacita: stroke.opacita,
        spessoreBase: stroke.spessoreBase,
        evidenziatore: stroke.evidenziatore,
        filled: stroke.filled,
        tipoPenna: stroke.tipoPenna,
      );
      strokeGlobali.add(nuovo);
      incollatiGlobali.add(nuovo);
    }

    bolleSelezionate = nuoveBolleIds;
    strokeSelezionati = incollatiGlobali;
    strokeSelezionatiInBolla.clear();
    mediaSelezionati.clear();
    if (nuoveBolleIds.isNotEmpty) {
      lassoMenuPos = centerAccum / nuoveBolleIds.length.toDouble();
      lassoMenuAperto = true;
    }
  }
}
