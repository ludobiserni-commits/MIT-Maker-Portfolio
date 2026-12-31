import 'package:material_ui/material_ui.dart';

import 'color_palette.dart';
import 'media_object.dart';
import 'stroke.dart';
import 'package:uuid/uuid.dart';

enum CanvasFormato {
  infinito,
  a0,
  a0Orizzontale,
  a1,
  a1Orizzontale,
  a2,
  a2Orizzontale,
  a3,
  a3Orizzontale,
  a4,
  a4Orizzontale,
  a5,
  a5Orizzontale,
  a6,
  a6Orizzontale,
  a7,
  a7Orizzontale,
}

extension CanvasFormatoExt on CanvasFormato {
  bool get isInfinito => this == CanvasFormato.infinito;

  bool get isOrizzontale => switch (this) {
    CanvasFormato.a0Orizzontale ||
    CanvasFormato.a1Orizzontale ||
    CanvasFormato.a2Orizzontale ||
    CanvasFormato.a3Orizzontale ||
    CanvasFormato.a4Orizzontale ||
    CanvasFormato.a5Orizzontale ||
    CanvasFormato.a6Orizzontale ||
    CanvasFormato.a7Orizzontale => true,
    _ => false,
  };

  Size get baseSize => switch (this) {
    CanvasFormato.a0 => NoteDocument.a0Size,
    CanvasFormato.a0Orizzontale => NoteDocument.a0OrizzontaleSize,
    CanvasFormato.a1 => NoteDocument.a1Size,
    CanvasFormato.a1Orizzontale => NoteDocument.a1OrizzontaleSize,
    CanvasFormato.a2 => NoteDocument.a2Size,
    CanvasFormato.a2Orizzontale => NoteDocument.a2OrizzontaleSize,
    CanvasFormato.a3 => NoteDocument.a3Size,
    CanvasFormato.a3Orizzontale => NoteDocument.a3OrizzontaleSize,
    CanvasFormato.a4 => NoteDocument.a4Size,
    CanvasFormato.a4Orizzontale => NoteDocument.a4OrizzontaleSize,
    CanvasFormato.a5 => NoteDocument.a5Size,
    CanvasFormato.a5Orizzontale => NoteDocument.a5OrizzontaleSize,
    CanvasFormato.a6 => NoteDocument.a6Size,
    CanvasFormato.a6Orizzontale => NoteDocument.a6OrizzontaleSize,
    CanvasFormato.a7 => NoteDocument.a7Size,
    CanvasFormato.a7Orizzontale => NoteDocument.a7OrizzontaleSize,
    CanvasFormato.infinito => NoteDocument.infinitoSize,
  };

  String get shortLabel => switch (this) {
    CanvasFormato.infinito => 'Illimitato',
    CanvasFormato.a0 => 'A0',
    CanvasFormato.a0Orizzontale => 'A0 Orizz.',
    CanvasFormato.a1 => 'A1',
    CanvasFormato.a1Orizzontale => 'A1 Orizz.',
    CanvasFormato.a2 => 'A2',
    CanvasFormato.a2Orizzontale => 'A2 Orizz.',
    CanvasFormato.a3 => 'A3',
    CanvasFormato.a3Orizzontale => 'A3 Orizz.',
    CanvasFormato.a4 => 'A4',
    CanvasFormato.a4Orizzontale => 'A4 Orizz.',
    CanvasFormato.a5 => 'A5',
    CanvasFormato.a5Orizzontale => 'A5 Orizz.',
    CanvasFormato.a6 => 'A6',
    CanvasFormato.a6Orizzontale => 'A6 Orizz.',
    CanvasFormato.a7 => 'A7',
    CanvasFormato.a7Orizzontale => 'A7 Orizz.',
  };

  String get label => switch (this) {
    CanvasFormato.infinito => 'Illimitato',
    CanvasFormato.a0 => 'A0',
    CanvasFormato.a0Orizzontale => 'A0 Orizzontale',
    CanvasFormato.a1 => 'A1',
    CanvasFormato.a1Orizzontale => 'A1 Orizzontale',
    CanvasFormato.a2 => 'A2',
    CanvasFormato.a2Orizzontale => 'A2 Orizzontale',
    CanvasFormato.a3 => 'A3',
    CanvasFormato.a3Orizzontale => 'A3 Orizzontale',
    CanvasFormato.a4 => 'A4',
    CanvasFormato.a4Orizzontale => 'A4 Orizzontale',
    CanvasFormato.a5 => 'A5',
    CanvasFormato.a5Orizzontale => 'A5 Orizzontale',
    CanvasFormato.a6 => 'A6',
    CanvasFormato.a6Orizzontale => 'A6 Orizzontale',
    CanvasFormato.a7 => 'A7',
    CanvasFormato.a7Orizzontale => 'A7 Orizzontale',
  };

