import 'package:material_ui/material_ui.dart';
import '../widgets/rename_dialog.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';

import '../canvas/canvas_view.dart';
import '../canvas/canvas_state.dart';
import '../services/document_session.dart';
import '../services/screen_capture.dart';
import '../widgets/canvas_toolbar.dart';
import '../widgets/create_document_dialog.dart';
import '../widgets/document_tabs_bar.dart';
import '../widgets/document_settings_dialog.dart';
import '../widgets/tool_options_sheet.dart';
import '../widgets/testo_format_bar.dart';
import '../widgets/tabella_format_bar.dart';
import '../models/media_object.dart';
import '../models/canvas_tool.dart';
import '../models/stroke.dart';

class EditorScreen extends StatefulWidget {
  final DocumentSession session;

  const EditorScreen({super.key, required this.session});

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  final Map<String, GlobalKey<CanvasViewState>> _canvasKeys = {};

  DocumentSession get session => widget.session;

  GlobalKey<CanvasViewState> _keyFor(String id) =>
      _canvasKeys.putIfAbsent(id, () => GlobalKey<CanvasViewState>());

  CanvasViewState? get _activeCanvas {
    final id = session.activeDocumentId;
    if (id == null) return null;
    return _canvasKeys[id]?.currentState;
  }

  void _refresh() {
    if (mounted) setState(() {});
    _activeCanvas?.refresh();
  }

  Future<void> _goHome() async {
    await session.saveAllOpen();
    session.goHome();
  }

  Future<void> _newTab() async {
    final result = await showCreateDocumentDialog(context);
    if (result == null || !mounted) return;
    await session.createDocument(
      titolo: result.titolo,
      formato: result.formato,
    );
    _refresh();
  }

  void _showToolOptions([Strumento? targetStrumento]) {
    final canvas = _activeCanvas;
    if (canvas == null) return;
    final state = canvas.canvasState;
    final doc = session.activeDocument;
    if (doc == null) return;

    showToolOptionsSheet(
      context,
      strumento: targetStrumento ?? state.strumentoAttivo,
      state: state,
      document: doc,
      onChanged: () {
        setState(() {
          canvas.refresh();
          session.scheduleAutoSave(doc);
          session.saveCanvasToolPrefs(state);
        });
      },
      colorePuroProvider: (globalPosition) => canvas.gestures
          .sampleColorForCustomPicker(globalPosition, canvas.canvasRenderBox),
    );
  }

  void _undo() {
    final canvas = _activeCanvas;
    if (canvas == null) return;
    if (canvas.canvasState.undo()) {
      canvas.refresh();
      session.scheduleAutoSave(session.activeDocument!);
      setState(() {});
    }
  }

  void _redo() {
    final canvas = _activeCanvas;
    if (canvas == null) return;
    if (canvas.canvasState.redo()) {
      canvas.refresh();
      session.scheduleAutoSave(session.activeDocument!);
      setState(() {});
    }
  }

  Future<void> _renameActive() async {
    final doc = session.activeDocument;
    if (doc == null) return;
    final nuovo = await showRenameDialog(
      context,
      title: 'Rinomina documento',
      initialValue: doc.titolo,
    );
    if (nuovo == null || !mounted) return;
    session.renameDocument(doc, nuovo);
    _refresh();
  }

