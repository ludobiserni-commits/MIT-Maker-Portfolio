import 'dart:io';
import 'dart:ui' as ui;
import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:pdfx/pdfx.dart' as pdfx;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/canvas_tool.dart';
import '../models/color_palette.dart';
import '../models/note_document.dart';
import '../models/stroke.dart';
import '../canvas/canvas_state.dart';
import '../models/toolbar_organization.dart';
import 'google_drive_sync_service.dart';
import 'note_storage.dart';

class DocumentSession extends ChangeNotifier {
  late final Future<void> _initialization;
  bool _disposed = false;
  final Map<String, Future<void>> _saveJobs = {};
  final Map<String, int> _driveGeneration = {};
  final List<NoteDocument> _openDocuments = [];
  String? _activeDocumentId;
  bool _showHome = true;
  bool gesturesEnabled = true;
  bool smartShapesEnabled = true;
  bool smartShapesFilled = false;
  ThemeMode appThemeMode = ThemeMode.system;
  Locale? appLocale;
  ToolListOrderMode toolListOrderMode = ToolListOrderMode.lastUsed;
  Map<String, List<ToolbarToolId>> customToolLists = defaultCustomToolLists();
  Map<String, ToolbarToolId> lastUsedToolInList = defaultLastUsedTools();
  List<ToolbarToolId> toolRecencyOrder = defaultToolRecency();
  final List<String> importedImagePaths = [];

  void addImportedImage(String path) {
    if (path.isEmpty) return;
    if (!importedImagePaths.contains(path)) {
      importedImagePaths.insert(0, path);
      _saveImportedImages();
      _notifyListeners();
    }
  }

