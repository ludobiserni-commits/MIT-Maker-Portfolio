import 'package:material_ui/material_ui.dart';

enum MediaObjectKind {
  image,
  rect,
  circle,
  oval,
  line,
  curve,
  polygon,
  polyline,
  testo,
  tabella,
}

class MediaObject {
  final String id;
  Offset posizione;
  double larghezza;
  double altezza;
  String imagePath;
  MediaObjectKind kind;
  bool filled;
  Color strokeColor;
  Color? fillColor;
  Rect? cropRect;
  double grain;
  List<Offset> pathPoints;
  bool inCropMode;
  bool vertexLocked;
  double rotationRadians;

  String? parentBubbleId;
  String testo;
  double fontSize;
  bool testoGrassetto;
  bool testoCorsivo;
  bool testoSottolineato;
  bool testoBarrato;
  String? fontFamily;
  Color coloreTesto;
  Color? coloreEvidenziazione;
  // 0 = nessun elenco, 1 = elenco puntato, 2 = elenco numerato
  int elencoTipo;
  TextAlign testoAllineamento;

  // testo con i prefissi dell'elenco applicati riga per riga
  String get testoVisualizzato {
    if (elencoTipo == 0 || testo.isEmpty) return testo;
    final righe = testo.split('\n');
    final out = <String>[];
    for (var i = 0; i < righe.length; i++) {
      out.add(elencoTipo == 1 ? '• ${righe[i]}' : '${i + 1}. ${righe[i]}');
    }
    return out.join('\n');
  }

  int righeTabella;
  int colonneTabella;
  // testo di ogni cella, indicizzato per riga poi colonna
  List<List<String>> celleTabella;

  MediaObject({
    required this.id,
    required this.posizione,
    required this.larghezza,
    required this.altezza,
    required this.imagePath,
    this.kind = MediaObjectKind.image,
    this.filled = false,
    this.strokeColor = const Color(0xFF1F6FEB),
    this.fillColor,
    this.cropRect,
    this.grain = 0.0,
    this.inCropMode = false,
    this.vertexLocked = false,
    this.rotationRadians = 0.0,
    List<Offset>? pathPoints,
    this.parentBubbleId,
    this.testo = '',
    this.fontSize = 18.0,
    this.testoGrassetto = false,
    this.testoCorsivo = false,
    this.testoSottolineato = false,
    this.testoBarrato = false,
    this.fontFamily,
    this.coloreTesto = const Color(0xFF000000),
    this.coloreEvidenziazione,
    this.elencoTipo = 0,
    this.testoAllineamento = TextAlign.left,
    this.righeTabella = 3,
    this.colonneTabella = 3,
    List<List<String>>? celleTabella,
  }) : pathPoints = pathPoints ?? [],
       celleTabella =
           celleTabella ??
           List.generate(
             righeTabella,
             (_) => List.generate(colonneTabella, (_) => ''),
           );

  static Map<String, dynamic>? _map(Object? value) {
    if (value is Map<String, dynamic>) return value;
    if (value is! Map) return null;
    return {
      for (final entry in value.entries)
        if (entry.key is String) entry.key as String: entry.value,
    };
  }

  static double _number(Object? value, double fallback) =>
      value is num && value.isFinite ? value.toDouble() : fallback;

  static bool _boolean(Object? value, bool fallback) =>
      value is bool ? value : fallback;

  static String? _string(Object? value) => value is String ? value : null;

  static Color _color(Object? value, Color fallback) =>
      value is num ? Color(value.toInt()) : fallback;

  static Rect? _rect(Object? value) {
    final map = _map(value);
    if (map == null) return null;
    final x = map['x'];
    final y = map['y'];
    final width = map['w'];
    final height = map['h'];
    if ([x, y, width, height].any((value) => value is! num)) return null;
    return Rect.fromLTWH(
      _number(x, 0),
      _number(y, 0),
      _number(width, 0),
      _number(height, 0),
    );
  }

  static List<Offset> _points(Object? value) {
    if (value is! List) return [];
    final points = <Offset>[];
    for (final item in value) {
      final map = _map(item);
      if (map == null || map['x'] is! num || map['y'] is! num) continue;
      final x = _number(map['x'], double.nan);
      final y = _number(map['y'], double.nan);
      if (x.isFinite && y.isFinite) points.add(Offset(x, y));
    }
    return points;
  }

