import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import '../widgets/rename_dialog.dart';
import '../widgets/crop_painter.dart';
import '../services/note_storage.dart';
import '../l10n/app_localizations.dart';
import '../models/note_document.dart';
import '../services/document_session.dart';
import '../services/google_drive_sync_service.dart';
import '../widgets/create_document_dialog.dart';
import 'package:share_plus/share_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';

class HomeScreen extends StatefulWidget {
  final DocumentSession session;

  const HomeScreen({super.key, required this.session});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<NoteDocument> _library = [];
  bool _loading = true;
  final Set<String> _selectedDocs = {};
  String _folderFilter = 'Tutte';
  bool _showDriveMenu = false;

  bool get _isSelectionMode => _selectedDocs.isNotEmpty;

  List<String> get _folderPaths {
    final paths = <String>{};
    for (final folder in _library.map((d) => d.cartella).whereType<String>()) {
      var current = '';
      for (final segment
          in folder.split('/').where((part) => part.trim().isNotEmpty)) {
        current = current.isEmpty
            ? segment.trim()
            : '$current/${segment.trim()}';
        paths.add(current);
      }
    }
    return paths.toList()..sort();
  }

  String? _normalizeFolder(String value) {
    final parts = value
        .replaceAll('\\', '/')
        .split('/')
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty && p != '.' && p != '..')
        .toList();
    return parts.isEmpty ? null : parts.join('/');
  }

  @override
  void initState() {
    super.initState();
    widget.session.addListener(_onSessionUpdated);
    _reload();
  }

  @override
  void dispose() {
    widget.session.removeListener(_onSessionUpdated);
    super.dispose();
  }

  void _onSessionUpdated() {
    if (!mounted) return;
    if (!widget.session.isDriveConnected && _showDriveMenu) {
      _showDriveMenu = false;
    }
    setState(() {});
  }

  Future<void> _reload() async {
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      final docs = await widget.session.loadLibrary();
      if (mounted) {
        setState(() {
          _library = docs;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Impossibile caricare i documenti: $e')),
        );
      }
    }
  }

  void _toggleSelection(String id) {
    setState(() {
      if (_selectedDocs.contains(id)) {
        _selectedDocs.remove(id);
      } else {
        _selectedDocs.add(id);
      }
    });
  }

  void _showSharingProgress() {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 20),
          content: Row(
            children: [
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              SizedBox(width: 12),
              Text('Preparazione della condivisione\u2026'),
            ],
          ),
        ),
      );
  }

  void _hideSharingProgress() {
    if (mounted) ScaffoldMessenger.of(context).hideCurrentSnackBar();
  }

  Future<void> _deleteSelected() async {
    final count = _selectedDocs.length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Elimina documenti'),
        content: Text(
          'Eliminare $count documenti? L\'azione non è reversibile.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Elimina'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    for (final id in _selectedDocs) {
      await widget.session.deleteFromLibrary(id);
    }
    if (!mounted) return;
    setState(() => _selectedDocs.clear());
    await _reload();
  }

  Future<void> _exportSelectedPdf() async {
    var sharingProgressVisible = false;
    try {
      final paths = <String>[];
      for (final doc in _library.where((d) => _selectedDocs.contains(d.id))) {
        final order = await _choosePdfPageOrder(doc);
        if (order == null) return;
        if (!sharingProgressVisible) {
          _showSharingProgress();
          sharingProgressVisible = true;
        }
        paths.add(await NoteStorage.exportPdf(doc, pageOrder: order));
      }
      await Share.shareXFiles(paths.map((p) => XFile(p)).toList());
      if (mounted) setState(() => _selectedDocs.clear());
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Errore esportazione: $e')));
      }
    } finally {
      if (sharingProgressVisible) _hideSharingProgress();
    }
  }

  Future<void> _exportSelectedBnote() async {
    try {
      _showSharingProgress();
      final paths = <String>[];
      for (final doc in _library.where((d) => _selectedDocs.contains(d.id))) {
        paths.add(await NoteStorage.exportBnote(doc));
      }
      await Share.shareXFiles(paths.map((p) => XFile(p)).toList());
      if (mounted) setState(() => _selectedDocs.clear());
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Errore esportazione: $e')));
      }
    } finally {
      _hideSharingProgress();
    }
  }

  Future<void> _createNew() async {
    final result = await showCreateDocumentDialog(context);
    if (result == null || !mounted) return;
    await widget.session.createDocument(
      titolo: result.titolo,
      formato: result.formato,
      sfondo: result.sfondo,
      coloreSfondoCustom: result.coloreSfondoCustom,
      backgroundImagePath: result.backgroundImagePath,
      backgroundImageCrop: result.backgroundImageCrop,
      backgroundImageGrain: result.backgroundImageGrain,
      backgroundPdfPath: result.backgroundPdfPath,
      coverImagePath: result.coverImagePath,
    );
    if (mounted) setState(() {});
  }

  Future<void> _showToolPreferenceScope() async {
    final selected = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Preferenze strumenti'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RadioGroup<bool>(
              groupValue: widget.session.toolPrefsPerDocument,
              onChanged: (value) => Navigator.pop(ctx, value),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  RadioListTile<bool>(
                    value: false,
                    title: Text('Indipendenti dal progetto'),
                    subtitle: Text('Configurazione unica globale'),
                  ),
                  RadioListTile<bool>(
                    value: true,
                    title: Text('Dipendenti dal progetto'),
                    subtitle: Text(
                      'Ogni documento conserva la propria configurazione',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Chiudi'),
          ),
        ],
      ),
    );
    if (selected != null && mounted) {
      await widget.session.setToolPrefsPerDocument(selected);
    }
  }

  Future<void> _moveSelectedToFolder() async {
    var folderName = _folderFilter == 'Tutte' ? '' : _folderFilter;
    final existingFolders = _folderPaths;

    final folder = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sposta in cartella'),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  initialValue: folderName,
                  onChanged: (value) => folderName = value,
                  autofocus: true,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    labelText: 'Percorso cartella',
                    hintText: 'Es. Universita/Esami/Analisi',
                  ),
                ),
                if (existingFolders.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Cartelle esistenti:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: existingFolders.length,
                    itemBuilder: (context, index) {
                      final f = existingFolders[index];
                      return ListTile(
                        leading: const Icon(Icons.folder_outlined),
                        title: Text(f),
                        onTap: () => Navigator.pop(ctx, f),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, folderName),
            child: const Text('Salva'),
          ),
        ],
      ),
    );
    if (!mounted || folder == null || folder.trim().isEmpty) return;
    for (final doc in _library.where((d) => _selectedDocs.contains(d.id))) {
      doc.cartella = _normalizeFolder(folder);
      await widget.session.saveNow(doc);
    }
    await _reload();
  }

  Future<void> _open(NoteDocument doc) async {
    await widget.session.openDocument(doc);
    if (mounted) setState(() {});
  }

  Future<void> _delete(NoteDocument doc) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Elimina documento'),
        content: Text(
          'Eliminare "${doc.titolo}"? L\'azione non è reversibile.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Elimina'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await widget.session.deleteFromLibrary(doc.id);
    await _reload();
  }

  Future<void> _changeCover(NoteDocument doc) async {
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
        maxHeight: 800,
      );
      if (file == null || !mounted) return;

      final croppedPath = await showDialog<String>(
        context: context,
        builder: (_) => _CoverCropDialog(imagePath: file.path, docId: doc.id),
      );
      if (croppedPath == null || !mounted) return;
      try {
        doc.coverImagePath = await NoteStorage.salvaAssetPermanente(
          croppedPath,
        );
      } finally {
        final temporaryFile = File(croppedPath);
        if (await temporaryFile.exists()) {
          await temporaryFile.parent.delete(recursive: true);
        }
      }
      if (!mounted) return;
      await widget.session.saveNow(doc);
      await _reload();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Impossibile cambiare la cover: $e')),
        );
      }
    }
  }

  Future<void> _rename(NoteDocument doc) async {
    final nuovo = await showRenameDialog(
      context,
      title: 'Rinomina',
      initialValue: doc.titolo,
    );
    if (nuovo == null || !mounted) return;
    widget.session.renameDocument(doc, nuovo);
    await _reload();
  }

  Future<void> _exportPdf(NoteDocument doc) async {
    var sharingProgressVisible = false;
    try {
      final order = await _choosePdfPageOrder(doc);
      if (order == null) return;
      _showSharingProgress();
      sharingProgressVisible = true;
      final path = await NoteStorage.exportPdf(doc, pageOrder: order);
      await Share.shareXFiles([XFile(path)]);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Errore esportazione PDF: $e')));
      }
    } finally {
      if (sharingProgressVisible) _hideSharingProgress();
    }
  }

  Future<List<Offset>?> _choosePdfPageOrder(NoteDocument doc) async {
    final order = List<Offset>.from(doc.pagine)
      ..sort(
        (a, b) => a.dy != b.dy ? a.dy.compareTo(b.dy) : a.dx.compareTo(b.dx),
      );
    if (doc.formato == CanvasFormato.infinito || order.length < 2) return order;
    return showDialog<List<Offset>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Ordine pagine PDF'),
          content: SizedBox(
            width: 520,
            height: 420,
            child: ReorderableListView.builder(
              itemCount: order.length,
              onReorderItem: (oldIndex, newIndex) {
                setDialogState(() {
                  final item = order.removeAt(oldIndex);
                  order.insert(newIndex, item);
                });
              },
              itemBuilder: (context, index) {
                final page = order[index];
                return ListTile(
                  key: ValueKey('${page.dx}:${page.dy}'),
                  leading: SizedBox(
                    width: 46,
                    height: 62,
                    child: CustomPaint(
                      painter: _PageThumbnailPainter(document: doc, page: page),
                    ),
                  ),
                  title: Text('Pagina ${index + 1}'),
                  subtitle: Text(
                    'Riga ${page.dy.toInt() + 1}, colonna ${page.dx.toInt() + 1}',
                  ),
                  trailing: const Icon(Icons.drag_handle),
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annulla'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, List.of(order)),
              child: const Text('Esporta'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportBnote(NoteDocument doc) async {
    try {
      _showSharingProgress();
      final path = await NoteStorage.exportBnote(doc);
      await Share.shareXFiles([XFile(path)]);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Errore esportazione: $e')));
      }
    } finally {
      _hideSharingProgress();
    }
  }

  Future<void> _saveToFile(NoteDocument doc, {required bool pdf}) async {
    try {
      final pageOrder = pdf ? await _choosePdfPageOrder(doc) : null;
      if (pdf && pageOrder == null) return;
      final sourcePath = pdf
          ? await NoteStorage.exportPdf(doc, pageOrder: pageOrder)
          : await NoteStorage.exportBnote(doc);

      final bytes = await File(sourcePath).readAsBytes();
      final ext = pdf ? 'pdf' : 'bnote';
      final safeName = doc.titolo.replaceAll(RegExp(r'[^\w\s-]'), '_');

      final savedPath = await FilePicker.platform.saveFile(
        dialogTitle: 'Salva $ext',
        fileName: '$safeName.$ext',
        bytes: bytes,
      );

      if (mounted && savedPath != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('File salvato')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Errore salvataggio: $e')));
      }
    }
  }

  Future<void> _importBnote() async {
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.any);
      if (result == null || result.files.isEmpty) return;

      final path = result.files.first.path;
      if (path == null) return;

      if (!path.toLowerCase().endsWith('.bnote')) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Seleziona solo file .bnote')),
          );
        }
        return;
      }

      final imported = await NoteStorage.importBnote(path);
      if (imported == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Impossibile importare il file')),
          );
        }
        return;
      }

      await NoteStorage.salva(imported);
      await _reload();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Documento importato con successo')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Errore importazione: $e')));
      }
    }
  }

  void _toggleThemeMode() {
    final next = Theme.of(context).brightness == Brightness.dark
        ? ThemeMode.light
        : ThemeMode.dark;
    widget.session.setThemeMode(next);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.surfaceContainerHighest,
      appBar: _isSelectionMode
          ? AppBar(
              leading: IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => setState(() => _selectedDocs.clear()),
              ),
              title: Text(l10n.selectedCount(_selectedDocs.length)),
              backgroundColor: colorScheme.primaryContainer,
              foregroundColor: colorScheme.onPrimaryContainer,
              actions: [
                PopupMenuButton<String>(
                  tooltip: 'File',
                  icon: const Icon(Icons.folder_open_outlined),
                  onSelected: (value) {
                    if (value == 'tool_prefs') _showToolPreferenceScope();
                    if (value == 'settings') {
                      Navigator.of(context).pushNamed('/settings');
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: 'tool_prefs',
                      child: Text(l10n.toolPreferences),
                    ),
                    PopupMenuItem(
                      value: 'settings',
                      child: Text(l10n.appSettings),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.create_new_folder_outlined),
                  tooltip: 'Sposta in cartella',
                  onPressed: _moveSelectedToFolder,
                ),
                IconButton(
                  icon: const Icon(Icons.picture_as_pdf),
                  tooltip: 'Condividi PDF',
                  onPressed: _exportSelectedPdf,
                ),
                IconButton(
                  icon: const Icon(Icons.share),
                  tooltip: 'Condividi BNote',
                  onPressed: _exportSelectedBnote,
                ),
                IconButton(
                  icon: const Icon(Icons.delete),
                  tooltip: 'Elimina',
                  onPressed: _deleteSelected,
                ),
              ],
            )
          : AppBar(
              title: Text(
                l10n.homeTitle,
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              centerTitle: true,
              backgroundColor: colorScheme.surface,
              surfaceTintColor: colorScheme.surfaceTint,
              elevation: 0,
              actions: [
                IconButton(
                  onPressed: () => Navigator.of(context).pushNamed('/settings'),
                  icon: const Icon(Icons.settings_outlined),
                  tooltip: l10n.appSettings,
                ),
                IconButton(
                  onPressed: _toggleThemeMode,
                  icon: Icon(
                    Theme.of(context).brightness == Brightness.dark
                        ? Icons.light_mode_outlined
                        : Icons.dark_mode_outlined,
                  ),
                  tooltip: l10n.appThemeTooltip,
                ),
                IconButton(
                  onPressed: _createNew,
                  icon: const Icon(Icons.add_circle_outline),
                  tooltip: l10n.newDocument,
                ),
                IconButton(
                  onPressed: _importBnote,
                  icon: const Icon(Icons.file_download_outlined),
                  tooltip: l10n.importBnote,
                ),
              ],
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (widget.session.isDriveConnected && !_isSelectionMode)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<bool>(
                        segments: [
                          ButtonSegment(
                            value: false,
                            icon: const Icon(Icons.folder_outlined, size: 18),
                            label: Text(l10n.device(_library.length)),
                          ),
                          ButtonSegment(
                            value: true,
                            icon: const Icon(Icons.cloud_outlined, size: 18),
                            label: Text(
                              l10n.googleDriveCount(
                                widget.session.driveBnoteFiles.length,
                              ),
                            ),
                          ),
                        ],
                        selected: {_showDriveMenu},
                        onSelectionChanged: (s) {
                          setState(() => _showDriveMenu = s.first);
                        },
                      ),
                    ),
                  ),
                Expanded(
                  child: _showDriveMenu && widget.session.isDriveConnected
                      ? _buildDriveFilesBody(colorScheme)
                      : _library.isEmpty
                      ? _emptyState()
                      : RefreshIndicator(
                          onRefresh: _reload,
                          child: ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  ChoiceChip(
                                    label: Text(l10n.allFolders),
                                    selected: _folderFilter == 'Tutte',
                                    onSelected: (_) =>
                                        setState(() => _folderFilter = 'Tutte'),
                                  ),
                                  ..._folderPaths.map(
                                    (f) => ChoiceChip(
                                      label: Text(f.replaceAll('/', '  /  ')),
                                      selected: _folderFilter == f,
                                      onSelected: (_) =>
                                          setState(() => _folderFilter = f),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              ..._library
                                  .where(
                                    (d) =>
                                        _folderFilter == 'Tutte' ||
                                        d.cartella == _folderFilter,
                                  )
                                  .map((doc) {
                                    return Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 12,
                                      ),
                                      child: _DocumentTile(
                                        document: doc,
                                        isSelected: _selectedDocs.contains(
                                          doc.id,
                                        ),
                                        isSelectionMode: _isSelectionMode,
                                        canUploadToDrive:
                                            widget.session.isDriveConnected,
                                        onTap: () {
                                          if (_isSelectionMode) {
                                            _toggleSelection(doc.id);
                                          } else {
                                            _open(doc);
                                          }
                                        },
                                        onLongPress: () {
                                          if (!_isSelectionMode) {
                                            _toggleSelection(doc.id);
                                          }
                                        },
                                        onRename: () => _rename(doc),
                                        onDelete: () => _delete(doc),
                                        onExportPdf: () => _exportPdf(doc),
                                        onExportBnote: () => _exportBnote(doc),
                                        onSavePdf: () =>
                                            _saveToFile(doc, pdf: true),
                                        onSaveBnote: () =>
                                            _saveToFile(doc, pdf: false),
                                        onUploadToDrive: () async {
                                          await widget.session
                                              .uploadSingleToDrive(doc);
                                          await _reload();
                                          if (context.mounted &&
                                              widget
                                                      .session
                                                      .driveStatusMessage !=
                                                  null) {
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  widget
                                                      .session
                                                      .driveStatusMessage!,
                                                ),
                                              ),
                                            );
                                          }
                                        },
                                        onMoveFolder: () async {
                                          var folderName = doc.cartella ?? '';
                                          final folder = await showDialog<String>(
                                            context: context,
                                            builder: (ctx) => AlertDialog(
                                              title: const Text(
                                                'Sposta in cartella',
                                              ),
                                              content: TextFormField(
                                                initialValue: folderName,
                                                onChanged: (value) =>
                                                    folderName = value,
                                                autofocus: true,
                                                decoration:
                                                    const InputDecoration(
                                                      border:
                                                          OutlineInputBorder(),
                                                    ),
                                              ),
                                              actions: [
                                                TextButton(
                                                  onPressed: () =>
                                                      Navigator.pop(ctx),
                                                  child: const Text('Annulla'),
                                                ),
                                                FilledButton(
                                                  onPressed: () =>
                                                      Navigator.pop(
                                                        ctx,
                                                        folderName,
                                                      ),
                                                  child: const Text('Salva'),
                                                ),
                                              ],
                                            ),
                                          );
                                          if (folder == null || !mounted) {
                                            return;
                                          }
                                          doc.cartella = _normalizeFolder(
                                            folder,
                                          );
                                          await widget.session.saveNow(doc);
                                          await _reload();
                                        },
                                        onChangeCover: () => _changeCover(doc),
                                      ),
                                    );
                                  }),
                            ],
                          ),
                        ),
                ),
              ],
            ),
    );
  }

  Widget _buildDriveFilesBody(ColorScheme colorScheme) {
    final files = widget.session.driveBnoteFiles;
    if (widget.session.driveLoadingFiles && files.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    return RefreshIndicator(
      onRefresh: widget.session.refreshDriveBnoteFiles,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Icon(
                Icons.folder_shared_outlined,
                size: 18,
                color: colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  AppLocalizations.of(context).driveFilesTitle,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              IconButton(
                tooltip: AppLocalizations.of(context).refreshDrive,
                onPressed: widget.session.driveLoadingFiles
                    ? null
                    : widget.session.refreshDriveBnoteFiles,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (files.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 48),
              child: Center(
                child: Text(
                  AppLocalizations.of(context).noDriveFiles,
                  style: TextStyle(color: colorScheme.onSurfaceVariant),
                ),
              ),
            )
          else
            for (final entry in files) _buildDriveFileCard(colorScheme, entry),
        ],
      ),
    );
  }

  Widget _buildDriveFileCard(ColorScheme colorScheme, DriveBnoteEntry entry) {
    final localMatch = _library.where(
      (d) =>
          d.driveFileId == entry.fileId ||
          (entry.bubbleNotesDocId != null && d.id == entry.bubbleNotesDocId),
    );
    final localDoc = localMatch.isNotEmpty ? localMatch.first : null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        elevation: 0,
        color: colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: colorScheme.primaryContainer,
            child: Icon(
              localDoc != null
                  ? Icons.cloud_done_outlined
                  : Icons.cloud_download_outlined,
              color: colorScheme.onPrimaryContainer,
            ),
          ),
          title: Text(
            entry.displayTitle,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            localDoc != null
                ? 'Sincronizzato sul dispositivo · ogni modifica aggiorna Drive'
                : 'Su Google Drive · tocca per scaricare',
            style: TextStyle(fontSize: 12, color: colorScheme.onSurfaceVariant),
          ),
          trailing: FilledButton.tonalIcon(
            onPressed: widget.session.driveBusy
                ? null
                : () async {
                    if (localDoc != null) {
                      await _open(localDoc);
                      return;
                    }
                    final downloaded = await widget.session.downloadDriveBnote(
                      entry,
                    );
                    await _reload();
                    if (downloaded != null && mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            '${entry.name} scaricato e collegato a Drive',
                          ),
                        ),
                      );
                    }
                  },
            icon: Icon(
              localDoc != null ? Icons.open_in_new : Icons.download,
              size: 18,
            ),
            label: Text(localDoc != null ? 'Apri' : 'Scarica'),
          ),
        ),
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Image.asset('assets/app_logo.png', width: 176, height: 176),
          const SizedBox(height: 24),
          Text(
            AppLocalizations.of(context).emptyDocumentList,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            AppLocalizations.of(context).emptyDocumentHint,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _DocumentTile extends StatelessWidget {
  final NoteDocument document;
  final bool isSelected;
  final bool isSelectionMode;
  final bool canUploadToDrive;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onRename;
  final VoidCallback onDelete;
  final VoidCallback onExportPdf;
  final VoidCallback onExportBnote;
  final VoidCallback onSavePdf;
  final VoidCallback onSaveBnote;
  final VoidCallback onUploadToDrive;
  final VoidCallback onMoveFolder;
  final VoidCallback onChangeCover;

  const _DocumentTile({
    required this.document,
    required this.isSelected,
    required this.isSelectionMode,
    required this.canUploadToDrive,
    required this.onTap,
    required this.onLongPress,
    required this.onRename,
    required this.onDelete,
    required this.onExportPdf,
    required this.onExportBnote,
    required this.onSavePdf,
    required this.onSaveBnote,
    required this.onUploadToDrive,
    required this.onMoveFolder,
    required this.onChangeCover,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final formato = document.formato.label;
    final data = _formatDate(document.aggiornatoIl);

    return Card(
      elevation: isSelected ? 2 : 0,
      color: isSelected ? colorScheme.primaryContainer : colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: isSelected
            ? BorderSide(color: colorScheme.primary, width: 2)
            : BorderSide(color: colorScheme.outlineVariant, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              if (isSelectionMode)
                Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Icon(
                    isSelected
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    color: isSelected
                        ? colorScheme.primary
                        : colorScheme.outline,
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: 48,
                      height: 48,
                      child: document.coverImagePath != null
                          ? Image.file(
                              File(document.coverImagePath!),
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                color: colorScheme.secondaryContainer,
                                child: Icon(
                                  !document.formato.isInfinito
                                      ? Icons.description_outlined
                                      : Icons.all_inclusive,
                                  color: colorScheme.onSecondaryContainer,
                                ),
                              ),
                            )
                          : Container(
                              color: colorScheme.secondaryContainer,
                              child: Icon(
                                !document.formato.isInfinito
                                    ? Icons.description_outlined
                                    : Icons.all_inclusive,
                                color: colorScheme.onSecondaryContainer,
                              ),
                            ),
                    ),
                  ),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      document.titolo,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                        color: isSelected
                            ? colorScheme.onPrimaryContainer
                            : colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$formato · $data',
                      style: TextStyle(
                        fontSize: 13,
                        color: isSelected
                            ? colorScheme.onPrimaryContainer.withValues(
                                alpha: 0.8,
                              )
                            : colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (document.driveFileId != null)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Tooltip(
                    message: 'Sincronizzato con Google Drive',
                    child: Icon(
                      Icons.cloud_done_outlined,
                      size: 18,
                      color: colorScheme.primary,
                    ),
                  ),
                ),
              if (!isSelectionMode)
                PopupMenuButton<String>(
                  icon: Icon(
                    Icons.more_vert,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  onSelected: (v) {
                    switch (v) {
                      case 'rename':
                        onRename();
                      case 'folder':
                        onMoveFolder();
                      case 'cover':
                        onChangeCover();
                      case 'delete':
                        onDelete();
                      case 'export_pdf':
                        onExportPdf();
                      case 'export_bnote':
                        onExportBnote();
                      case 'save_pdf':
                        onSavePdf();
                      case 'save_bnote':
                        onSaveBnote();
                      case 'upload_drive':
                        onUploadToDrive();
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'rename',
                      child: Text('Rinomina'),
                    ),
                    const PopupMenuItem(
                      value: 'export_pdf',
                      child: Text('Condividi PDF'),
                    ),
                    const PopupMenuItem(
                      value: 'save_pdf',
                      child: Text('Salva PDF su file'),
                    ),
                    const PopupMenuItem(
                      value: 'export_bnote',
                      child: Text('Condividi .bnote'),
                    ),
                    const PopupMenuItem(
                      value: 'save_bnote',
                      child: Text('Salva .bnote su file'),
                    ),
                    if (canUploadToDrive)
                      const PopupMenuItem(
                        value: 'upload_drive',
                        child: Text('Salva .bnote su Google Drive'),
                      ),
                    const PopupMenuDivider(),
                    const PopupMenuItem(
                      value: 'folder',
                      child: Text('Cartella'),
                    ),
                    const PopupMenuItem(
                      value: 'cover',
                      child: Text('Cambia cover'),
                    ),
                    const PopupMenuDivider(),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Text('Elimina'),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final y = dt.year;
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$d/$m/$y $h:$min';
  }
}

class _CoverCropDialog extends StatefulWidget {
  final String imagePath;
  final String docId;
  const _CoverCropDialog({required this.imagePath, required this.docId});

  @override
  State<_CoverCropDialog> createState() => _CoverCropDialogState();
}

class _CoverCropDialogState extends State<_CoverCropDialog> {
  ui.Image? _image;
  double _zoom = 1.0;
  double _focusX = 0.5;
  double _focusY = 0.5;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  Future<void> _loadImage() async {
    ui.Codec? codec;
    try {
      final bytes = await File(widget.imagePath).readAsBytes();
      codec = await ui.instantiateImageCodec(bytes, targetWidth: 800);
      final frame = await codec.getNextFrame();
      if (mounted) {
        setState(() => _image = frame.image);
      } else {
        frame.image.dispose();
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Impossibile aprire la cover: $e')),
        );
      }
    } finally {
      codec?.dispose();
    }
  }

  Future<void> _confirm() async {
    if (_image == null) return;
    setState(() => _saving = true);

    try {
      final w = _image!.width.toDouble();
      final h = _image!.height.toDouble();
      const targetSize = 200.0; // px lato del quadrato salvato

      final cropSize = (w < h ? w : h) / _zoom;
      final left = ((w - cropSize) * _focusX).clamp(0.0, w - cropSize);
      final top = ((h - cropSize) * _focusY).clamp(0.0, h - cropSize);

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final src = Rect.fromLTWH(left, top, cropSize, cropSize);
      final dst = Rect.fromLTWH(0, 0, targetSize, targetSize);

      canvas.drawImageRect(
        _image!,
        src,
        dst,
        Paint()..filterQuality = FilterQuality.high,
      );

      final pic = recorder.endRecording();
      ui.Image? cropped;
      ByteData? byteData;
      try {
        cropped = await pic.toImage(targetSize.toInt(), targetSize.toInt());
        byteData = await cropped.toByteData(format: ui.ImageByteFormat.png);
      } finally {
        cropped?.dispose();
        pic.dispose();
      }

      if (byteData == null) {
        if (mounted) Navigator.pop(context);
        return;
      }

      final dir = await Directory.systemTemp.createTemp('cover_');
      final outPath = '${dir.path}/cover_${widget.docId}.png';
      await File(outPath).writeAsBytes(byteData.buffer.asUint8List());

      if (mounted) Navigator.pop(context, outPath);
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Errore salvataggio cover: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Ritaglia cover'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 200,
              height: 200,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: _image == null
                    ? const Center(child: CircularProgressIndicator())
                    : _CropPreview(
                        image: _image!,
                        zoom: _zoom,
                        focusX: _focusX,
                        focusY: _focusY,
                      ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Icon(Icons.zoom_in, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Slider(
                    value: _zoom,
                    min: 1.0,
                    max: 4.0,
                    onChanged: (v) => setState(() => _zoom = v),
                  ),
                ),
              ],
            ),
            Row(
              children: [
                const Icon(Icons.swap_horiz, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Slider(
                    value: _focusX,
                    min: 0.0,
                    max: 1.0,
                    onChanged: (v) => setState(() => _focusX = v),
                  ),
                ),
              ],
            ),
            Row(
              children: [
                const Icon(Icons.swap_vert, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Slider(
                    value: _focusY,
                    min: 0.0,
                    max: 1.0,
                    onChanged: (v) => setState(() => _focusY = v),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annulla'),
        ),
        FilledButton(
          onPressed: _saving ? null : _confirm,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Usa'),
        ),
      ],
    );
  }
}

class _CropPreview extends StatelessWidget {
  final ui.Image image;
  final double zoom;
  final double focusX;
  final double focusY;
  const _CropPreview({
    required this.image,
    required this.zoom,
    required this.focusX,
    required this.focusY,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: CropPainter(
        image: image,
        zoom: zoom,
        focusX: focusX,
        focusY: focusY,
      ),
    );
  }
}

class _PageThumbnailPainter extends CustomPainter {
  final NoteDocument document;
  final Offset page;
  const _PageThumbnailPainter({required this.document, required this.page});

  @override
  void paint(Canvas canvas, Size size) {
    final pageSize = document.pageSize;
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = Colors.white);
    canvas.drawRect(
      rect,
      Paint()
        ..color = Colors.blueGrey.shade300
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    final origin = Offset(
      page.dx * (pageSize.width + NoteDocument.gapPagine),
      page.dy * (pageSize.height + NoteDocument.gapPagine),
    );
    final sx = size.width / pageSize.width;
    final sy = size.height / pageSize.height;
    for (final bubble in document.bolle) {
      if (!(Offset(origin.dx, origin.dy) & pageSize).contains(bubble.centro)) {
        continue;
      }
      final r = Rect.fromLTWH(
        (bubble.posizione.dx - origin.dx) * sx,
        (bubble.posizione.dy - origin.dy) * sy,
        bubble.larghezza * sx,
        bubble.altezza * sy,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(2)),
        Paint()..color = const Color(0xFFDCE8F7),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(2)),
        Paint()
          ..color = const Color(0xFF7794B5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = .5,
      );
    }
  }

  @override
  bool shouldRepaint(_PageThumbnailPainter old) =>
      old.page != page || old.document != document;
}