  Future<void> _toggleModalitaStudio() async {
    final canvas = _activeCanvas;
    if (canvas == null) return;
    final state = canvas.canvasState;

    if (state.modalitaStudio) {
      final doc = session.activeDocument;
      // conta se esistono evidenziazioni create in questa sessione Studio
      final haEvidenziazioni =
          doc != null &&
          (doc.strokeGlobali.any((s) => s.evidenziatore) ||
              doc.bolle.any((b) => b.strokes.any((s) => s.evidenziatore)));

      if (haEvidenziazioni) {
        final clear = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Esci da Modalità Studio'),
            content: const Text(
              'Vuoi cancellare le evidenziazioni effettuate durante la sessione Studio?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Mantieni'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Cancella'),
              ),
            ],
          ),
        );
        if (!mounted) return;
        if (clear == true) {
          doc.strokeGlobali.removeWhere((s) => s.evidenziatore);
          for (final b in doc.bolle) {
            b.strokes.removeWhere((s) => s.evidenziatore);
          }
        }
      }

      if (state.modalitaColorazioneStudio != StudioColorMode.none &&
          doc != null &&
          doc.bolle.isNotEmpty) {
        if (!mounted) return;
        final applyColors = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Colorazione bolle'),
            content: const Text(
              'Vuoi trasferire la colorazione attuale della modalità Studio alla modalità Edit?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('No'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Trasferisci'),
              ),
            ],
          ),
        );
        if (applyColors == true) {
          state.applyStudioColorsToEdit();
          session.scheduleAutoSave(doc);
        }
      }

      state.modalitaStudio = false;
      state.laserStudioAttivo = false;
      state.clearLaserTrail();
      state.profonditaVisibile = 99;
      state.strumentoAttivo = Strumento.penna;
      session.recordStrumentoUsed(Strumento.penna);
    } else {
      state.modalitaStudio = true;
      state.strumentoAttivo = Strumento.evidenziatore;
      session.recordStrumentoUsed(Strumento.evidenziatore);
    }

    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final docs = session.openDocuments;
    final activeId = session.activeDocumentId;
    final activeIndex = docs.indexWhere((d) => d.id == activeId);
    final activeCanvas = _activeCanvas;

    if (docs.isNotEmpty && activeCanvas == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          _goHome();
        }
      },
      child: RepaintBoundary(
        key: ScreenCapture.boundaryKey,
        child: Scaffold(
          backgroundColor: colorScheme.surface,
          body: Column(
            children: [
              Material(
                color: Theme.of(context).colorScheme.surfaceContainerHigh,
                child: SafeArea(
                  bottom: false,
                  child: SizedBox(
                    height: 36,
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'Menu documenti',
                          onPressed: _goHome,
                          icon: Icon(
                            Icons.menu,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          iconSize: 18,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 32,
                            minHeight: 32,
                          ),
                        ),
                        Expanded(
                          child: DocumentTabsBar(
                            session: session,
                            onTabChanged: _refresh,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Nuovo documento',
                          onPressed: _newTab,
                          icon: Icon(
                            Icons.add,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          iconSize: 18,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 32,
                            minHeight: 32,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Modalità Studio / Solo Visione',
                          onPressed: () => _toggleModalitaStudio(),
                          icon: Icon(
                            _activeCanvas?.canvasState.modalitaStudio == true
                                ? Icons.menu_book
                                : Icons.menu_book_outlined,
                            color:
                                _activeCanvas?.canvasState.modalitaStudio ==
                                    true
                                ? colorScheme.primary
                                : colorScheme.onSurfaceVariant,
                          ),
                          iconSize: 18,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 32,
                            minHeight: 32,
                          ),
                        ),

                        if (_activeCanvas?.canvasState.modalitaStudio ==
                            true) ...[
                          IconButton(
                            tooltip: _activeCanvas!.canvasState.scritturaColDito
                                ? 'Disattiva interazione col dito'
                                : 'Interazione col dito (laser)',
                            onPressed: () {
                              final state = _activeCanvas?.canvasState;
                              if (state == null) return;
                              state.scritturaColDito = !state.scritturaColDito;
                              _refresh();
                            },
                            icon: Icon(
                              Icons.touch_app,
                              size: 18,
                              color: _activeCanvas!.canvasState.scritturaColDito
                                  ? colorScheme.primary
                                  : colorScheme.onSurfaceVariant,
                            ),
                          ),
                          IconButton(
                            tooltip:
                                _activeCanvas!.canvasState.laserStudioAttivo
                                ? 'Disattiva puntatore laser'
                                : 'Puntatore laser',
                            onPressed: () {
                              final state = _activeCanvas?.canvasState;
                              if (state == null) return;
                              state.laserStudioAttivo =
                                  !state.laserStudioAttivo;
                              state.laserStudioPosizione = null;
                              if (!state.laserStudioAttivo) {
                                state.clearLaserTrail();
                              }
                              _refresh();
                            },
                            icon: Icon(
                              Icons.my_location,
                              size: 18,
                              color:
                                  _activeCanvas!.canvasState.laserStudioAttivo
                                  ? colorScheme.error
                                  : colorScheme.onSurfaceVariant,
                            ),
                          ),
                          if (_activeCanvas!.canvasState.laserStudioAttivo)
                            IconButton(
                              tooltip:
                                  _activeCanvas!
                                      .canvasState
                                      .laserStudioSciaAttiva
                                  ? 'Disattiva scia laser'
                                  : 'Attiva scia laser',
                              onPressed: () {
                                final state = _activeCanvas?.canvasState;
                                if (state == null) return;
                                state.laserStudioSciaAttiva =
                                    !state.laserStudioSciaAttiva;
                                if (!state.laserStudioSciaAttiva) {
                                  state.clearLaserTrail();
                                }
                                _refresh();
                              },
                              icon: Icon(
                                Icons.gesture,
                                size: 18,
                                color:
                                    _activeCanvas!
                                        .canvasState
                                        .laserStudioSciaAttiva
                                    ? colorScheme.error
                                    : colorScheme.onSurfaceVariant,
                              ),
                            ),
                          PopupMenuButton<StudioColorMode>(
                            tooltip: 'Colorazione Studio',
                            icon: const Icon(Icons.palette_outlined, size: 18),
                            onSelected: (mode) {
                              final state = _activeCanvas?.canvasState;
                              if (state == null) return;
                              state.modalitaColorazioneStudio = mode;
                              if (mode != StudioColorMode.none) {
                                state.randomizeStudioColorSeed();
                              }
                              _refresh();
                            },
                            itemBuilder: (context) => const [
                              PopupMenuItem(
                                value: StudioColorMode.none,
                                child: Text('Colori originali'),
                              ),
                              PopupMenuItem(
                                value: StudioColorMode.depth,
                                child: Text('Gradiente per distanza'),
                              ),
                              PopupMenuItem(
                                value: StudioColorMode.branches,
                                child: Text('Gradiente per biforcazioni'),
                              ),
                            ],
                          ),
                        ],
                        IconButton(
                          tooltip: 'Rinomina',
                          onPressed: _renameActive,
                          icon: Icon(
                            Icons.edit_outlined,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          iconSize: 18,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 32,
                            minHeight: 32,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (activeCanvas != null &&
                  !activeCanvas.canvasState.modalitaTastiera &&
                  activeCanvas.canvasState.mediaInModificaTestoId != null &&
                  session.activeDocument != null &&
                  activeCanvas.canvasState
                          .mediaById(
                            activeCanvas.canvasState.mediaInModificaTestoId!,
                          )
                          ?.kind ==
                      MediaObjectKind.tabella)
                TabellaFormatBar(
                  state: activeCanvas.canvasState,
                  document: session.activeDocument!,
                  onChanged: () {
                    setState(() {
                      activeCanvas.refresh();
                      final doc = session.activeDocument;
                      if (doc != null) session.scheduleAutoSave(doc);
                    });
                  },
                  onDone: () {
                    setState(() {
                      activeCanvas.chiudiModificaTesto();
                    });
                  },
                )
              else if (activeCanvas != null &&
                  !activeCanvas.canvasState.modalitaTastiera &&
                  activeCanvas.canvasState.mediaInModificaTestoId != null &&
                  session.activeDocument != null)
                TestoFormatBar(
                  state: activeCanvas.canvasState,
                  document: session.activeDocument!,
                  onChanged: () {
                    setState(() {
                      activeCanvas.refresh();
                      final doc = session.activeDocument;
                      if (doc != null) session.scheduleAutoSave(doc);
                    });
                  },
                  onDone: () {
                    setState(() {
                      activeCanvas.chiudiModificaTesto();
                    });
                  },
                )
              else if (activeCanvas != null &&
                  !activeCanvas.canvasState.modalitaStudio &&
                  !activeCanvas.canvasState.modalitaTastiera)
                CanvasToolbar(
                  state: activeCanvas.canvasState,
                  session: session,
                  onChanged: () {
                    setState(() {
                      activeCanvas.refresh();
                      final doc = session.activeDocument;
                      if (doc != null) session.scheduleAutoSave(doc);
                    });
                  },
                  onShowOptions: _showToolOptions,
                  onAddBubble: () {
                    activeCanvas.aggiungiBollaLibera(context);
                  },
                  onAutoLayout: () {
                    activeCanvas.autoLayout();
                    setState(() {});
                  },
                  onAutoResize: () {
                    activeCanvas.autoResize();
                    setState(() {});
                  },
                  onAddImage: () async {
                    final loadedImagePaths = docs
                        .expand((document) => document.media)
                        .map((media) => media.imagePath)
                        .where((path) => path.isNotEmpty)
                        .toSet()
                        .toList();
                    final choice = await showModalBottomSheet<String>(
                      context: context,
                      showDragHandle: true,
                      builder: (ctx) => SafeArea(
                        child: LayoutBuilder(
                          builder: (ctx, constraints) {
                            final gridHeight = constraints.maxHeight.clamp(
                              120.0,
                              280.0,
                            );
                            return SingleChildScrollView(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  FilledButton.icon(
                                    onPressed: () => Navigator.pop(ctx, 'new'),
                                    icon: const Icon(
                                      Icons.add_photo_alternate_outlined,
                                    ),
                                    label: const Text('Importa immagine'),
                                  ),
                                  const SizedBox(height: 12),
                                  const Text(
                                    'Immagini caricate',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  if (loadedImagePaths.isNotEmpty)
                                    SizedBox(
                                      height: gridHeight,
                                      child: GridView.builder(
                                        gridDelegate:
                                            const SliverGridDelegateWithFixedCrossAxisCount(
                                              crossAxisCount: 3,
                                              mainAxisSpacing: 8,
                                              crossAxisSpacing: 8,
                                            ),
                                        itemCount: loadedImagePaths.length,
                                        itemBuilder: (ctx, i) {
                                          final path = loadedImagePaths[i];
                                          return GestureDetector(
                                            onTap: () =>
                                                Navigator.pop(ctx, path),
                                            child: ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                              child: Image.file(
                                                File(path),
                                                fit: BoxFit.cover,
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    );
                    if (choice == null || !context.mounted) return;

                    final List<String> imagePaths = [];
                    if (choice == 'new') {
                      final picker = ImagePicker();
                      final files = await picker.pickMultiImage();
                      if (!context.mounted) return;
                      imagePaths.addAll(files.map((f) => f.path));
                    } else {
                      imagePaths.add(choice);
                    }

                    if (imagePaths.isNotEmpty) {
                      for (final p in imagePaths) {
                        session.addImportedImage(p);
                      }
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              imagePaths.length == 1
                                  ? 'Immagine aggiunta alla lista: tieni premuto sullo sfondo o su una bolla per incollarla.'
                                  : '${imagePaths.length} immagini aggiunte alla lista: tieni premuto sullo sfondo o su una bolla per incollarle.',
                            ),
                            duration: const Duration(seconds: 2),
                          ),
                        );
                      }
                    }
                  },
                  onUndo: _undo,
                  onRedo: _redo,
                  onSettings: () {
                    final doc = session.activeDocument;
                    if (doc != null) {
                      showDialog(
                        context: context,
                        builder: (ctx) => DocumentSettingsDialog(
                          document: doc,
                          onChanged: () {
                            setState(() {
                              activeCanvas.refresh();
                              session.scheduleAutoSave(doc);
                            });
                          },
                        ),
                      );
                    }
                  },
                ),
              Expanded(
                child: docs.isEmpty
                    ? const Center(child: Text('Nessun documento aperto'))
                    : Stack(
                        children: [
                          IndexedStack(
                            index: activeIndex < 0 ? 0 : activeIndex,
                            children: [
                              for (final doc in docs)
                                CanvasView(
                                  key: _keyFor(doc.id),
                                  document: doc,
                                  session: session,
                                  onTextEditingChanged: () {
                                    if (mounted) setState(() {});
                                  },
                                ),
                            ],
                          ),
                          if (activeCanvas != null &&
                              activeCanvas.canvasState.modalitaStudio)
                            Builder(
                              builder: (ctx) {
                                // calcola la profondità reale della gerarchia delle bolle
                                final doc = session.activeDocument;
                                int maxLivelli = 0;
                                if (doc != null && doc.bolle.isNotEmpty) {
                                  final map = {
                                    for (final b in doc.bolle) b.id: b,
                                  };
                                  final targetIds = <String>{
                                    for (final b in doc.bolle)
                                      for (final c in b.connessioni)
                                        c.idDestinazione,
                                  };
                                  final roots = doc.bolle
                                      .where((b) => !targetIds.contains(b.id))
                                      .toList();
                                  if (roots.isEmpty) roots.add(doc.bolle.first);

                                  final visited = <String, int>{};
                                  final queue = <(Bolla, int)>[];
                                  for (final r in roots) {
                                    queue.add((r, 0));
                                    visited[r.id] = 0;
                                  }
                                  while (queue.isNotEmpty) {
                                    final (curr, depth) = queue.removeAt(0);
                                    if (depth > maxLivelli) maxLivelli = depth;
                                    for (final c in curr.connessioni) {
                                      final child = map[c.idDestinazione];
                                      if (child != null &&
                                          !visited.containsKey(child.id)) {
                                        visited[child.id] = depth + 1;
                                        queue.add((child, depth + 1));
                                      }
                                    }
                                  }
                                }
                                // se non ci sono connessioni gerarchiche, offre comunque 3 livelli per filtrare
                                if (maxLivelli < 1) maxLivelli = 1;

                                final maxSlider = maxLivelli + 1;
                                final livelloCorrente =
                                    activeCanvas
                                            .canvasState
                                            .profonditaVisibile >=
                                        99
                                    ? maxSlider
                                    : activeCanvas
                                          .canvasState
                                          .profonditaVisibile
                                          .clamp(0, maxSlider);

                                return Positioned(
                                  right: 12,
                                  top: 60,
                                  bottom: 60,
                                  child: Material(
                                    elevation: 4,
                                    borderRadius: BorderRadius.circular(16),
                                    color: colorScheme.surface.withValues(
                                      alpha: 0.95,
                                    ),
                                    child: Container(
                                      width: 52,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 14,
                                        horizontal: 6,
                                      ),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Icon(
                                            Icons.visibility,
                                            size: 18,
                                            color: colorScheme.primary,
                                          ),
                                          Expanded(
                                            child: RotatedBox(
                                              quarterTurns: 3,
                                              child: Slider(
                                                value: livelloCorrente
                                                    .toDouble(),
                                                min: 0,
                                                max: maxSlider.toDouble(),
                                                divisions: maxSlider,
                                                onChanged: (v) {
                                                  setState(() {
                                                    final val = v.round();
                                                    activeCanvas
                                                            .canvasState
                                                            .profonditaVisibile =
                                                        val >= maxSlider
                                                        ? 99
                                                        : val;
                                                    activeCanvas.refresh();
                                                  });
                                                },
                                              ),
                                            ),
                                          ),
                                          Text(
                                            livelloCorrente >= maxSlider
                                                ? 'Tutti'
                                                : 'Lv $livelloCorrente',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                              color: colorScheme.onSurface,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