  static List<List<String>> _cells(Object? value) {
    if (value is! List) return [];
    return [
      for (final row in value)
        if (row is List) row.whereType<String>().toList(),
    ];
  }

  factory MediaObject.fromJson(Map<String, dynamic> json) => MediaObject(
    id: json['id'] as String,
    posizione: Offset(_number(json['x'], 0), _number(json['y'], 0)),
    larghezza: _number(json['width'], 0),
    altezza: _number(json['height'], 0),
    imagePath: _string(json['imagePath']) ?? '',
    kind: MediaObjectKind.values.firstWhere(
      (e) => e.name == (_string(json['kind']) ?? 'image'),
      orElse: () => MediaObjectKind.image,
    ),
    filled: _boolean(json['filled'], false),
    strokeColor: _color(json['strokeColor'], const Color(0xFF1F6FEB)),
    fillColor: json['fillColor'] is num
        ? _color(json['fillColor'], const Color(0x00000000))
        : null,
    cropRect: _rect(json['cropRect']),
    grain: _number(json['grain'], 0),
    inCropMode: _boolean(json['inCropMode'], false),
    vertexLocked: _boolean(json['vertexLocked'], false),
    rotationRadians: _number(json['rotationRadians'], 0),
    parentBubbleId: _string(json['parentBubbleId']),
    testo: _string(json['testo']) ?? '',
    fontSize: _number(json['fontSize'], 18),
    testoGrassetto: _boolean(json['testoGrassetto'], false),
    testoCorsivo: _boolean(json['testoCorsivo'], false),
    testoSottolineato: _boolean(json['testoSottolineato'], false),
    testoBarrato: _boolean(json['testoBarrato'], false),
    fontFamily: _string(json['fontFamily']),
    coloreTesto: _color(json['coloreTesto'], const Color(0xFF000000)),
    coloreEvidenziazione: json['coloreEvidenziazione'] is num
        ? _color(json['coloreEvidenziazione'], const Color(0x00000000))
        : null,
    elencoTipo: json['elencoTipo'] is num
        ? (json['elencoTipo'] as num).toInt()
        : 0,
    testoAllineamento: TextAlign.values.firstWhere(
      (e) => e.name == (_string(json['testoAllineamento']) ?? 'left'),
      orElse: () => TextAlign.left,
    ),
    righeTabella: _number(
      json['righeTabella'],
      3,
    ).round().clamp(1, 1000).toInt(),
    colonneTabella: _number(
      json['colonneTabella'],
      3,
    ).round().clamp(1, 1000).toInt(),
    celleTabella: _cells(json['celleTabella']),
    pathPoints: _points(json['pathPoints']),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'x': posizione.dx,
    'y': posizione.dy,
    'width': larghezza,
    'height': altezza,
    'imagePath': imagePath,
    'kind': kind.name,
    'filled': filled,
    'strokeColor': strokeColor.toARGB32(),
    if (fillColor != null) 'fillColor': fillColor!.toARGB32(),
    if (cropRect != null)
      'cropRect': {
        'x': cropRect!.left,
        'y': cropRect!.top,
        'w': cropRect!.width,
        'h': cropRect!.height,
      },
    if (grain > 0) 'grain': grain,
    'inCropMode': inCropMode,
    if (kind == MediaObjectKind.polygon) 'vertexLocked': vertexLocked,
    if (rotationRadians != 0.0) 'rotationRadians': rotationRadians,
    if (parentBubbleId != null) 'parentBubbleId': parentBubbleId,
    if (testo.isNotEmpty) 'testo': testo,
    'fontSize': fontSize,
    'testoGrassetto': testoGrassetto,
    'testoCorsivo': testoCorsivo,
    'testoSottolineato': testoSottolineato,
    if (testoBarrato) 'testoBarrato': testoBarrato,
    if (fontFamily != null) 'fontFamily': fontFamily,
    'coloreTesto': coloreTesto.toARGB32(),
    if (coloreEvidenziazione != null)
      'coloreEvidenziazione': coloreEvidenziazione!.toARGB32(),
    if (elencoTipo != 0) 'elencoTipo': elencoTipo,
    'testoAllineamento': testoAllineamento.name,
    if (kind == MediaObjectKind.tabella) ...{
      'righeTabella': righeTabella,
      'colonneTabella': colonneTabella,
      'celleTabella': celleTabella,
    },
    if (pathPoints.isNotEmpty)
      'pathPoints': pathPoints.map((p) => {'x': p.dx, 'y': p.dy}).toList(),
  };
}