  String get mmLabel => switch (this) {
    CanvasFormato.infinito => 'Infinito',
    CanvasFormato.a0 => '841 × 1189 mm',
    CanvasFormato.a0Orizzontale => '1189 × 841 mm',
    CanvasFormato.a1 => '594 × 841 mm',
    CanvasFormato.a1Orizzontale => '841 × 594 mm',
    CanvasFormato.a2 => '420 × 594 mm',
    CanvasFormato.a2Orizzontale => '594 × 420 mm',
    CanvasFormato.a3 => '297 × 420 mm',
    CanvasFormato.a3Orizzontale => '420 × 297 mm',
    CanvasFormato.a4 => '210 × 297 mm',
    CanvasFormato.a4Orizzontale => '297 × 210 mm',
    CanvasFormato.a5 => '148 × 210 mm',
    CanvasFormato.a5Orizzontale => '210 × 148 mm',
    CanvasFormato.a6 => '105 × 148 mm',
    CanvasFormato.a6Orizzontale => '148 × 105 mm',
    CanvasFormato.a7 => '74 × 105 mm',
    CanvasFormato.a7Orizzontale => '105 × 74 mm',
  };

  String get storageKey => switch (this) {
    CanvasFormato.a4Orizzontale => 'a4_orizzontale',
    _ => name,
  };

  static CanvasFormato fromStorageKey(String? raw) {
    if (raw == null) return CanvasFormato.infinito;
    if (raw == 'a4_orizzontale') return CanvasFormato.a4Orizzontale;
    for (final f in CanvasFormato.values) {
      if (f.name == raw) return f;
    }
    return CanvasFormato.infinito;
  }
}

enum SfondoDocumento { bianco, quadretti, righe, puntini }

class ColorePagina {
  final Color colore;
  ColorePagina(this.colore);
}

class NoteDocument {
  static const a0Size = Size(6352, 8984);
  static const a0OrizzontaleSize = Size(8984, 6352);
  static const a1Size = Size(4492, 6352);
  static const a1OrizzontaleSize = Size(6352, 4492);
  static const a2Size = Size(3176, 4492);
  static const a2OrizzontaleSize = Size(4492, 3176);
  static const a3Size = Size(2246, 3176);
  static const a3OrizzontaleSize = Size(3176, 2246);
  static const a4Size = Size(1588, 2246);
  static const a4OrizzontaleSize = Size(2246, 1588);
  static const a5Size = Size(1123, 1588);
  static const a5OrizzontaleSize = Size(1588, 1123);
  static const a6Size = Size(794, 1123);
  static const a6OrizzontaleSize = Size(1123, 794);
  static const a7Size = Size(561, 794);
  static const a7OrizzontaleSize = Size(794, 561);
  static const infinitoSize = Size(400000, 400000);

  // preset spessori penna calibrati su formato A4 standard
  static const double pennaA4Fine = 2.55; // ~0.85mm su A4
  static const double pennaA4Medio = 3.0; // ~1.0mm su A4
  static const double pennaA4Spessa = 5.0; // ~1.8mm su A4
  static const double pennaA4Evidenziatore = 12.0; // ~4.0mm su A4

  final String id;
  String titolo;
  CanvasFormato formato;
  SfondoDocumento sfondo;
  DateTime aggiornatoIl;
  List<Bolla> bolle;
  List<Stroke> strokeGlobali;
  String? strokeGlobaliTestoRiconosciuto;
  Offset? strokeGlobaliTestoPosizione;
  List<Color> coloriPennaCustom;
  List<Color> coloriEvidenziatoreCustom;
  Set<TipoFreccia> tipiFrecciaAbilitati;
  PacchettoGrafico tema;
  List<Offset> pagine;
  List<MediaObject> media;
  String? backgroundImagePath;
  Rect? backgroundImageCrop;
  double backgroundImageGrain;
  String? backgroundPdfPath;
  Offset? paginaAttiva;
  Color? coloreSfondoCustom;
  double? larghezzaPagina;
  double? altezzaPagina;
  String? cartella;
  String? coverImagePath;
  Map<String, dynamic>? autoLayoutState;
  Map<String, dynamic>? canvasToolPrefs;
  List<Color> studioDepthColors;
  List<Color> studioBranchColors;
  String? driveFileId;
  Map<String, Offset>? transientLayoutPositions;