  Future<void> _saveImportedImages() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('importedImagePaths', importedImagePaths);
    } catch (_) {}
  }

  bool toolPrefsPerDocument = true;
  Map<String, dynamic> globalCanvasToolPrefs = {};
  final Map<String, List<int>> floatingToolPalettes = {};
  Offset floatingPalettePosition = const Offset(12, 150);
  final GoogleDriveSyncService driveSync = GoogleDriveSyncService();
  bool driveBusy = false;
  bool driveLoadingFiles = false;
  String? driveStatusMessage;
  bool driveQuotaWarning = false;
  List<DriveBnoteEntry> driveBnoteFiles = [];

  bool get isDriveConnected => driveSync.currentUser != null;
  Future<void> get initialized => _initialization;

  void _notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  void _cancelTimers(String id) {
    _saveTimers.remove(id)?.cancel();
    _driveSyncTimers.remove(id)?.cancel();
    _driveGeneration[id] = (_driveGeneration[id] ?? 0) + 1;
  }

  Future<void> _saveDocument(NoteDocument doc) {
    final previous = _saveJobs[doc.id] ?? Future<void>.value();
    late final Future<void> current;
    current = previous
        .catchError((Object _) {})
        .then((_) => NoteStorage.salva(doc));
    _saveJobs[doc.id] = current;
    return current.whenComplete(() {
      if (identical(_saveJobs[doc.id], current)) _saveJobs.remove(doc.id);
    });
  }

  Future<void> _saveFromTimer(NoteDocument doc) async {
    try {
      await _saveDocument(doc);
    } catch (_) {
      // A later edit or explicit save can retry a transient disk failure.
    }
  }

  DocumentSession() {
    _initialization = Future.wait<void>([
      _initPrefs(),
      _initDrive(),
    ]).then((_) {});
  }

  Future<void> _initDrive() async {
    await driveSync.initialize();
    if (_disposed) return;
    if (isDriveConnected) {
      driveStatusMessage = 'Connesso come ${driveSync.currentUser!.email}';
      _notifyListeners();
      await refreshDriveBnoteFiles();
    }
  }

  Future<void> _initPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_disposed) return;
      toolPrefsPerDocument = prefs.getBool('toolPrefsPerDocument') ?? true;
      final canvasPrefsJson = prefs.getString('canvasToolPrefs');
      if (canvasPrefsJson != null) {
        final decoded = jsonDecode(canvasPrefsJson);
        if (decoded is Map<String, dynamic>) globalCanvasToolPrefs = decoded;
      }
      final palettesJson = prefs.getString('floatingToolPalettes');
      if (palettesJson != null) {
        final decoded = jsonDecode(palettesJson);
        if (decoded is Map<String, dynamic>) {
          for (final entry in decoded.entries) {
            if (entry.value is List) {
              floatingToolPalettes[entry.key] = (entry.value as List)
                  .whereType<num>()
                  .map((v) => v.toInt())
                  .toList();
            }
          }
        }
      }
      final savedImages = prefs.getStringList('importedImagePaths');
      if (savedImages != null) {
        importedImagePaths
          ..clear()
          ..addAll(savedImages.where((p) => p.isNotEmpty));
      }
      floatingPalettePosition = Offset(
        prefs.getDouble('floatingPaletteX') ?? 12,
        prefs.getDouble('floatingPaletteY') ?? 150,
      );
      if (prefs.containsKey('gesturesEnabled')) {
        gesturesEnabled = prefs.getBool('gesturesEnabled') ?? true;
      }
      if (prefs.containsKey('appThemeMode')) {
        final modeStr = prefs.getString('appThemeMode');
        if (modeStr == 'light') {
          appThemeMode = ThemeMode.light;
        } else if (modeStr == 'dark') {
          appThemeMode = ThemeMode.dark;
        } else {
          appThemeMode = ThemeMode.system;
        }
      }
      final languageCode = prefs.getString('appLanguageCode');
      if (languageCode == 'it' || languageCode == 'en') {
        appLocale = Locale(languageCode!);
      }
      smartShapesEnabled = prefs.getBool('smartShapesEnabled') ?? true;
      smartShapesFilled = prefs.getBool('smartShapesFilled') ?? false;
      final orderStr = prefs.getString('toolListOrderMode');
      if (orderStr != null) {
        for (final mode in ToolListOrderMode.values) {
          if (mode.name == orderStr) {
            toolListOrderMode = mode;
            break;
          }
        }
      }
      final customJson = prefs.getString('customToolLists');
      if (customJson != null && customJson.isNotEmpty) {
        final decoded = jsonDecode(customJson);
        if (decoded is Map<String, dynamic>) {
          final parsed = <String, List<ToolbarToolId>>{};
          for (final entry in decoded.entries) {
            if (entry.value is List) {
              parsed[entry.key] = (entry.value as List)
                  .whereType<String>()
                  .map(
                    (name) => ToolbarToolId.values.where((t) => t.name == name),
                  )
                  .expand((e) => e)
                  .toList();
            }
          }
          customToolLists = sanitizeCustomToolLists(parsed);
        }
      }
      final lastUsedJson = prefs.getString('lastUsedToolInList');
      if (lastUsedJson != null && lastUsedJson.isNotEmpty) {
        final decoded = jsonDecode(lastUsedJson);
        if (decoded is Map<String, dynamic>) {
          for (final def in defaultToolListDefinitions) {
            final name = decoded[def.id];
            if (name is String) {
              final found = ToolbarToolId.values.where((t) => t.name == name);
              if (found.isNotEmpty &&
                  (customToolLists[def.id]?.contains(found.first) ?? false)) {
                lastUsedToolInList[def.id] = found.first;
              }
            }
          }
        }
      }
      final recencyNames = prefs.getStringList('toolRecencyOrder');
      if (recencyNames != null && recencyNames.isNotEmpty) {
        final loaded = <ToolbarToolId>[];
        for (final name in recencyNames) {
          final found = ToolbarToolId.values.where((t) => t.name == name);
          if (found.isNotEmpty && !loaded.contains(found.first)) {
            loaded.add(found.first);
          }
        }
        for (final fallback in defaultToolRecency()) {
          if (!loaded.contains(fallback)) {
            loaded.add(fallback);
          }
        }
        toolRecencyOrder = loaded;
      }
      _ensureValidLastUsedPerList();
      _notifyListeners();
    } catch (_) {
      // Keep defaults when saved preferences are malformed.
    }
  }

  bool get showHome => _showHome;

  Map<String, dynamic> toolPrefsForDocument(NoteDocument doc) {
    if (!toolPrefsPerDocument) return globalCanvasToolPrefs;
    return doc.canvasToolPrefs ?? globalCanvasToolPrefs;
  }

  void applyCanvasToolPrefs(CanvasState state) {
    final prefs = toolPrefsForDocument(state.document);
    if (prefs.isEmpty) return;
    Color color(String key, Color fallback) =>
        Color((prefs[key] as num?)?.toInt() ?? fallback.toARGB32());
    double number(String key, double fallback) =>
        (prefs[key] as num?)?.toDouble() ?? fallback;
    state.coloreCorrente = color('penColor', ColorPalette.pennaPreset.first);
    state.coloreEvidenziatore = color(
      'highlighterColor',
      ColorPalette.evidenziatorePreset.first,
    );
    state.coloreSecchiello = color('bucketColor', state.coloreCorrente);
    state.spessorePenna = number('penWidth', state.spessorePenna);
    state.spessoreEvidenziatore = number(
      'highlighterWidth',
      state.spessoreEvidenziatore,
    );
    state.spessoreGomma = number('eraserWidth', state.spessoreGomma);
    state.opacitaEvidenziatore = number(
      'highlighterOpacity',
      state.opacitaEvidenziatore,
    );
    state.pennaScriviFuoriBolle = prefs['penOutsideBubbles'] as bool? ?? true;
    state.densitaMatita = number('pencilDensity', state.densitaMatita);
    state.opacitaPennarello = number('markerOpacity', state.opacitaPennarello);
    state.altriStrumentiFuoriBolle =
        prefs['otherToolsOutsideBubbles'] as bool? ?? false;
    state.testoScriviFuoriBolle = prefs['textOutsideBubbles'] as bool? ?? true;
    state.secchielloFuoriBolle =
        prefs['bucketOutsideBubbles'] as bool? ?? false;
    state.evidenziatoreFuoriBolle =
        prefs['highlighterOutsideBubbles'] as bool? ?? false;
    state.lassoFormaQuadrato =
        prefs['lassoSquare'] as bool? ?? state.lassoFormaQuadrato;
    state.lassoSelezionaPerLinee =
        prefs['lassoByLines'] as bool? ?? state.lassoSelezionaPerLinee;
    final toolName = prefs['activeTool'] as String?;
    if (toolName != null) {
      state.strumentoAttivo = Strumento.values.firstWhere(
        (tool) => tool.name == toolName,
        orElse: () => Strumento.penna,
      );
    }
    final penName = prefs['penType'] as String?;
    if (penName != null) {
      state.tipoPenna = TipoPenna.values.firstWhere(
        (type) => type.name == penName,
        orElse: () => TipoPenna.biro,
      );
    }
    state.sensibilitaPressione = number(
      'pressureSensitivity',
      state.sensibilitaPressione,
    );
    state.arrotondamentoPennino = number(
      'penRoundness',
      state.arrotondamentoPennino,
    );
    state.evidenziatoreLineaRetta =
        prefs['straightHighlighter'] as bool? ?? false;
  }

  Future<void> saveCanvasToolPrefs(CanvasState state) async {
    final values = <String, dynamic>{
      'penColor': state.coloreCorrente.toARGB32(),
      'highlighterColor': state.coloreEvidenziatore.toARGB32(),
      'bucketColor': state.coloreSecchiello.toARGB32(),
      'penWidth': state.spessorePenna,
      'highlighterWidth': state.spessoreEvidenziatore,
      'eraserWidth': state.spessoreGomma,
      'highlighterOpacity': state.opacitaEvidenziatore,
      'penOutsideBubbles': state.pennaScriviFuoriBolle,
      'pencilDensity': state.densitaMatita,
      'markerOpacity': state.opacitaPennarello,
      'otherToolsOutsideBubbles': state.altriStrumentiFuoriBolle,
      'textOutsideBubbles': state.testoScriviFuoriBolle,
      'bucketOutsideBubbles': state.secchielloFuoriBolle,
      'highlighterOutsideBubbles': state.evidenziatoreFuoriBolle,
      'lassoSquare': state.lassoFormaQuadrato,
      'lassoByLines': state.lassoSelezionaPerLinee,
      'activeTool': state.strumentoAttivo.name,
      'penType': state.tipoPenna.name,
      'pressureSensitivity': state.sensibilitaPressione,
      'penRoundness': state.arrotondamentoPennino,
      'straightHighlighter': state.evidenziatoreLineaRetta,
    };
    if (toolPrefsPerDocument) {
      state.document.canvasToolPrefs = values;
      scheduleAutoSave(state.document);
    } else {
      globalCanvasToolPrefs = values;
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('canvasToolPrefs', jsonEncode(values));
      } catch (_) {}
    }
  }

  List<Color> paletteForTool(String toolKey) {
    final stored = floatingToolPalettes[toolKey];
    const defaults = [
      Color(0xFF202124),
      Color(0xFFE53935),
      Color(0xFF1E88E5),
      Color(0xFF43A047),
    ];
    final colors = stored?.map((v) => Color(v)).toList() ?? <Color>[];
    return [
      ...colors.take(4),
      ...defaults.skip(colors.length.clamp(0, 4)),
    ].take(4).toList();
  }

  Future<void> savePaletteForTool(String toolKey, List<Color> colors) async {
    floatingToolPalettes[toolKey] = colors
        .take(4)
        .map((c) => c.toARGB32())
        .toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'floatingToolPalettes',
      jsonEncode(floatingToolPalettes),
    );
    _notifyListeners();
  }

  Future<void> saveFloatingPalettePosition(Offset position) async {
    floatingPalettePosition = position;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('floatingPaletteX', position.dx);
    await prefs.setDouble('floatingPaletteY', position.dy);
  }

  Future<void> setToolPrefsPerDocument(bool value) async {
    toolPrefsPerDocument = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('toolPrefsPerDocument', value);
    } catch (_) {}
    _notifyListeners();
  }

  List<NoteDocument> get openDocuments => List.unmodifiable(_openDocuments);
  String? get activeDocumentId => _activeDocumentId;

  NoteDocument? get activeDocument {
    if (_activeDocumentId == null) return null;
    for (final d in _openDocuments) {
      if (d.id == _activeDocumentId) return d;
    }
    return null;
  }

  final Map<String, Timer> _saveTimers = {};
  final Map<String, Timer> _driveSyncTimers = {};

  Future<List<NoteDocument>> loadLibrary() => NoteStorage.caricaTutti();

  Future<void> refreshDriveBnoteFiles() async {
    if (_disposed) return;
    if (!isDriveConnected) {
      driveBnoteFiles = [];
      _notifyListeners();
      return;
    }
    driveLoadingFiles = true;
    _notifyListeners();
    try {
      final files = await driveSync.listBnoteFiles();
      if (!_disposed) driveBnoteFiles = files;
    } catch (_) {
      // mantiene l'elenco precedente in caso di errore temporaneo di rete
    } finally {
      driveLoadingFiles = false;
      _notifyListeners();
    }
  }

  Future<void> driveSignIn() async {
    if (_disposed) return;
    driveStatusMessage = 'Accesso Google...';
    _notifyListeners();
    try {
      final user = await driveSync.signIn();
      if (_disposed) return;
      driveStatusMessage = user == null
          ? 'Accesso annullato'
          : 'Connesso come ${user.email}';
      _notifyListeners();
      if (user != null) {
        await refreshDriveBnoteFiles();
      }
    } catch (e) {
      if (_disposed) return;
      driveStatusMessage = 'Errore accesso Google: $e';
      _notifyListeners();
    }
  }

  Future<void> driveSignOut() async {
    await driveSync.signOut();
    if (_disposed) return;
    driveBnoteFiles = [];
    driveStatusMessage = 'Disconnesso da Google Drive';
    _notifyListeners();
  }

  Future<void> syncToDrive() async {
    if (driveBusy) return;
    driveBusy = true;
    driveQuotaWarning = false;
    driveStatusMessage = 'Sincronizzazione in corso...';
    _notifyListeners();
    try {
      final docs = await loadLibrary();
      if (_disposed) return;
      final result = await driveSync.uploadDocuments(docs);
      if (_disposed) return;
      for (final doc in docs) {
        if (doc.driveFileId != null) {
          await NoteStorage.salva(doc);
          if (_disposed) return;
        }
      }
      driveStatusMessage = result.message;
      driveQuotaWarning = result.quotaExceeded;
      if (result.success) await refreshDriveBnoteFiles();
    } catch (e) {
      driveStatusMessage = 'Errore sincronizzazione: $e';
    } finally {
      driveBusy = false;
      _notifyListeners();
    }
  }

  Future<void> uploadSingleToDrive(NoteDocument doc) async {
    if (_disposed || !isDriveConnected) return;
    final result = await driveSync.uploadDocument(doc);
    if (_disposed) return;
    if (result.success) {
      await NoteStorage.salva(doc);
      if (_disposed) return;
      await refreshDriveBnoteFiles();
    }
    driveStatusMessage = result.message;
    driveQuotaWarning = result.quotaExceeded;
    _notifyListeners();
  }

  Future<NoteDocument?> downloadDriveBnote(DriveBnoteEntry entry) async {
    driveBusy = true;
    _notifyListeners();
    try {
      final doc = await driveSync.downloadBnoteFile(entry);
      if (_disposed) return null;
      if (doc != null) {
        await NoteStorage.salva(doc);
        if (_disposed) return doc;
        // aggiorna eventuale copia aperta in memoria
        final openIdx = _openDocuments.indexWhere((d) => d.id == doc.id);
        if (openIdx >= 0) {
          _openDocuments[openIdx] = doc;
        }
        await refreshDriveBnoteFiles();
      }
      return doc;
    } finally {
      driveBusy = false;
      _notifyListeners();
    }
  }

  Future<void> restoreFromDrive() async {
    if (driveBusy) return;
    driveBusy = true;
    driveStatusMessage = 'Recupero da Drive...';
    _notifyListeners();
    try {
      final docs = await driveSync.downloadDocuments();
      if (_disposed) return;
      for (final doc in docs) {
        await NoteStorage.salva(doc);
        if (_disposed) return;
      }
      driveStatusMessage = 'Ripristino completato';
      await refreshDriveBnoteFiles();
    } catch (e) {
      driveStatusMessage = 'Errore ripristino: $e';
    } finally {
      driveBusy = false;
      _notifyListeners();
    }
  }

  Future<NoteDocument> createDocument({
    required String titolo,
    required CanvasFormato formato,
    SfondoDocumento sfondo = SfondoDocumento.bianco,
    Color? coloreSfondoCustom,
    String? backgroundImagePath,
    ui.Rect? backgroundImageCrop,
    double backgroundImageGrain = 0.0,
    String? backgroundPdfPath,
    String? coverImagePath,
  }) async {
    final doc = NoteDocument.nuovo(
      titolo: titolo,
      formato: formato,
      sfondo: sfondo,
    );
    doc.backgroundImagePath = backgroundImagePath;
    doc.backgroundImageCrop = backgroundImageCrop;
    doc.backgroundImageGrain = backgroundImageGrain;
    doc.backgroundPdfPath = backgroundPdfPath;
    doc.coloreSfondoCustom = coloreSfondoCustom;
    doc.coverImagePath = coverImagePath;
    await _applyBackgroundPageDimensions(doc);
    if (_disposed) return doc;
    await _saveDocument(doc);
    if (_disposed) return doc;
    _openDocuments.add(doc);
    _activeDocumentId = doc.id;
    _showHome = false;
    _notifyListeners();
    return doc;
  }

  Future<void> _applyBackgroundPageDimensions(NoteDocument doc) async {
    final backgroundPath = doc.backgroundPdfPath ?? doc.backgroundImagePath;
    if (backgroundPath == null || backgroundPath.isEmpty) return;

    final size = await _measureBackgroundSize(backgroundPath);
    if (size == null) return;

    final wasInfinito = doc.formato == CanvasFormato.infinito;

    doc.formato = size.width >= size.height
        ? CanvasFormato.a4Orizzontale
        : CanvasFormato.a4;
    doc.larghezzaPagina = _pageWidthForAspect(size);
    doc.altezzaPagina = _pageHeightForAspect(size);

    if (wasInfinito && doc.formato != CanvasFormato.infinito) {
      for (final b in doc.bolle) {
        if (b.posizione == const Offset(200000, 200000)) {
          b.posizione = const Offset(90, 100);
        }
      }
    }

    if (doc.backgroundPdfPath != null) {
      final pageCount = await _pdfPageCount(backgroundPath);
      if (pageCount > 1) {
        doc.pagine = [
          for (int i = 0; i < pageCount; i++) Offset(0, i.toDouble()),
        ];
      } else {
        doc.pagine = [const Offset(0, 0)];
      }
    } else {
      doc.pagine = [const Offset(0, 0)];
    }
    doc.paginaAttiva = doc.pagine.first;
  }

  Future<Size?> _measureBackgroundSize(String path) async {
    final lower = path.toLowerCase();
    try {
      if (lower.endsWith('.pdf')) {
        final pdf = await pdfx.PdfDocument.openFile(path);
        try {
          final page = await pdf.getPage(1);
          try {
            return Size(page.width.toDouble(), page.height.toDouble());
          } finally {
            await page.close();
          }
        } finally {
          await pdf.close();
        }
      }

      final file = File(path);
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      try {
        final frame = await codec.getNextFrame();
        try {
          return Size(
            frame.image.width.toDouble(),
            frame.image.height.toDouble(),
          );
        } finally {
          frame.image.dispose();
        }
      } finally {
        codec.dispose();
      }
    } catch (_) {
      return null;
    }
  }

  Future<int> _pdfPageCount(String path) async {
    try {
      final pdf = await pdfx.PdfDocument.openFile(path);
      try {
        return pdf.pagesCount;
      } finally {
        await pdf.close();
      }
    } catch (_) {
      return 1;
    }
  }

  double _pageWidthForAspect(Size size) {
    final ratio = size.width / size.height;
    if (ratio >= 1) {
      return NoteDocument.a4OrizzontaleSize.height * ratio;
    }
    return NoteDocument.a4Size.width;
  }

  double _pageHeightForAspect(Size size) {
    final ratio = size.width / size.height;
    if (ratio >= 1) {
      return NoteDocument.a4OrizzontaleSize.height;
    }
    return NoteDocument.a4Size.width / ratio;
  }

  Future<void> openDocument(NoteDocument doc) async {
    if (!_openDocuments.any((d) => d.id == doc.id)) {
      _openDocuments.add(doc);
    }
    _activeDocumentId = doc.id;
    _showHome = false;
    _notifyListeners();
  }

  void switchTo(String id) {
    if (_openDocuments.any((d) => d.id == id)) {
      _activeDocumentId = id;
      _showHome = false;
      _notifyListeners();
    }
  }

  Future<void> closeTab(String id) async {
    NoteDocument? doc;
    for (final d in _openDocuments) {
      if (d.id == id) {
        doc = d;
        break;
      }
    }
    _cancelTimers(id);
    if (doc != null) await _saveDocument(doc);
    if (_disposed) return;
    _openDocuments.removeWhere((d) => d.id == id);
    if (_activeDocumentId == id) {
      _activeDocumentId = _openDocuments.isNotEmpty
          ? _openDocuments.last.id
          : null;
      if (_openDocuments.isEmpty) _showHome = true;
    }
    _notifyListeners();
  }

  void scheduleAutoSave(NoteDocument doc) {
    final id = doc.id;
    _saveTimers.remove(id)?.cancel();
    late final Timer saveTimer;
    saveTimer = Timer(const Duration(milliseconds: 1200), () {
      if (identical(_saveTimers[id], saveTimer)) _saveTimers.remove(id);
      if (!_disposed) unawaited(_saveFromTimer(doc));
    });
    _saveTimers[id] = saveTimer;

    final generation = (_driveGeneration[id] ?? 0) + 1;
    _driveGeneration[id] = generation;
    _driveSyncTimers.remove(id)?.cancel();
    if (doc.driveFileId == null || !isDriveConnected) return;

    late final Timer driveTimer;
    driveTimer = Timer(const Duration(seconds: 2), () async {
      if (identical(_driveSyncTimers[id], driveTimer)) {
        _driveSyncTimers.remove(id);
      }
      if (_disposed || _driveGeneration[id] != generation) return;
      try {
        final result = await driveSync.uploadDocument(doc);
        if (_disposed || _driveGeneration[id] != generation) return;
        driveStatusMessage = result.message;
        driveQuotaWarning = result.quotaExceeded;
        if (result.success) await _saveDocument(doc);
      } catch (e) {
        if (!_disposed && _driveGeneration[id] == generation) {
          driveStatusMessage = 'Errore sincronizzazione: $e';
        }
      }
      if (!_disposed && _driveGeneration[id] == generation) {
        _notifyListeners();
      }
    });
    _driveSyncTimers[id] = driveTimer;
  }

  Future<void> saveNow(NoteDocument doc) async {
    _saveTimers.remove(doc.id)?.cancel();
    _driveSyncTimers.remove(doc.id)?.cancel();
    _driveGeneration[doc.id] = (_driveGeneration[doc.id] ?? 0) + 1;
    await _saveDocument(doc);
    if (_disposed) return;
    if (!_disposed && doc.driveFileId != null && isDriveConnected) {
      await driveSync.uploadDocument(doc);
    }
  }

  Future<void> saveAllOpen() async {
    for (final doc in _openDocuments) {
      await saveNow(doc);
    }
  }

  Future<void> deleteFromLibrary(String id) async {
    _cancelTimers(id);
    try {
      await _saveJobs[id];
    } catch (_) {
      // Deletion still proceeds when an earlier save failed.
    }
    if (_disposed) return;
    await NoteStorage.elimina(id);
    if (_disposed) return;
    _openDocuments.removeWhere((d) => d.id == id);
    if (_activeDocumentId == id) {
      _activeDocumentId = _openDocuments.isNotEmpty
          ? _openDocuments.last.id
          : null;
      if (_openDocuments.isEmpty) _showHome = true;
    }
    _notifyListeners();
  }

  void renameDocument(NoteDocument doc, String titolo) {
    doc.titolo = titolo.trim().isEmpty ? 'Senza titolo' : titolo.trim();
    scheduleAutoSave(doc);
    _notifyListeners();
  }

  void goHome() {
    _showHome = true;
    _notifyListeners();
  }

  void goToEditor() {
    if (_openDocuments.isNotEmpty) {
      _activeDocumentId ??= _openDocuments.first.id;
      _showHome = false;
      _notifyListeners();
    }
  }

  Future<void> setGesturesEnabled(bool value) async {
    gesturesEnabled = value;
    _notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('gesturesEnabled', value);
    } catch (_) {}
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    appThemeMode = mode;
    _notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('appThemeMode', mode.name);
    } catch (_) {}
  }

  Future<void> setAppLocale(Locale? locale) async {
    appLocale = locale;
    _notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      if (locale == null) {
        await prefs.remove('appLanguageCode');
      } else {
        await prefs.setString('appLanguageCode', locale.languageCode);
      }
    } catch (_) {}
  }

  Future<void> setSmartShapesEnabled(bool value) async {
    smartShapesEnabled = value;
    _notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('smartShapesEnabled', value);
    } catch (_) {}
  }

  Future<void> setSmartShapesFilled(bool value) async {
    smartShapesFilled = value;
    _notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('smartShapesFilled', value);
    } catch (_) {}
  }

  void _ensureValidLastUsedPerList() {
    for (final def in defaultToolListDefinitions) {
      final listTools = customToolLists[def.id] ?? def.defaultTools;
      final current = lastUsedToolInList[def.id];
      if (current == null || !listTools.contains(current)) {
        lastUsedToolInList[def.id] = listTools.contains(def.defaultMostUseful)
            ? def.defaultMostUseful
            : listTools.first;
      }
    }
  }

  List<ToolbarToolId> toolsForList(String listId) {
    final base = customToolLists[listId] ?? const <ToolbarToolId>[];
    return sortToolsForList(
      tools: base,
      mode: toolListOrderMode,
      recencyOrder: toolRecencyOrder,
    );
  }

  ToolbarToolId lastUsedForList(String listId) {
    final listTools = customToolLists[listId] ?? const <ToolbarToolId>[];
    final current = lastUsedToolInList[listId];
    if (current != null && listTools.contains(current)) return current;
    return listTools.first;
  }

  String listIdForTool(ToolbarToolId tool) {
    for (final entry in customToolLists.entries) {
      if (entry.value.contains(tool)) return entry.key;
    }
    return defaultToolListDefinitions.first.id;
  }

  Future<void> setToolListOrderMode(ToolListOrderMode mode) async {
    toolListOrderMode = mode;
    _notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('toolListOrderMode', mode.name);
    } catch (_) {}
  }

  void recordToolUsed(ToolbarToolId tool) {
    final listId = listIdForTool(tool);
    lastUsedToolInList[listId] = tool;
    toolRecencyOrder.remove(tool);
    toolRecencyOrder.insert(0, tool);
    _notifyListeners();
    _saveToolPrefs();
  }

  void recordStrumentoUsed(Strumento strumento) {
    final id = toolIdFromStrumento(strumento);
    if (id != null) {
      recordToolUsed(id);
    }
  }

  bool moveCustomTool({
    required ToolbarToolId tool,
    required String targetListId,
    required int targetIndex,
  }) {
    final sourceListId = listIdForTool(tool);
    final sourceList = customToolLists[sourceListId];
    final targetList = customToolLists[targetListId];
    if (sourceList == null || targetList == null) return false;

    final sourceIndex = sourceList.indexOf(tool);
    if (sourceIndex < 0) return false;

    // impedisce di svuotare completamente una lista
    if (sourceListId != targetListId && sourceList.length <= 1) {
      return false;
    }

    int insertIndex = targetIndex.clamp(0, targetList.length);
    if (sourceListId == targetListId) {
      sourceList.removeAt(sourceIndex);
      if (sourceIndex < insertIndex) {
        insertIndex -= 1;
      }
      insertIndex = insertIndex.clamp(0, sourceList.length);
      sourceList.insert(insertIndex, tool);
    } else {
      sourceList.removeAt(sourceIndex);
      targetList.insert(insertIndex, tool);
    }

    _ensureValidLastUsedPerList();
    _notifyListeners();
    _saveToolPrefs();
    return true;
  }

  Future<void> resetCustomToolLists() async {
    customToolLists = defaultCustomToolLists();
    lastUsedToolInList = defaultLastUsedTools();
    _ensureValidLastUsedPerList();
    _notifyListeners();
    await _saveToolPrefs();
  }

  Future<void> _saveToolPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final customEncoded = jsonEncode({
        for (final entry in customToolLists.entries)
          entry.key: entry.value.map((e) => e.name).toList(),
      });
      final lastUsedEncoded = jsonEncode({
        for (final entry in lastUsedToolInList.entries)
          entry.key: entry.value.name,
      });
      await prefs.setString('customToolLists', customEncoded);
      await prefs.setString('lastUsedToolInList', lastUsedEncoded);
      await prefs.setStringList(
        'toolRecencyOrder',
        toolRecencyOrder.map((e) => e.name).toList(),
      );
    } catch (_) {}
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final timer in _saveTimers.values) {
      timer.cancel();
    }
    for (final timer in _driveSyncTimers.values) {
      timer.cancel();
    }
    _saveTimers.clear();
    _driveSyncTimers.clear();
    driveSync.dispose();
    super.dispose();
  }
}
