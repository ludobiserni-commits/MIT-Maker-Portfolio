import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'dart:ui' as ui;
import '../canvas/arrow_router.dart';
import '../canvas/bubble_animator.dart';
import '../canvas/canvas_state.dart';
import '../canvas/selezione.dart';
import '../models/canvas_tool.dart';
import '../models/note_document.dart';
import '../models/stroke.dart';
import '../models/media_object.dart';

part 'parti/sfondo.dart';
part 'parti/media.dart';
part 'parti/frecce.dart';
part 'parti/bolle.dart';
part 'parti/tratti.dart';
part 'parti/selezione_lasso.dart';

class LiveStrokePainter extends CustomPainter {
  final CanvasState state;
  final BubbleAnimator animator;

  LiveStrokePainter({
    required this.state,
    required this.animator,
    required Listenable repaint,
  }) : super(repaint: repaint);

  @override
  void paint(Canvas canvas, Size size) {
    if (state.strumentoAttivo == Strumento.gomma ||
        state.strumentoAttivo == Strumento.gommaEvidenziatore) {
      return;
    }
    final punti = state.strokeCorrente;
    if (punti.length < 2) return;

    final isEvidenziatore = state.strumentoAttivo == Strumento.evidenziatore;
    final colore = isEvidenziatore
        ? state.coloreEvidenziatore
        : state.coloreCorrente;
    final opacita = isEvidenziatore
        ? state.opacitaEvidenziatore
        : (state.tipoPenna == TipoPenna.pennarello
              ? state.opacitaPennarello
              : 1.0);
    final spessore = isEvidenziatore
        ? state.spessoreEvidenziatore
        : state.spessorePenna;
    final tipoPenna = isEvidenziatore ? TipoPenna.pennarello : state.tipoPenna;

    final bolla = state.bollaAttiva;
    if (bolla != null) {
      final v = animator.states[bolla.id];
      final w = v?.larghezza ?? bolla.larghezza;
      final h = v?.altezza ?? bolla.altezza;
      final r = v?.raggioBordo ?? state.stileBolla.raggioBordo;
      final area = Rect.fromLTWH(bolla.posizione.dx, bolla.posizione.dy, w, h);
      canvas.save();
      canvas.clipRRect(RRect.fromRectAndRadius(area, Radius.circular(r)));
      canvas.translate(bolla.posizione.dx, bolla.posizione.dy);
      CanvasPainter.drawStrokePoints(
        canvas,
        punti,
        colore: colore,
        opacita: opacita,
        spessoreBase: spessore,
        sensibilitaPressione: state.sensibilitaPressione,
        densitaMatita: state.densitaMatita,
        tipoPenna: tipoPenna,
      );
      canvas.restore();
    } else {
      CanvasPainter.drawStrokePoints(
        canvas,
        punti,
        colore: colore,
        opacita: opacita,
        spessoreBase: spessore,
        sensibilitaPressione: state.sensibilitaPressione,
        densitaMatita: state.densitaMatita,
        tipoPenna: tipoPenna,
      );
    }
  }

  @override
  bool shouldRepaint(covariant LiveStrokePainter oldDelegate) =>
      oldDelegate.state != state || oldDelegate.animator != animator;
}

class CanvasPainter extends CustomPainter {
  final NoteDocument document;
  final Size canvasSize;
  final List<Stroke> strokeGlobali;
  final List<PuntoInk> strokeCorrente;
  final Bolla? bollaAttiva;
  final Bolla? bollaSelezionata;
  final List<Bolla> bolle;
  final StileBolla stileBolla;
  final Bolla? bollaInCreazione;
  final Bolla? bollaSorgenteConnessione;
  final int? spilloSorgenteConnessioneIndex;
  final int? spilloPartenzaNuovaBollaIndex;
  final Strumento strumentoAttivo;
  final LatoBolla? latoNuovaBolla;
  final Map<String, BubbleVisualState> bubbleVisuals;
  final Map<String, ui.Image> cachedImages;
  final Map<int, ui.Image> cachedPdfPages;
  final Color colorCorrente;
  final double opacitaCorrente;
  final double spessoreCorrente;
  final TipoPenna tipoPennaCorrente;
  final double sensibilitaPressione;
  final double densitaMatita;
  final Offset? gommaPosizione;
  final double raggioGomma;
  final bool mostraGomma;
  final bool formatoFinito;
  final List<Offset> lassoPercorso;
  final bool lassoAttivo;
  final Set<String> bolleSelezionate;
  final List<Stroke> strokeSelezionati;
  final Map<String, List<Stroke>> strokeSelezionatiInBolla;
  final List<MediaObject> mediaSelezionati;
  final bool lassoProntoAlDrag;
  final Offset? lassoMenuPos;
  final bool lassoMenuAperto;
  final Bolla? bollaMenuContesto;
  final String? bollaAncoraId;
  final Offset? bollaAncoraPos;
  final String? mediaSelezionatoId;
  final int profonditaVisibile;
  final bool mostraCorone;
  final bool mostraAncore;
  final double intensitaGradienteGerarchico;
  final PacchettoGrafico tema;
  final Matrix4 transform;
  final Size viewportSize;
  final Brightness themeBrightness;
  final Rect? testoCreazionePreview;
  final String? mediaInModificaTestoId;
  final String? testoSelezioneMediaId;
  final int? testoSelezioneStart;
  final int? testoSelezioneEnd;
  final bool modalitaStudio;
  final bool includeRecognizedText;
  final bool renderForExport;
  final StudioColorMode modalitaColorazioneStudio;
  final int studioColorSeed;
  final String? excludedBubbleId;
  final String? excludedMediaId;
  final String? isolatedMediaId;
  final Rect Function()? isolatedMediaRectProvider;
  final Offset? righelloPuntoA;
  final Offset? righelloPuntoB;
  final Offset? laserStudioPosizione;
  final List<List<({Offset pos, int ts})>> laserStudioScia;