  NoteDocument({
    required this.id,
    required this.titolo,
    required this.formato,
    required this.sfondo,
    required this.aggiornatoIl,
    required this.bolle,
    required this.strokeGlobali,
    this.strokeGlobaliTestoRiconosciuto,
    this.strokeGlobaliTestoPosizione,
    required this.coloriPennaCustom,
    required this.coloriEvidenziatoreCustom,
    required this.tipiFrecciaAbilitati,
    required this.tema,
    required this.pagine,
    required this.media,
    this.backgroundImagePath,
    this.backgroundImageCrop,
    this.backgroundImageGrain = 0.0,
    this.backgroundPdfPath,
    this.paginaAttiva,
    this.coloreSfondoCustom,
    this.larghezzaPagina,
    this.altezzaPagina,
    this.cartella,
    this.coverImagePath,
    this.autoLayoutState,
    this.canvasToolPrefs,
    this.studioDepthColors = const [
      Color(0xFFE6D5F7),
      Color(0xFFD4E5FA),
      Color(0xFFFFDCCB),
    ],
    this.studioBranchColors = const [
      Color(0xFFE6D5F7),
      Color(0xFFD4E5FA),
      Color(0xFFFFDCCB),
      Color(0xFFD9EEDC),
      Color(0xFFD2EFF0),
      Color(0xFFF8D6E8),
      Color(0xFFF2D6D6),
      Color(0xFFF4E4C8),
      Color(0xFFE0DFF5),
    ],
    this.driveFileId,
  });

  factory NoteDocument.nuovo({
    required String titolo,
    required CanvasFormato formato,
    SfondoDocumento sfondo = SfondoDocumento.bianco,
  }) {
    final id = const Uuid().v4();
    final posizioneIniziale = formato != CanvasFormato.infinito
        ? const Offset(90, 100)
        : const Offset(200000, 200000);

    return NoteDocument(
      id: id,
      titolo: titolo.trim().isEmpty ? 'Senza titolo' : titolo.trim(),
      formato: formato,
      sfondo: sfondo,
      aggiornatoIl: DateTime.now(),
      bolle: [Bolla(id: '0', posizione: posizioneIniziale)],
      strokeGlobali: [],
      coloriPennaCustom: ColorPalette.defaultCustomPen(),
      coloriEvidenziatoreCustom: ColorPalette.defaultCustomHighlighter(),
      tipiFrecciaAbilitati: {
        TipoFreccia.linea,
        TipoFreccia.freccia,
        TipoFreccia.doppiaFreccia,
        TipoFreccia.zigrinata,
      },
      tema: PacchettoGrafico.defaultTema,
      pagine: [const Offset(0, 0)],
      media: [],
      paginaAttiva: const Offset(0, 0),
    );
  }

  static const gapPagine = 40.0;

  static Map<String, dynamic>? _jsonMap(Object? value) {
    if (value is Map<String, dynamic>) return value;
    if (value is! Map) return null;
    return {
      for (final entry in value.entries)
        if (entry.key is String) entry.key as String: entry.value,
    };
  }

  static List<T> _decodeItems<T>(
    Object? value,
    T Function(Map<String, dynamic>) decode,
  ) {
    if (value is! List) return [];
    final items = <T>[];
    for (final item in value) {
      final map = _jsonMap(item);
      if (map == null) continue;
      try {
        items.add(decode(map));
      } on FormatException {
        continue;
      } on TypeError {
        continue;
      }
    }
    return items;
  }

  static double _number(Object? value, double fallback) =>
      value is num && value.isFinite ? value.toDouble() : fallback;

  static String? _string(Object? value) => value is String ? value : null;

  static List<Offset> _pages(Object? value) {
    final pages = <Offset>[];
    for (final item in _asList(value)) {
      final page = _offset(item);
      if (page != null) pages.add(page);
    }
    return pages.isEmpty ? [Offset.zero] : pages;
  }

  static Offset? _offset(Object? value) {
    final map = _jsonMap(value);
    if (map == null || map['x'] is! num || map['y'] is! num) return null;
    final x = _number(map['x'], double.nan);
    final y = _number(map['y'], double.nan);
    return x.isFinite && y.isFinite ? Offset(x, y) : null;
  }

  static Rect? _rect(Object? value) {
    final map = _jsonMap(value);
    if (map == null) return null;
    final x = map['x'];
    final y = map['y'];
    final width = map['w'];
    final height = map['h'];
    if ([x, y, width, height].any((part) => part is! num)) return null;
    return Rect.fromLTWH(
      _number(x, 0),
      _number(y, 0),
      _number(width, 0),
      _number(height, 0),
    );
  }

