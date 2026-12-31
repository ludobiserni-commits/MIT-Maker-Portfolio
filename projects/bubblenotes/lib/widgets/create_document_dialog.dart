import 'dart:io';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'custom_color_circle.dart';
import 'crop_painter.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../l10n/app_localizations.dart';
import '../models/note_document.dart';
import '../services/note_storage.dart';
import 'color_wheel_dialog.dart';

class CreateDocumentDialog extends StatefulWidget {
  const CreateDocumentDialog({super.key});

  @override
  State<CreateDocumentDialog> createState() => _CreateDocumentDialogState();
}

class _CreateDocumentDialogState extends State<CreateDocumentDialog> {
  final _controller = TextEditingController();
  CanvasFormato _formato = CanvasFormato.infinito;
  SfondoDocumento _sfondo = SfondoDocumento.bianco;
  Color? _coloreSfondoCustom;
  String? _backgroundImagePath;
  String? _backgroundPdfPath;
  ui.Rect? _backgroundImageCrop;
  final double _backgroundImageGrain = 0.0;
  String? _coverImagePath;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pickBackgroundFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf'],
    );
    if (!mounted) return;
    if (result != null && result.files.isNotEmpty) {
      final path = result.files.first.path;
      final ext = result.files.first.extension?.toLowerCase();
      if (path != null && ext != null) {
        String? cropPath;
        if (ext != 'pdf') {
          final crop = await _showCropDialog(path);
          if (crop == null || !mounted) return;
          cropPath = await NoteStorage.salvaAssetPermanente(path);
          if (!mounted) return;
          setState(() => _backgroundImageCrop = crop);
        } else {
          cropPath = await NoteStorage.salvaAssetPermanente(path);
        }
        if (!mounted) return;
        setState(() {
          if (ext == 'pdf') {
            _backgroundPdfPath = cropPath;
            _backgroundImagePath = null;
          } else {
            _backgroundImagePath = cropPath;
            _backgroundPdfPath = null;
          }
          _sfondo = SfondoDocumento.bianco;
        });
      }
    }
  }

  Future<void> _pickCoverImage() async {
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
        maxHeight: 800,
      );
      if (file == null || !mounted) return;

      final croppedPath = await _showCoverCropDialog(file.path);
      if (croppedPath != null && mounted) {
        final stablePath = await NoteStorage.salvaAssetPermanente(croppedPath);
        if (mounted) setState(() => _coverImagePath = stablePath);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Impossibile selezionare la cover: $e')),
        );
      }
    }
  }

  Future<String?> _showCoverCropDialog(String path) async {
    final ui.Image img;
    try {
      final bytes = await File(path).readAsBytes();
      if (!mounted) return null;
      final codec = await ui.instantiateImageCodec(bytes, targetWidth: 800);
      try {
        if (!mounted) return null;
        final frame = await codec.getNextFrame();
        if (!mounted) {
          frame.image.dispose();
          return null;
        }
        img = frame.image;
      } finally {
        codec.dispose();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Impossibile aprire la cover: $e')),
        );
      }
      return null;
    }
    if (!mounted) {
      img.dispose();
      return null;
    }

    double zoom = 1.0;
    double focusX = 0.5;
    double focusY = 0.5;
    bool saving = false;

    try {
      return await showDialog<String>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setS) => AlertDialog(
            title: Text(AppLocalizations.of(ctx).cropCoverTitle),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 200,
                    height: 200,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: CustomPaint(
                        painter: CropPainter(
                          image: img,
                          zoom: zoom,
                          focusX: focusX,
                          focusY: focusY,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(Icons.zoom_in, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Slider(
                          value: zoom,
                          min: 1.0,
                          max: 4.0,
                          onChanged: (v) => setS(() => zoom = v),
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
                          value: focusX,
                          min: 0.0,
                          max: 1.0,
                          onChanged: (v) => setS(() => focusX = v),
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
                          value: focusY,
                          min: 0.0,
                          max: 1.0,
                          onChanged: (v) => setS(() => focusY = v),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Annulla'),
              ),
              FilledButton(
                onPressed: saving
                    ? null
                    : () async {
                        try {
                          setS(() => saving = true);
                          final w = img.width.toDouble();
                          final h = img.height.toDouble();
                          const targetSize = 200.0;
                          final cropSize = (w < h ? w : h) / zoom;
                          final left = ((w - cropSize) * focusX).clamp(
                            0.0,
                            w - cropSize,
                          );
                          final top = ((h - cropSize) * focusY).clamp(
                            0.0,
                            h - cropSize,
                          );
                          final recorder = ui.PictureRecorder();
                          final canvas = Canvas(recorder);
                          canvas.drawImageRect(
                            img,
                            Rect.fromLTWH(left, top, cropSize, cropSize),
                            Rect.fromLTWH(0, 0, targetSize, targetSize),
                            Paint()..filterQuality = FilterQuality.high,
                          );
                          final pic = recorder.endRecording();
                          late final ui.Image cropped;
                          try {
                            cropped = await pic.toImage(
                              targetSize.toInt(),
                              targetSize.toInt(),
                            );
                          } finally {
                            pic.dispose();
                          }
                          try {
                            final bd = await cropped.toByteData(
                              format: ui.ImageByteFormat.png,
                            );
                            if (!ctx.mounted || !mounted) return;
                            if (bd == null) {
                              Navigator.pop(ctx);
                              return;
                            }
                            final tmp =
                                await getApplicationDocumentsDirectory();
                            if (!ctx.mounted || !mounted) return;
                            final assets = Directory(
                              '${tmp.path}/bubble_notes_files/assets',
                            );
                            await assets.create(recursive: true);
                            if (!ctx.mounted || !mounted) return;
                            final outPath =
                                '${assets.path}/cover_new_${const Uuid().v4()}.png';
                            await File(
                              outPath,
                            ).writeAsBytes(bd.buffer.asUint8List());
                            if (ctx.mounted) Navigator.pop(ctx, outPath);
                          } finally {
                            cropped.dispose();
                          }
                        } catch (e) {
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Errore salvataggio cover: $e'),
                              ),
                            );
                          }
                        }
                      },
                child: saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(AppLocalizations.of(ctx).use),
              ),
            ],
          ),
        ),
      );
    } finally {
      img.dispose();
    }
  }

  Future<ui.Rect?> _showCropDialog(String path) async {
    final bytes = await File(path).readAsBytes();
    if (!mounted) return null;
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      if (!mounted) return null;
      final frame = await codec.getNextFrame();
      if (!mounted) {
        frame.image.dispose();
        return null;
      }
      final w = frame.image.width.toDouble();
      final h = frame.image.height.toDouble();
      frame.image.dispose();
      if (!mounted) return null;
      return await showDialog<ui.Rect?>(
        context: context,
        builder: (ctx) {
          double zoom = 1.0;
          double focusX = 0.5;
          double focusY = 0.5;
          return StatefulBuilder(
            builder: (ctx, setState) => AlertDialog(
              title: Text(AppLocalizations.of(ctx).cropBackground),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      AppLocalizations.of(
                        ctx,
                      ).zoomValue(zoom.toStringAsFixed(2)),
                    ),
                    Slider(
                      value: zoom,
                      min: 1.0,
                      max: 2.8,
                      onChanged: (v) => setState(() => zoom = v),
                    ),
                    Text(
                      AppLocalizations.of(
                        ctx,
                      ).coordinateValue('X', focusX.toStringAsFixed(2)),
                    ),
                    Slider(
                      value: focusX,
                      min: 0.0,
                      max: 1.0,
                      onChanged: (v) => setState(() => focusX = v),
                    ),
                    Text(
                      AppLocalizations.of(
                        ctx,
                      ).coordinateValue('Y', focusY.toStringAsFixed(2)),
                    ),
                    Slider(
                      value: focusY,
                      min: 0.0,
                      max: 1.0,
                      onChanged: (v) => setState(() => focusY = v),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(AppLocalizations.of(ctx).skip),
                ),
                FilledButton(
                  onPressed: () {
                    final refSize = _formato.isInfinito
                        ? NoteDocument.a4Size
                        : _formato.baseSize;
                    final targetRatio = refSize.width / refSize.height;
                    final srcRatio = w / h;
                    double cropW = w;
                    double cropH = h;
                    if (srcRatio > targetRatio) {
                      cropW = h * targetRatio;
                    } else {
                      cropH = w / targetRatio;
                    }
                    cropW /= zoom;
                    cropH /= zoom;
                    final left = (w - cropW) * focusX;
                    final top = (h - cropH) * focusY;
                    Navigator.pop(
                      ctx,
                      ui.Rect.fromLTWH(
                        left.clamp(0.0, w - cropW),
                        top.clamp(0.0, h - cropH),
                        cropW.clamp(1.0, w),
                        cropH.clamp(1.0, h),
                      ),
                    );
                  },
                  child: Text(AppLocalizations.of(ctx).crop),
                ),
              ],
            ),
          );
        },
      );
    } finally {
      codec.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.newDocumentTitle),
      content: SingleChildScrollView(
        padding: const EdgeInsets.only(top: 6, bottom: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _controller,
              autofocus: true,
              decoration: InputDecoration(
                labelText: l10n.title,
                hintText: l10n.myNotes,
                border: OutlineInputBorder(),
              ),
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _conferma(context),
            ),
            const SizedBox(height: 20),
            Text(
              l10n.cover,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: _pickCoverImage,
              child: Container(
                height: 80,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: _coverImagePath != null
                    ? Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.file(File(_coverImagePath!), fit: BoxFit.cover),
                          Positioned(
                            top: 4,
                            right: 4,
                            child: GestureDetector(
                              onTap: () =>
                                  setState(() => _coverImagePath = null),
                              child: Container(
                                decoration: const BoxDecoration(
                                  color: Colors.black54,
                                  shape: BoxShape.circle,
                                ),
                                padding: const EdgeInsets.all(4),
                                child: const Icon(
                                  Icons.close,
                                  color: Colors.white,
                                  size: 16,
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    : Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.add_photo_alternate_outlined,
                              color: Colors.grey,
                            ),
                            SizedBox(height: 4),
                            Text(
                              l10n.addCover,
                              style: TextStyle(
                                color: Colors.grey,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Text(
                  l10n.documentBackgroundColor,
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: () async {
                    final color = await showDialog<Color>(
                      context: context,
                      builder: (_) => ColorWheelDialog(
                        coloreIniziale: _coloreSfondoCustom ?? Colors.white,
                      ),
                    );
                    if (mounted && color != null) {
                      setState(() {
                        _coloreSfondoCustom = color;
                      });
                    }
                  },
                  child: CustomColorCircle(color: _coloreSfondoCustom),
                ),
                if (_coloreSfondoCustom != null)
                  IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () => setState(() => _coloreSfondoCustom = null),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              l10n.background,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children:
                  SfondoDocumento.values.map((sfondo) {
                    final isSelected = _sfondo == sfondo;
                    final labels = {
                      SfondoDocumento.bianco: l10n.white,
                      SfondoDocumento.quadretti: l10n.grid,
                      SfondoDocumento.righe: l10n.lines,
                      SfondoDocumento.puntini: l10n.dots,
                    };
                    return ChoiceChip(
                      label: Text(labels[sfondo]!),
                      selected: isSelected,
                      onSelected: (selected) {
                        if (selected) {
                          setState(() {
                            _sfondo = sfondo;
                            _backgroundImagePath = null;
                            _backgroundPdfPath = null;
                          });
                        }
                      },
                    );
                  }).toList()..add(
                    ChoiceChip(
                      label: Text(
                        _backgroundImagePath != null
                            ? l10n.selectedImageBackground
                            : _backgroundPdfPath != null
                            ? l10n.selectedPdfBackground
                            : l10n.imagePdf,
                      ),
                      selected:
                          _backgroundImagePath != null ||
                          _backgroundPdfPath != null,
                      onSelected: (_) => _pickBackgroundFile(),
                      avatar: const Icon(Icons.file_upload, size: 18),
                    ),
                  ),
            ),
            const SizedBox(height: 20),
            Text(l10n.paperSize, style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            SegmentedButton<int>(
              style: SegmentedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 6),
              ),
              segments: [
                ButtonSegment(
                  value: 0,
                  label: Text(
                    l10n.unlimited,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12),
                  ),
                  icon: Icon(Icons.all_inclusive, size: 16),
                ),
                ButtonSegment(
                  value: 1,
                  label: Text(
                    l10n.portrait,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12),
                  ),
                  icon: Icon(Icons.stay_current_portrait, size: 16),
                ),
                ButtonSegment(
                  value: 2,
                  label: Text(
                    l10n.landscape,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12),
                  ),
                  icon: Icon(Icons.stay_current_landscape, size: 16),
                ),
              ],
              selected: {
                _formato.isInfinito
                    ? 0
                    : _formato.isOrizzontale
                    ? 2
                    : 1,
              },
              onSelectionChanged: (s) {
                final sel = s.first;
                setState(() {
                  if (sel == 0) {
                    _formato = CanvasFormato.infinito;
                  } else {
                    final basePair = _aSeriesPairFor(_formato);
                    _formato = sel == 2 ? basePair.$2 : basePair.$1;
                  }
                });
              },
            ),
            if (!_formato.isInfinito) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final pair in _aSeriesPairs)
                    ChoiceChip(
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      label: Text(pair.$1),
                      selected: _formato == pair.$2 || _formato == pair.$3,
                      onSelected: (_) {
                        setState(() {
                          _formato = _formato.isOrizzontale ? pair.$3 : pair.$2;
                        });
                      },
                    ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Text(
              _formato.isInfinito
                  ? l10n.infiniteCanvasDescription
                  : l10n.paperDescription(
                      _formato.label,
                      _formato.mmLabel,
                      '${_formato.baseSize.width.toInt()}×${_formato.baseSize.height.toInt()}',
                    ),
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => _conferma(context),
          child: Text(l10n.create),
        ),
      ],
    );
  }

  static const _aSeriesPairs = [
    ('A0', CanvasFormato.a0, CanvasFormato.a0Orizzontale),
    ('A1', CanvasFormato.a1, CanvasFormato.a1Orizzontale),
    ('A2', CanvasFormato.a2, CanvasFormato.a2Orizzontale),
    ('A3', CanvasFormato.a3, CanvasFormato.a3Orizzontale),
    ('A4', CanvasFormato.a4, CanvasFormato.a4Orizzontale),
    ('A5', CanvasFormato.a5, CanvasFormato.a5Orizzontale),
    ('A6', CanvasFormato.a6, CanvasFormato.a6Orizzontale),
    ('A7', CanvasFormato.a7, CanvasFormato.a7Orizzontale),
  ];

  (CanvasFormato, CanvasFormato) _aSeriesPairFor(CanvasFormato f) {
    for (final p in _aSeriesPairs) {
      if (p.$2 == f || p.$3 == f) return (p.$2, p.$3);
    }
    return (CanvasFormato.a4, CanvasFormato.a4Orizzontale);
  }

  void _conferma(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    Navigator.pop(context, (
      titolo: _controller.text.trim().isEmpty
          ? localizations.myNotes
          : _controller.text,
      formato: _formato,
      sfondo: _sfondo,
      coloreSfondoCustom: _coloreSfondoCustom,
      backgroundImagePath: _backgroundImagePath,
      backgroundImageCrop: _backgroundImageCrop,
      backgroundImageGrain: _backgroundImageGrain,
      backgroundPdfPath: _backgroundPdfPath,
      coverImagePath: _coverImagePath,
    ));
  }
}

typedef CreateDocumentResult = ({
  String titolo,
  CanvasFormato formato,
  SfondoDocumento sfondo,
  Color? coloreSfondoCustom,
  String? backgroundImagePath,
  ui.Rect? backgroundImageCrop,
  double backgroundImageGrain,
  String? backgroundPdfPath,
  String? coverImagePath,
});

Future<CreateDocumentResult?> showCreateDocumentDialog(BuildContext context) {
  return showDialog<CreateDocumentResult>(
    context: context,
    builder: (_) => const CreateDocumentDialog(),
  );
}