  CanvasPainter({
    required this.document,
    required this.canvasSize,
    required this.strokeGlobali,
    required this.strokeCorrente,
    required this.bollaAttiva,
    this.bollaSelezionata,
    required this.bolle,
    required this.stileBolla,
    this.bollaInCreazione,
    this.bollaSorgenteConnessione,
    this.spilloSorgenteConnessioneIndex,
    this.spilloPartenzaNuovaBollaIndex,
    this.strumentoAttivo = Strumento.penna,
    this.latoNuovaBolla,
    this.bubbleVisuals = const {},
    this.cachedImages = const {},
    this.cachedPdfPages = const {},
    this.colorCorrente = Colors.black,
    this.opacitaCorrente = 1.0,
    this.spessoreCorrente = 2.0,
    this.tipoPennaCorrente = TipoPenna.biro,
    this.sensibilitaPressione = 1.5,
    this.densitaMatita = 1.0,
    this.gommaPosizione,
    this.raggioGomma = 20.0,
    this.mostraGomma = false,
    this.formatoFinito = false,
    this.lassoPercorso = const [],
    this.lassoAttivo = false,
    this.bolleSelezionate = const {},
    this.strokeSelezionati = const [],
    this.strokeSelezionatiInBolla = const {},
    this.mediaSelezionati = const [],
    this.lassoProntoAlDrag = false,
    this.lassoMenuPos,
    this.lassoMenuAperto = false,
    this.bollaMenuContesto,
    this.bollaAncoraId,
    this.bollaAncoraPos,
    this.mediaSelezionatoId,
    this.profonditaVisibile = 99,
    this.mostraCorone = false,
    this.mostraAncore = false,
    this.intensitaGradienteGerarchico = 0.45,
    this.tema = PacchettoGrafico.defaultTema,
    required this.transform,
    required this.viewportSize,
    this.themeBrightness = Brightness.light,
    this.testoCreazionePreview,
    this.mediaInModificaTestoId,
    this.testoSelezioneMediaId,
    this.testoSelezioneStart,
    this.testoSelezioneEnd,
    this.modalitaStudio = false,
    this.includeRecognizedText = true,
    this.renderForExport = false,
    this.modalitaColorazioneStudio = StudioColorMode.none,
    this.studioColorSeed = 0,
    this.excludedBubbleId,
    this.excludedMediaId,
    this.isolatedMediaId,
    this.isolatedMediaRectProvider,
    this.righelloPuntoA,
    this.righelloPuntoB,
    this.laserStudioPosizione,
    this.laserStudioScia = const [],
    super.repaint,
  });

  static const _coloreSposta = Color(0xFF4CAF50);
  static const _coloreRidimensiona = Color(0xFFFF9800);
  static const _coloreBordoNuova = Color(0xFF9C27B0);

  Color get _coloreSfondoAttuale {
    if (document.coloreSfondoCustom != null) {
      return document.coloreSfondoCustom!;
    }
    return document.colorePagina.colore;
  }

  Color _getLuminanceContrast(Color fallback) {
    final bgLuminance = _coloreSfondoAttuale.computeLuminance();
    if (bgLuminance < 0.5 && fallback == Colors.black) {
      return Colors.white;
    } else if (bgLuminance >= 0.5 && fallback == Colors.white) {
      return Colors.black;
    }
    return fallback;
  }

  Map<String, int>? _profonditaCache;
  Map<String, Color>? _coloriStudioCache;
  Map<String, List<MediaObject>>? _mediaByBubbleCache;
  bool _mediaCacheBuilt = false;
  List<MediaObject> _mediaAssociati(String bubbleId) {
    final grouped = _mediaByBubbleCache ??= {};
    if (!_mediaCacheBuilt) {
      for (final media in document.media) {
        final parentId = media.parentBubbleId;
        if (parentId != null) {
          grouped.putIfAbsent(parentId, () => []).add(media);
        }
      }
      _mediaCacheBuilt = true;
    }
    return grouped[bubbleId] ?? const [];
  }