  ColorePagina get colorePagina {
    if (coloreSfondoCustom != null) {
      return ColorePagina(coloreSfondoCustom!);
    }
    switch (tema) {
      case PacchettoGrafico.lavagna:
        return ColorePagina(const Color(0xFF2C3E50));
      case PacchettoGrafico.neon:
        return ColorePagina(const Color(0xFF111111));
      default:
        return ColorePagina(Colors.white);
    }
  }

  Size get pageSize {
    if (larghezzaPagina != null && altezzaPagina != null) {
      return Size(larghezzaPagina!, altezzaPagina!);
    }
    return formato.baseSize;
  }

  Size get dimensioneCanvas {
    if (formato == CanvasFormato.infinito) return infinitoSize;
    final baseSize = pageSize;
    double maxX = 0;
    double maxY = 0;
    for (final p in pagine) {
      if (p.dx > maxX) maxX = p.dx;
      if (p.dy > maxY) maxY = p.dy;
    }
    return Size(
      baseSize.width * (maxX + 1) + gapPagine * maxX,
      baseSize.height * (maxY + 1) + gapPagine * maxY,
    );
  }

  factory NoteDocument.fromJson(Map<String, dynamic> json) => NoteDocument(
    id: json['id'] as String,
    titolo: _string(json['title']) ?? 'Senza titolo',
    formato: CanvasFormatoExt.fromStorageKey(_string(json['format'])),
    sfondo: SfondoDocumento.values.firstWhere(
      (e) => e.name == (_string(json['sfondo']) ?? 'bianco'),
      orElse: () => SfondoDocumento.bianco,
    ),
    aggiornatoIl:
        DateTime.tryParse(
          json['updatedAt'] is String ? json['updatedAt'] as String : '',
        ) ??
        DateTime.now(),
    bolle: _decodeItems(json['bubbles'], Bolla.fromJson),
    strokeGlobali: _decodeItems(json['globalStrokes'], Stroke.fromJson),
    strokeGlobaliTestoRiconosciuto: _string(
      json['globalStrokesRecognizedText'],
    ),
    strokeGlobaliTestoPosizione: _offset(
      json['globalStrokesRecognizedPosition'],
    ),
    coloriPennaCustom: _colorsFromJson(
      json['customPenColors'],
      ColorPalette.defaultCustomPen(),
    ),
    coloriEvidenziatoreCustom: _colorsFromJson(
      json['customHighlighterColors'],
      ColorPalette.defaultCustomHighlighter(),
    ),
    tipiFrecciaAbilitati: _parseArrows(
      json['arrowTypes'] ?? json['enabledArrowTypes'],
    ),
    tema: PacchettoGrafico.values.firstWhere(
      (t) => t.name == json['theme'],
      orElse: () => PacchettoGrafico.defaultTema,
    ),
    pagine: _pages(json['pages'] ?? json['pagine']),
    media: _decodeItems(json['media'], MediaObject.fromJson),
    backgroundImagePath: _string(json['backgroundImagePath']),
    backgroundImageCrop: _rect(json['backgroundImageCrop']),
    backgroundImageGrain: _number(json['backgroundImageGrain'], 0),
    backgroundPdfPath: _string(json['backgroundPdfPath']),
    paginaAttiva: _offset(json['activePage']),
    coloreSfondoCustom: json['coloreSfondoCustom'] is num
        ? Color((json['coloreSfondoCustom'] as num).toInt())
        : null,
    larghezzaPagina: json['pageWidth'] is num
        ? _number(json['pageWidth'], 0)
        : null,
    altezzaPagina: json['pageHeight'] is num
        ? _number(json['pageHeight'], 0)
        : null,
    cartella: _string(json['folder']),
    coverImagePath: _string(json['coverImagePath']),
    autoLayoutState: _jsonMap(json['autoLayoutState']),
    canvasToolPrefs: _jsonMap(json['canvasToolPrefs']),
    studioDepthColors: _studioColorsFromJson(json['studioDepthColors'], const [
      Color(0xFFE6D5F7),
      Color(0xFFD4E5FA),
      Color(0xFFFFDCCB),
    ], 3).take(3).toList(),
    studioBranchColors:
        _studioColorsFromJson(json['studioBranchColors'], const [
          Color(0xFFE6D5F7),
          Color(0xFFD4E5FA),
          Color(0xFFFFDCCB),
          Color(0xFFD9EEDC),
          Color(0xFFD2EFF0),
          Color(0xFFF8D6E8),
          Color(0xFFF2D6D6),
          Color(0xFFF4E4C8),
          Color(0xFFE0DFF5),
        ], 9),
    driveFileId: _string(json['driveFileId']),
  );