  void _calcolaTutteProfondita() {
    if (_profonditaCache != null) return;
    _profonditaCache = {};
    final map = {for (final b in bolle) b.id: b};
    final targetIds = <String>{
      for (final b in bolle)
        for (final c in b.connessioni) c.idDestinazione,
    };
    final roots = bolle.where((b) => !targetIds.contains(b.id)).toList();
    if (roots.isEmpty && bolle.isNotEmpty) roots.add(bolle.first);

    final queue = <(Bolla, int)>[];
    for (final r in roots) {
      queue.add((r, 0));
      _profonditaCache![r.id] = 0;
    }
    var queueIndex = 0;
    while (queueIndex < queue.length) {
      final (curr, depth) = queue[queueIndex++];
      for (final c in curr.connessioni) {
        final child = map[c.idDestinazione];
        if (child != null && !_profonditaCache!.containsKey(child.id)) {
          _profonditaCache![child.id] = depth + 1;
          queue.add((child, depth + 1));
        }
      }
    }
  }

  int _profonditaBolla(Bolla target) {
    _calcolaTutteProfondita();
    return _profonditaCache![target.id] ?? 0;
  }

  Color? _coloreStudioBolla(Bolla bubble) {
    if (!modalitaStudio || modalitaColorazioneStudio == StudioColorMode.none) {
      return null;
    }
    _coloriStudioCache ??= CanvasState.computeStudioBubbleColors(
      bolle,
      modalitaColorazioneStudio,
      studioColorSeed,
    );
    return _coloriStudioCache![bubble.id];
  }