  static Set<TipoFreccia> _parseArrows(dynamic list) {
    if (list is! List || list.isEmpty) {
      return {
        TipoFreccia.linea,
        TipoFreccia.freccia,
        TipoFreccia.doppiaFreccia,
        TipoFreccia.zigrinata,
      };
    }
    final parsed = <TipoFreccia>{};
    for (final value in list.whereType<String>()) {
      final matches = TipoFreccia.values.where((type) => type.name == value);
      if (matches.isNotEmpty) parsed.add(matches.first);
    }
    return parsed.isEmpty ? {TipoFreccia.freccia} : parsed;
  }

  static List<dynamic> _asList(Object? value) =>
      value is List ? value : const [];

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': titolo,
    'format': formato.storageKey,
    'sfondo': sfondo.name,
    'updatedAt': aggiornatoIl.toIso8601String(),
    'bubbles': bolle.map((b) {
      final json = b.toJson();
      final original = transientLayoutPositions?[b.id];
      if (original != null) {
        json['x'] = original.dx;
        json['y'] = original.dy;
      }
      return json;
    }).toList(),
    'globalStrokes': strokeGlobali.map((s) => s.toJson()).toList(),
    if (strokeGlobaliTestoRiconosciuto != null)
      'globalStrokesRecognizedText': strokeGlobaliTestoRiconosciuto,
    if (strokeGlobaliTestoPosizione != null)
      'globalStrokesRecognizedPosition': {
        'x': strokeGlobaliTestoPosizione!.dx,
        'y': strokeGlobaliTestoPosizione!.dy,
      },
    'customPenColors': coloriPennaCustom.map((c) => c.toARGB32()).toList(),
    'customHighlighterColors': coloriEvidenziatoreCustom
        .map((c) => c.toARGB32())
        .toList(),
    'arrowTypes': tipiFrecciaAbilitati.map((t) => t.name).toList(),
    'theme': tema.name,
    'pages': pagine.map((p) => {'x': p.dx, 'y': p.dy}).toList(),
    'pagine': pagine.map((p) => {'x': p.dx, 'y': p.dy}).toList(),
    'media': media.map((m) => m.toJson()).toList(),
    if (backgroundImagePath != null) 'backgroundImagePath': backgroundImagePath,
    if (backgroundImageCrop != null)
      'backgroundImageCrop': {
        'x': backgroundImageCrop!.left,
        'y': backgroundImageCrop!.top,
        'w': backgroundImageCrop!.width,
        'h': backgroundImageCrop!.height,
      },
    if (backgroundImageGrain > 0) 'backgroundImageGrain': backgroundImageGrain,
    if (backgroundPdfPath != null) 'backgroundPdfPath': backgroundPdfPath,
    if (paginaAttiva != null)
      'activePage': {'x': paginaAttiva!.dx, 'y': paginaAttiva!.dy},
    if (coloreSfondoCustom != null)
      'coloreSfondoCustom': coloreSfondoCustom!.toARGB32(),
    if (larghezzaPagina != null) 'pageWidth': larghezzaPagina,
    if (altezzaPagina != null) 'pageHeight': altezzaPagina,
    if (cartella != null) 'folder': cartella,
    if (coverImagePath != null) 'coverImagePath': coverImagePath,
    if (autoLayoutState != null) 'autoLayoutState': autoLayoutState,
    if (canvasToolPrefs != null) 'canvasToolPrefs': canvasToolPrefs,
    'studioDepthColors': studioDepthColors.map((c) => c.toARGB32()).toList(),
    'studioBranchColors': studioBranchColors.map((c) => c.toARGB32()).toList(),
    if (driveFileId != null) 'driveFileId': driveFileId,
  };

  static List<Color> _colorsFromJson(Object? value, List<Color> fallback) {
    final raw = _asList(value);
    final colors = raw
        .whereType<num>()
        .map((c) => Color(c.toInt()))
        .take(5)
        .toList();
    while (colors.length < 5) {
      colors.add(fallback[colors.length % fallback.length]);
    }
    return colors;
  }

  static List<Color> _studioColorsFromJson(
    Object? value,
    List<Color> fallback,
    int count,
  ) {
    final raw = _asList(value);
    final colors = raw
        .whereType<num>()
        .take(count)
        .map((c) => Color(c.toInt()))
        .toList();
    while (colors.length < count) {
      colors.add(fallback[colors.length % fallback.length]);
    }
    return colors;
  }
}