  void _disegnaMediaAssociatiBolla(Canvas canvas, Bolla bubble) {
    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          bubble.posizione.dx,
          bubble.posizione.dy,
          bubble.larghezza,
          bubble.altezza,
        ),
        Radius.circular(stileBolla.raggioBordo),
      ),
    );
    final attachedMedia = _mediaAssociati(bubble.id);
    final orderedMedia = [
      ...attachedMedia.where((media) => media.kind == MediaObjectKind.image),
      ...attachedMedia.where((media) => media.kind != MediaObjectKind.image),
    ];
    for (final media in orderedMedia) {
      if (media.id == excludedMediaId) continue;
      canvas.save();
      if (media.rotationRadians != 0.0) {
        final center = Offset(
          media.posizione.dx + media.larghezza / 2,
          media.posizione.dy + media.altezza / 2,
        );
        canvas.translate(center.dx, center.dy);
        canvas.rotate(media.rotationRadians);
        canvas.translate(-center.dx, -center.dy);
      }
      if (media.kind == MediaObjectKind.image) {
        final image = cachedImages[media.imagePath];
        if (image == null) {
          canvas.restore();
          continue;
        }
        final destination = Rect.fromLTWH(
          media.posizione.dx,
          media.posizione.dy,
          media.larghezza,
          media.altezza,
        );
        canvas.drawImageRect(
          image,
          media.cropRect ??
              Rect.fromLTWH(
                0,
                0,
                image.width.toDouble(),
                image.height.toDouble(),
              ),
          destination,
          Paint()..filterQuality = FilterQuality.high,
        );
      } else {
        _disegnaFormaMedia(canvas, media);
      }
      canvas.restore();
    }
    canvas.restore();
  }

  void _disegnaStrokeBolla(Canvas canvas, Bolla bubble, BubbleVisualState v) {
    _disegnaListaStrokesConGomma(
      canvas,
      bubble.strokes,
      layerBounds: Rect.fromLTWH(0, 0, v.larghezza, v.altezza),
    );
  }

  void _disegnaStrokeBollaSopraMedia(
    Canvas canvas,
    Bolla bubble,
    BubbleVisualState visual,
  ) {
    final bounds = Rect.fromLTWH(
      bubble.posizione.dx,
      bubble.posizione.dy,
      visual.larghezza,
      visual.altezza,
    );
    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(bounds, Radius.circular(visual.raggioBordo)),
    );
    canvas.translate(bubble.posizione.dx, bubble.posizione.dy);
    _disegnaStrokeBolla(canvas, bubble, visual);
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (isolatedMediaId != null) {
      _paintIsolatedMedia(canvas, isolatedMediaId!);
      return;
    }
    if (formatoFinito) {
      final baseSize = document.pageSize;
      final gap = NoteDocument.gapPagine;
      final activePage =
          document.paginaAttiva ??
          document.pagine.firstOrNull ??
          const Offset(0, 0);
      for (final p in document.pagine) {
        final rect = Rect.fromLTWH(
          p.dx * (baseSize.width + gap),
          p.dy * (baseSize.height + gap),
          baseSize.width,
          baseSize.height,
        );
        canvas.drawRect(rect, Paint()..color = _coloreSfondoAttuale);
        if (p != activePage && !renderForExport) {
          canvas.drawRect(
            rect,
            Paint()..color = Colors.black.withValues(alpha: 0.05),
          );
        }
        if (!renderForExport) {
          canvas.drawRect(
            rect,
            Paint()
              ..color = p == activePage
                  ? Colors.grey.shade400
                  : Colors.grey.withValues(alpha: 0.25)
              ..style = PaintingStyle.stroke
              ..strokeWidth = p == activePage ? 1.5 : 1.0,
          );
        }

        if (p != document.pagine.first && !renderForExport) {
          final iconRect = Rect.fromLTWH(rect.right - 36, rect.top + 8, 28, 28);
          canvas.drawCircle(
            iconRect.center,
            14,
            Paint()..color = Colors.white.withValues(alpha: 0.7),
          );
          final iconPainter = TextPainter(
            text: TextSpan(
              text: String.fromCharCode(Icons.more_vert.codePoint),
              style: TextStyle(
                fontFamily: Icons.more_vert.fontFamily,
                package: Icons.more_vert.fontPackage,
                fontSize: 18,
                color: Colors.black54,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          iconPainter.paint(
            canvas,
            iconRect.center -
                Offset(iconPainter.width / 2, iconPainter.height / 2),
          );
        }
      }
    }

    _disegnaSfondiMedia(canvas, includeObjects: false);

    if (formatoFinito || renderForExport) {
      _disegnaGriglia(canvas, viewportSize);
    }
    _disegnaSfondiMedia(canvas, includeBackgrounds: false);

    if (formatoFinito) {
      canvas.save();
      final clipPath = Path();
      final baseSize = document.pageSize;
      final gap = NoteDocument.gapPagine;
      for (final p in document.pagine) {
        clipPath.addRect(
          Rect.fromLTWH(
            p.dx * (baseSize.width + gap),
            p.dy * (baseSize.height + gap),
            baseSize.width,
            baseSize.height,
          ),
        );
      }
      canvas.clipPath(clipPath);
    }

    _disegnaListaStrokesConGomma(canvas, strokeGlobali);

    if (strokeCorrente.length >= 2 && bollaAttiva == null) {
      _disegnaTratti(
        canvas,
        strokeCorrente,
        colore: colorCorrente,
        opacita: opacitaCorrente,
        spessoreBase: spessoreCorrente,
        sensibilitaPressione: sensibilitaPressione,
        tipoPenna: tipoPennaCorrente,
      );
    }

    for (final bolla in bolle) {
      if (bolla.id == excludedBubbleId) continue;
      final depth = _profonditaBolla(bolla);
      if (depth > profonditaVisibile && !bolla.sempreVisibile) continue;
      _disegnaBollaRender(
        canvas,
        bolla,
        coloreSfondoOverride: _coloreStudioBolla(bolla),
      );
      _disegnaMediaAssociatiBolla(canvas, bolla);
      _disegnaStrokeBollaSopraMedia(canvas, bolla, _visual(bolla));
    }
    _disegnaConnessioni(canvas, excludedBubbleId: excludedBubbleId);
    if (bollaInCreazione != null) {
      final sorgente =
          bollaSorgenteConnessione ?? _bollaVicinaA(bollaInCreazione!.centro);
      if (sorgente != null) {
        final lp =
            latoNuovaBolla ?? sorgente.latoVerso(bollaInCreazione!.centro);
        final la = bollaInCreazione!.latoVerso(sorgente.centro);
        final origine = sorgente.puntoConnessione(
          lp,
          spilloIndex: spilloPartenzaNuovaBollaIndex,
        );
        _disegnaFreccia(
          canvas,
          origine,
          bollaInCreazione!.centro,
          latoPartenza: lp,
          latoArrivo: la,
          colore: _coloreBordoNuova.withValues(alpha: 0.65),
        );
      }
      _disegnaBollaRender(canvas, bollaInCreazione!, fantasma: true);
    }
    _disegnaRighello(canvas);
    _disegnaSelezioneMedia(canvas);
    _disegnaAnteprimaCreazioneTesto(canvas);

    if (strokeCorrente.length >= 2 && bollaAttiva != null) {
      _disegnaDentroBolla(
        canvas,
        bollaAttiva!,
        strokeCorrente,
        colore: colorCorrente,
        opacita: opacitaCorrente,
        spessoreBase: spessoreCorrente,
        tipoPenna: tipoPennaCorrente,
      );
    }

    if (mostraGomma && gommaPosizione != null) {
      _disegnaAnteprimaGomma(canvas, gommaPosizione!, raggioGomma);
    }
    if (modalitaStudio && laserStudioScia.isNotEmpty) {
      final now = DateTime.now().millisecondsSinceEpoch;
      for (final seg in laserStudioScia) {
        if (seg.length < 2) continue;
        for (var i = 1; i < seg.length; i++) {
          final a = seg[i - 1];
          final b = seg[i];
          final age = now - b.ts;
          double fade;
          if (age <= CanvasState.laserHoldMs) {
            fade = 1.0;
          } else {
            fade =
                1.0 -
                ((age - CanvasState.laserHoldMs) / CanvasState.laserFadeMs);
          }
          if (fade <= 0.0) continue;
          fade = fade.clamp(0.0, 1.0);
          canvas.drawLine(
            a.pos,
            b.pos,
            Paint()
              ..color = const Color(0xFFFF2436).withValues(alpha: 0.34 * fade)
              ..strokeWidth = 14.0
              ..strokeCap = StrokeCap.round
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
          );
          canvas.drawLine(
            a.pos,
            b.pos,
            Paint()
              ..color = const Color(0xFFFF1744).withValues(alpha: 0.85 * fade)
              ..strokeWidth = 5.0
              ..strokeCap = StrokeCap.round,
          );
        }
      }
    }
    if (modalitaStudio && laserStudioPosizione != null) {
      final pos = laserStudioPosizione!;
      canvas.drawCircle(
        pos,
        22,
        Paint()
          ..color = const Color(0xFFFF2436).withValues(alpha: 0.36)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
      canvas.drawCircle(
        pos,
        13,
        Paint()..color = const Color(0xFFFF2436).withValues(alpha: 0.52),
      );
      canvas.drawCircle(pos, 6.5, Paint()..color = const Color(0xFFFF1744));
      canvas.drawCircle(
        pos,
        2.8,
        Paint()..color = Colors.white.withValues(alpha: 0.88),
      );
    }
    if (lassoPercorso.length >= 2) {
      _disegnaLasso(canvas);
    }
    for (final bolla in bolle) {
      if (bolla.id == excludedBubbleId) continue;
      if (bolleSelezionate.contains(bolla.id) && !modalitaStudio) {
        _disegnaSelezioneBolla(canvas, bolla);
      }
    }
    for (final stroke in strokeSelezionati) {
      _disegnaSelezioneStroke(canvas, stroke);
    }
    for (final entry in strokeSelezionatiInBolla.entries) {
      final idx = bolle.indexWhere((b) => b.id == entry.key);
      if (idx >= 0) {
        final b = bolle[idx];
        for (final stroke in entry.value) {
          _disegnaSelezioneStrokeInBolla(canvas, b, stroke);
        }
      }
    }
    for (final m in mediaSelezionati) {
      final parent = m.parentBubbleId == null
          ? null
          : bolle.where((b) => b.id == m.parentBubbleId).firstOrNull;
      if (parent != null) {
        canvas.save();
        canvas.clipRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              parent.posizione.dx,
              parent.posizione.dy,
              parent.larghezza,
              parent.altezza,
            ),
            Radius.circular(stileBolla.raggioBordo),
          ),
        );
      }
      final area = Rect.fromLTWH(
        m.posizione.dx - 4,
        m.posizione.dy - 4,
        m.larghezza + 8,
        m.altezza + 8,
      );
      final rrect = RRect.fromRectAndRadius(area, const Radius.circular(10));
      const tealGlow = Color(0xFF00C7BE);
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = tealGlow.withValues(alpha: lassoProntoAlDrag ? 0.60 : 0.45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = lassoProntoAlDrag ? 12.0 : 9.0
          ..maskFilter = MaskFilter.blur(
            BlurStyle.normal,
            lassoProntoAlDrag ? 14.0 : 10.0,
          ),
      );
      if (parent != null) canvas.restore();
    }
    if (bolleSelezionate.isNotEmpty ||
        strokeSelezionati.isNotEmpty ||
        strokeSelezionatiInBolla.isNotEmpty ||
        mediaSelezionati.isNotEmpty) {
      final selBounds = ingombroSelezione(
        bolle,
        bolleSelezionate,
        strokeSelezionati,
        strokeSelezionatiInBolla,
        mediaSelezionati,
      );
      if (selBounds != null) {
        final zoom = transform.getMaxScaleOnAxis().clamp(0.05, 50.0);
        final invScale = 1.0 / zoom;
        final padded = selBounds.inflate(12.0 * invScale);
        const teal = Color(0xFF00C7BE);
        canvas.drawRRect(
          RRect.fromRectAndRadius(padded, Radius.circular(10.0 * invScale)),
          Paint()
            ..color = teal.withValues(alpha: 0.55)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6 * invScale,
        );
        final handleCenter = padded.bottomRight;
        final r = 22.0 * invScale;
        canvas.drawCircle(handleCenter, r, Paint()..color = teal);
        canvas.drawCircle(
          handleCenter,
          r,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0 * invScale,
        );
        final d = r * 0.42;
        canvas.drawLine(
          handleCenter + Offset(-d, -d),
          handleCenter + Offset(d, d),
          Paint()
            ..color = Colors.white
            ..strokeWidth = 1.8 * invScale
            ..strokeCap = StrokeCap.round,
        );

        final selectedMedia = document.media
            .where((m) => mediaSelezionati.contains(m))
            .toList();
        final canRotate =
            bolleSelezionate.isEmpty &&
            (strokeSelezionati.isNotEmpty ||
                strokeSelezionatiInBolla.isNotEmpty ||
                selectedMedia.isNotEmpty);
        if (canRotate) {
          final rotateCenter = Offset(
            padded.center.dx,
            padded.top - 30.0 * invScale,
          );
          canvas.drawLine(
            Offset(padded.center.dx, padded.top),
            rotateCenter,
            Paint()
              ..color = teal.withValues(alpha: 0.75)
              ..strokeWidth = 1.7 * invScale,
          );
          canvas.drawCircle(rotateCenter, r, Paint()..color = teal);
          canvas.drawCircle(
            rotateCenter,
            r,
            Paint()
              ..color = Colors.white
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.0 * invScale,
          );
          canvas.drawArc(
            Rect.fromCircle(center: rotateCenter, radius: r * 0.53),
            -math.pi * 0.75,
            math.pi * 1.45,
            false,
            Paint()
              ..color = Colors.white
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.8 * invScale
              ..strokeCap = StrokeCap.round,
          );
        }
      }
    }
    for (final bolla in bolle) {
      if (mostraCorone && bolla.hasCrown) {
        _disegnaCorona(canvas, bolla);
      }
    }

    if (formatoFinito) {
      canvas.restore();
    }
  }

  BubbleVisualState _visual(Bolla bolla) =>
      bubbleVisuals[bolla.id] ??
      BubbleVisualState.fromBolla(bolla, raggio: stileBolla.raggioBordo);

  static void drawStrokePoints(
    Canvas canvas,
    List<PuntoInk> puntiRaw, {
    Color colore = Colors.black,
    double opacita = 1.0,
    double spessoreBase = 2.0,
    double sensibilitaPressione = 1.5,
    double densitaMatita = 1.0,
    bool filled = false,
    TipoPenna tipoPenna = TipoPenna.biro,
  }) {
    if (puntiRaw.length < 2) return;

    if (filled) {
      final fillPath = Path();
      fillPath.moveTo(puntiRaw[0].posizione.dx, puntiRaw[0].posizione.dy);
      for (int i = 1; i < puntiRaw.length; i++) {
        fillPath.lineTo(puntiRaw[i].posizione.dx, puntiRaw[i].posizione.dy);
      }
      fillPath.close();
      canvas.drawPath(
        fillPath,
        Paint()
          ..color = colore.withValues(alpha: opacita)
          ..style = PaintingStyle.fill,
      );
      return;
    }

    final path = Path();
    path.moveTo(puntiRaw[0].posizione.dx, puntiRaw[0].posizione.dy);

    for (int i = 0; i < puntiRaw.length - 1; i++) {
      final p0 = puntiRaw[i == 0 ? 0 : i - 1].posizione;
      final p1 = puntiRaw[i].posizione;
      final p2 = puntiRaw[i + 1].posizione;
      final p3 = puntiRaw[i + 2 < puntiRaw.length ? i + 2 : i + 1].posizione;

      final (cp1, cp2) = _safeCatmullRomControls(p0, p1, p2, p3);
      path.cubicTo(cp1.dx, cp1.dy, cp2.dx, cp2.dy, p2.dx, p2.dy);
    }

    switch (tipoPenna) {
      case TipoPenna.biro:
        final spessore = spessoreBase.clamp(0.4, 80.0);
        canvas.drawPath(
          path,
          Paint()
            ..color = colore.withValues(alpha: opacita)
            ..strokeWidth = spessore
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..style = PaintingStyle.stroke,
        );

      case TipoPenna.pennarello:
        final spessore = (spessoreBase * 1.6).clamp(1.6, 80.0);
        canvas.drawPath(
          path,
          Paint()
            ..color = colore.withValues(alpha: opacita.clamp(0.05, 1.0))
            ..strokeWidth = spessore
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..style = PaintingStyle.stroke,
        );

      case TipoPenna.matita:
        final spessore = spessoreBase.clamp(0.8, 80.0);
        const spacing = 2.0;
        final spread = spessore * 0.85;
        final baseCount = (spessore * 1.1 * densitaMatita)
            .clamp(1.0, 24.0)
            .round();
        final dotPaint = Paint()
          ..strokeWidth = (spessore * 0.09).clamp(0.45, 0.95)
          ..strokeCap = StrokeCap.round;

        // gruppi di opacità per modulazione pressione senza troppe drawCalls
        final lightPts = <Offset>[];
        final midPts = <Offset>[];
        final darkPts = <Offset>[];

        for (int i = 0; i < puntiRaw.length - 1; i++) {
          final a = puntiRaw[i].posizione;
          final b = puntiRaw[i + 1].posizione;
          final pa = puntiRaw[i].pressione;
          final pb = puntiRaw[i + 1].pressione;
          final segLen = (b - a).distance;
          final steps = math.max(1, (segLen / spacing).ceil());
          for (int step = 0; step < steps; step++) {
            final t = step / steps;
            final cx = a.dx + (b.dx - a.dx) * t;
            final cy = a.dy + (b.dy - a.dy) * t;
            final p = (pa + (pb - pa) * t).clamp(0.05, 1.0);
            final pMod = (0.4 + p * (0.4 + sensibilitaPressione * 0.35)).clamp(
              0.2,
              2.0,
            );
            final bucket = pMod < 0.75
                ? lightPts
                : (pMod < 1.15 ? midPts : darkPts);
            for (int g = 0; g < baseCount; g++) {
              final s = g * 19.7 + step * 3.1 + i * 7.3;
              final r1 =
                  ((math.sin(cx * 12.9898 + cy * 78.233 + s) * 43758.5453) %
                      1.0) -
                  0.5;
              final r2 =
                  ((math.cos(cx * 39.3468 + cy * 11.135 + s) * 24634.6345) %
                      1.0) -
                  0.5;
              bucket.add(Offset(cx + r1 * spread, cy + r2 * spread));
            }
          }
        }
        if (lightPts.isNotEmpty) {
          dotPaint.color = colore.withValues(
            alpha: (opacita * 0.22).clamp(0.04, 0.5),
          );
          canvas.drawPoints(ui.PointMode.points, lightPts, dotPaint);
        }
        if (midPts.isNotEmpty) {
          dotPaint.color = colore.withValues(
            alpha: (opacita * 0.42).clamp(0.06, 0.75),
          );
          canvas.drawPoints(ui.PointMode.points, midPts, dotPaint);
        }
        if (darkPts.isNotEmpty) {
          dotPaint.color = colore.withValues(
            alpha: (opacita * 0.68).clamp(0.10, 0.92),
          );
          canvas.drawPoints(ui.PointMode.points, darkPts, dotPaint);
        }

      case TipoPenna.stilografica:
        final n = puntiRaw.length;
        if (n < 2) break;

        final rawWidths = List<double>.filled(n, spessoreBase);
        final normals = List<Offset>.filled(n, const Offset(0, 1));
        for (int i = 0; i < n; i++) {
          final prev = puntiRaw[i > 0 ? i - 1 : i].posizione;
          final next = puntiRaw[i < n - 1 ? i + 1 : i].posizione;
          final tangent = next - prev;
          final len = tangent.distance;
          if (len > 0.001) {
            final tx = tangent.dx / len;
            final ty = tangent.dy / len;
            normals[i] = Offset(-ty, tx);
            final angle = math.atan2(ty, tx);
            final nibFactor = math.sin(angle - math.pi / 4).abs();
            final angleFactor = 0.45 + 0.95 * nibFactor;
            final pFactor =
                (1.0 +
                        (puntiRaw[i].pressione - 0.5) *
                            (sensibilitaPressione * 0.75))
                    .clamp(0.6, 1.7);
            rawWidths[i] = (spessoreBase * angleFactor * pFactor).clamp(
              0.4,
              80.0,
            );
          } else if (i > 0) {
            normals[i] = normals[i - 1];
            rawWidths[i] = rawWidths[i - 1];
          }
        }
        final ribbon = _smoothedRibbon(puntiRaw, rawWidths, normals);

        canvas.drawPath(
          ribbon,
          Paint()
            ..color = colore.withValues(alpha: opacita)
            ..style = PaintingStyle.fill
            ..isAntiAlias = true,
        );

      case TipoPenna.pennello:
        final n = puntiRaw.length;
        if (n < 2) break;

        final rawWidths = List<double>.filled(n, spessoreBase);
        final normals = List<Offset>.filled(n, const Offset(0, 1));
        for (int i = 0; i < n; i++) {
          final prev = puntiRaw[i > 0 ? i - 1 : i].posizione;
          final next = puntiRaw[i < n - 1 ? i + 1 : i].posizione;
          final tangent = next - prev;
          final len = tangent.distance;
          if (len > 0.001) {
            normals[i] = Offset(-tangent.dy / len, tangent.dx / len);
          } else if (i > 0) {
            normals[i] = normals[i - 1];
          }
          final velFactor = (1.15 - (len / 55.0) * 0.35).clamp(0.7, 1.15);
          final pFactor =
              (1.0 +
                      (puntiRaw[i].pressione - 0.5) *
                          (sensibilitaPressione * 1.35))
                  .clamp(0.35, 2.4);
          rawWidths[i] = (spessoreBase * 1.3 * velFactor * pFactor).clamp(
            0.35,
            80.0,
          );
        }
        final brushRibbon = _smoothedRibbon(puntiRaw, rawWidths, normals);

        canvas.drawPath(
          brushRibbon,
          Paint()
            ..color = colore.withValues(alpha: opacita)
            ..style = PaintingStyle.fill
            ..isAntiAlias = true,
        );

      case TipoPenna.tratteggiata:
        final spessore = spessoreBase.clamp(0.5, 80.0);
        final dashLen = math.max(6.0, spessore * 2.6);
        final gapLen = math.max(4.0, spessore * 1.6);
        final dashedPath = Path();
        for (final metric in path.computeMetrics()) {
          double dist = 0.0;
          while (dist < metric.length) {
            final end = math.min(dist + dashLen, metric.length);
            dashedPath.addPath(metric.extractPath(dist, end), Offset.zero);
            dist += dashLen + gapLen;
          }
        }
        canvas.drawPath(
          dashedPath,
          Paint()
            ..color = colore.withValues(alpha: opacita)
            ..strokeWidth = spessore
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..style = PaintingStyle.stroke,
        );
    }
  }

  static (Offset, Offset) _safeCatmullRomControls(
    Offset p0,
    Offset p1,
    Offset p2,
    Offset p3,
  ) {
    final seg = p2 - p1;
    final segLen = seg.distance;
    if (segLen < 1e-4) return (p1, p2);

    const double kFactor = 1.0 / 6.0;
    final maxHandle = segLen * 0.42;

    Offset t1 = (p2 - p0) * kFactor;
    final prevSeg = p1 - p0;
    if (prevSeg.distance > 1e-4) {
      final cos1 =
          (prevSeg.dx * seg.dx + prevSeg.dy * seg.dy) /
          (prevSeg.distance * segLen);
      if (cos1 < 0.30) {
        t1 = seg * 0.20;
      }
    }
    if (t1.distance > maxHandle) {
      t1 = t1 * (maxHandle / t1.distance);
    }

    Offset t2 = (p3 - p1) * kFactor;
    final nextSeg = p3 - p2;
    if (nextSeg.distance > 1e-4) {
      final cos2 =
          (seg.dx * nextSeg.dx + seg.dy * nextSeg.dy) /
          (segLen * nextSeg.distance);
      if (cos2 < 0.30) {
        t2 = seg * 0.20;
      }
    }
    if (t2.distance > maxHandle) {
      t2 = t2 * (maxHandle / t2.distance);
    }

    return (p1 + t1, p2 - t2);
  }

  Bolla? _bollaVicinaA(Offset punto) {
    Bolla? migliore;
    double distMin = double.infinity;
    for (final b in bolle) {
      final d = (b.centro - punto).distance;
      if (d < distMin) {
        distMin = d;
        migliore = b;
      }
    }
    return migliore;
  }

  @override
  bool shouldRepaint(covariant CanvasPainter old) => true;
}

Path _smoothedRibbon(
  List<PuntoInk> puntiRaw,
  List<double> rawWidths,
  List<Offset> normals,
) {
  final n = puntiRaw.length;
  final widths = List<double>.filled(n, 0);
  for (int i = 0; i < n; i++) {
    final wPrev = rawWidths[i > 0 ? i - 1 : i];
    final wCurr = rawWidths[i];
    final wNext = rawWidths[i < n - 1 ? i + 1 : i];
    widths[i] = wPrev * 0.25 + wCurr * 0.5 + wNext * 0.25;
  }

  final leftPts = <Offset>[];
  final rightPts = <Offset>[];
  for (int i = 0; i < n; i++) {
    final pt = puntiRaw[i].posizione;
    final half = widths[i] * 0.5;
    final norm = normals[i];
    leftPts.add(pt + norm * half);
    rightPts.add(pt - norm * half);
  }

  final ribbon = Path()..moveTo(leftPts.first.dx, leftPts.first.dy);
  for (int i = 1; i < n - 1; i++) {
    final mid = Offset(
      (leftPts[i].dx + leftPts[i + 1].dx) * 0.5,
      (leftPts[i].dy + leftPts[i + 1].dy) * 0.5,
    );
    ribbon.quadraticBezierTo(leftPts[i].dx, leftPts[i].dy, mid.dx, mid.dy);
  }
  final endTangent = Offset(normals.last.dy, -normals.last.dx);
  final endMid =
      (leftPts.last + rightPts.last) * 0.5 + endTangent * (widths.last * 0.55);
  ribbon.lineTo(leftPts.last.dx, leftPts.last.dy);
  ribbon.quadraticBezierTo(
    endMid.dx,
    endMid.dy,
    rightPts.last.dx,
    rightPts.last.dy,
  );
  for (int i = n - 2; i >= 1; i--) {
    final mid = Offset(
      (rightPts[i].dx + rightPts[i - 1].dx) * 0.5,
      (rightPts[i].dy + rightPts[i - 1].dy) * 0.5,
    );
    ribbon.quadraticBezierTo(rightPts[i].dx, rightPts[i].dy, mid.dx, mid.dy);
  }
  final startTangent = Offset(-normals.first.dy, normals.first.dx);
  final startMid =
      (leftPts.first + rightPts.first) * 0.5 +
      startTangent * (widths.first * 0.55);
  ribbon.lineTo(rightPts.first.dx, rightPts.first.dy);
  ribbon.quadraticBezierTo(
    startMid.dx,
    startMid.dy,
    leftPts.first.dx,
    leftPts.first.dy,
  );
  ribbon.close();
  return ribbon;
}
