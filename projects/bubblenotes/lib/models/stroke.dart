import 'dart:ui';

import 'package:material_ui/material_ui.dart' show IconData, Icons;

import 'canvas_tool.dart';
import 'package:uuid/uuid.dart';

enum TipoPenna {
  biro,
  stilografica,
  matita,
  pennarello,
  pennello,
  tratteggiata,
}

extension TipoPennaExt on TipoPenna {
  String get label => switch (this) {
    TipoPenna.biro => 'Biro',
    TipoPenna.stilografica => 'Stilografica',
    TipoPenna.matita => 'Matita',
    TipoPenna.pennarello => 'Pennarello',
    TipoPenna.pennello => 'Pennello',
    TipoPenna.tratteggiata => 'Tratteggiata',
  };

  String get description => switch (this) {
    TipoPenna.biro => 'Tratto netto e costante, ideale per appunti veloci.',
    TipoPenna.stilografica =>
      'Variazione calligrafica sensibile a pressione e inclinazione.',
    TipoPenna.matita =>
      'Tratto granuloso tipo grafite, sensibile alla pressione.',
    TipoPenna.pennarello =>
      'Punta corposa da feltro, tratto pieno e leggermente traslucido.',
    TipoPenna.pennello => 'Forte variazione di spessore con punte rastremate.',
    TipoPenna.tratteggiata =>
      'Linea tratteggiata per schemi, cornici e collegamenti.',
  };

  IconData get icon => switch (this) {
    TipoPenna.biro => Icons.edit,
    TipoPenna.stilografica => Icons.history_edu,
    TipoPenna.matita => Icons.create,
    TipoPenna.pennarello => Icons.brush_outlined,
    TipoPenna.pennello => Icons.gesture,
    TipoPenna.tratteggiata => Icons.more_horiz,
  };
}

class PuntoInk {
  Offset posizione;
  final double pressione;
  PuntoInk(this.posizione, this.pressione);

  factory PuntoInk.fromJson(Map<String, dynamic> json) => PuntoInk(
    Offset(
      json['x'] is num ? (json['x'] as num).toDouble() : 0,
      json['y'] is num ? (json['y'] as num).toDouble() : 0,
    ),
    json['pressure'] is num ? (json['pressure'] as num).toDouble() : 1,
  );

  Map<String, dynamic> toJson() => {
    'x': posizione.dx,
    'y': posizione.dy,
    'pressure': pressione,
  };
}

class Stroke {
  final List<PuntoInk> punti;
  final Color colore;
  final double opacita;
  final double spessoreBase;
  final bool evidenziatore;

  final bool filled;

  final bool isEraser;
  final TipoPenna tipoPenna;
  final String id;

  Stroke(
    this.punti, {
    this.colore = const Color(0xFF000000),
    this.opacita = 1.0,
    this.spessoreBase = 1.2,
    this.evidenziatore = false,
    this.filled = false,
    this.isEraser = false,
    this.tipoPenna = TipoPenna.biro,
    String? id,
  }) : id = id ?? const Uuid().v4();

  factory Stroke.fromJson(Map<String, dynamic> json) => Stroke(
    _decodeItems(
      json['points'],
      (point) => PuntoInk.fromJson(point as Map<String, dynamic>),
    ),
    colore: Color(
      json['color'] is num ? (json['color'] as num).toInt() : 0xFF000000,
    ),
    opacita: json['opacity'] is num ? (json['opacity'] as num).toDouble() : 1,
    spessoreBase: json['width'] is num
        ? (json['width'] as num).toDouble()
        : 1.2,
    evidenziatore: json['highlighter'] is bool
        ? json['highlighter'] as bool
        : false,
    filled: json['filled'] is bool ? json['filled'] as bool : false,
    isEraser: json['isEraser'] is bool ? json['isEraser'] as bool : false,
    tipoPenna: TipoPenna.values.firstWhere(
      (t) => t.name == json['penType'],
      orElse: () => TipoPenna.biro,
    ),
    id: json['id'] is String ? json['id'] as String : null,
  );

  Map<String, dynamic> toJson() => {
    'points': punti.map((p) => p.toJson()).toList(),
    'color': colore.toARGB32(),
    'opacity': opacita,
    'width': spessoreBase,
    'highlighter': evidenziatore,
    if (filled) 'filled': filled,
    if (isEraser) 'isEraser': true,
    if (tipoPenna != TipoPenna.biro) 'penType': tipoPenna.name,
    'id': id,
  };
}

class StileBolla {
  final Color coloreSfondo;
  final Color coloreBordo;
  final double raggioBordo;
  final double spessoreBordo;

  const StileBolla({
    this.coloreSfondo = const Color(0xFFE8F0FE),
    this.coloreBordo = const Color(0xFF4A90D9),
    this.raggioBordo = 16.0,
    this.spessoreBordo = 1.5,
  });
}

enum TipoFreccia {
  linea,
  freccia,
  doppiaFreccia,
  zigrinata,
  parallela,
  inversa,
  puntaTonda,
  diamante,
  doppiaInversa,
  tratteggiataLarga,
  frecciaPiena,
}

enum PacchettoGrafico {
  defaultTema,
  ortogonale,
  trasparente,
  lavagna,
  neon,
  minimalista,
}

class Connessione {
  final String idDestinazione;
  TipoFreccia tipo;
  LatoBolla? latoPartenza;
  LatoBolla? latoArrivo;

  int? spilloPartenzaIndex;
  int? spilloArrivoIndex;

  Connessione(
    this.idDestinazione, {
    this.tipo = TipoFreccia.freccia,
    this.latoPartenza,
    this.latoArrivo,
    this.spilloPartenzaIndex,
    this.spilloArrivoIndex,
  });

  factory Connessione.fromJson(dynamic json) {
    if (json is String) {
      return Connessione(json); // Backward compatibility
    }
    final map = json as Map<String, dynamic>;
    return Connessione(
      map['id'] as String,
      tipo: TipoFreccia.values.firstWhere(
        (e) => e.name == map['tipo'],
        orElse: () => TipoFreccia.freccia,
      ),
      latoPartenza: map['latoPartenza'] != null
          ? LatoBolla.values.firstWhere(
              (e) => e.name == map['latoPartenza'],
              orElse: () => LatoBolla.destro,
            )
          : null,
      latoArrivo: map['latoArrivo'] != null
          ? LatoBolla.values.firstWhere(
              (e) => e.name == map['latoArrivo'],
              orElse: () => LatoBolla.sinistro,
            )
          : null,
      spilloPartenzaIndex: map['spilloPartenzaIndex'] as int?,
      spilloArrivoIndex: map['spilloArrivoIndex'] as int?,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': idDestinazione,
    'tipo': tipo.name,
    if (latoPartenza != null) 'latoPartenza': latoPartenza!.name,
    if (latoArrivo != null) 'latoArrivo': latoArrivo!.name,
    if (spilloPartenzaIndex != null) 'spilloPartenzaIndex': spilloPartenzaIndex,
    if (spilloArrivoIndex != null) 'spilloArrivoIndex': spilloArrivoIndex,
  };
}

class Bolla {
  final String id;
  Offset posizione;
  double larghezza;
  double altezza;
  List<Stroke> strokes;
  List<Connessione> connessioni;
  bool sempreVisibile;
  bool coloreGerarchico;
  Color? coloreSfondo;
  String? testoRiconosciuto;
  bool hasCrown;
  bool isAnchored;
  int? gradoGerarchico;
  bool inLoop;
  List<Offset> spilliRelativi;
  bool autoResizeAbilitato;

  Bolla({
    required this.id,
    required this.posizione,
    this.larghezza = 220.0,
    this.altezza = 130.0,
    List<Stroke>? strokes,
    List<Connessione>? connessioni,
    this.sempreVisibile = false,
    this.coloreGerarchico = false,
    this.coloreSfondo,
    this.testoRiconosciuto,
    this.hasCrown = false,
    this.isAnchored = false,
    this.gradoGerarchico,
    this.inLoop = false,
    List<Offset>? spilliRelativi,
    this.autoResizeAbilitato = true,
  }) : strokes = strokes ?? [],
       connessioni = connessioni ?? [],
       spilliRelativi = spilliRelativi ?? [];

  Offset get centro =>
      Offset(posizione.dx + larghezza / 2, posizione.dy + altezza / 2);

  Offset puntoConnessione(LatoBolla lato, {int? spilloIndex}) {
    if (spilloIndex != null &&
        spilloIndex >= 0 &&
        spilloIndex < spilliRelativi.length) {
      return posizione + spilliRelativi[spilloIndex];
    }
    switch (lato) {
      case LatoBolla.sopra:
        return Offset(posizione.dx + larghezza / 2, posizione.dy);
      case LatoBolla.destro:
        return Offset(posizione.dx + larghezza, posizione.dy + altezza / 2);
      case LatoBolla.basso:
        return Offset(posizione.dx + larghezza / 2, posizione.dy + altezza);
      case LatoBolla.sinistro:
        return Offset(posizione.dx, posizione.dy + altezza / 2);
    }
  }

  LatoBolla latoVerso(Offset target) {
    final dx = target.dx - centro.dx;
    final dy = target.dy - centro.dy;
    if (dx.abs() >= dy.abs()) {
      return dx >= 0 ? LatoBolla.destro : LatoBolla.sinistro;
    }
    return dy >= 0 ? LatoBolla.basso : LatoBolla.sopra;
  }

  factory Bolla.fromJson(Map<String, dynamic> json) => Bolla(
    id: json['id'] as String,
    posizione: Offset(
      json['x'] is num ? (json['x'] as num).toDouble() : 0,
      json['y'] is num ? (json['y'] as num).toDouble() : 0,
    ),
    larghezza: json['width'] is num ? (json['width'] as num).toDouble() : 220,
    altezza: json['height'] is num ? (json['height'] as num).toDouble() : 130,
    strokes: _decodeItems(
      json['strokes'],
      (stroke) => Stroke.fromJson(stroke as Map<String, dynamic>),
    ),
    connessioni: _decodeItems(json['connections'], Connessione.fromJson),
    sempreVisibile: json['alwaysVisible'] is bool
        ? json['alwaysVisible'] as bool
        : false,
    coloreGerarchico: json['hierColor'] is bool
        ? json['hierColor'] as bool
        : false,
    coloreSfondo: json['bubbleFill'] is num
        ? Color((json['bubbleFill'] as num).toInt())
        : null,
    testoRiconosciuto: json['text'] is String ? json['text'] as String : null,
    hasCrown: json['hasCrown'] is bool ? json['hasCrown'] as bool : false,
    isAnchored: json['isAnchored'] is bool ? json['isAnchored'] as bool : false,
    gradoGerarchico: json['gradoGerarchico'] is num
        ? (json['gradoGerarchico'] as num).toInt()
        : null,
    inLoop: json['inLoop'] is bool ? json['inLoop'] as bool : false,
    spilliRelativi: _decodeItems(json['pins'], (pin) {
      final map = pin as Map<String, dynamic>;
      return Offset((map['x'] as num).toDouble(), (map['y'] as num).toDouble());
    }),
    autoResizeAbilitato: json['autoResizeAbilitato'] is bool
        ? json['autoResizeAbilitato'] as bool
        : true,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'x': posizione.dx,
    'y': posizione.dy,
    'width': larghezza,
    'height': altezza,
    'strokes': strokes.map((s) => s.toJson()).toList(),
    'connections': connessioni.map((c) => c.toJson()).toList(),
    if (sempreVisibile) 'alwaysVisible': sempreVisibile,
    if (coloreGerarchico) 'hierColor': coloreGerarchico,
    if (coloreSfondo != null) 'bubbleFill': coloreSfondo!.toARGB32(),
    if (testoRiconosciuto != null) 'text': testoRiconosciuto,
    if (hasCrown) 'hasCrown': hasCrown,
    if (isAnchored) 'isAnchored': isAnchored,
    if (gradoGerarchico != null) 'gradoGerarchico': gradoGerarchico,
    if (inLoop) 'inLoop': inLoop,
    if (spilliRelativi.isNotEmpty)
      'pins': spilliRelativi.map((p) => {'x': p.dx, 'y': p.dy}).toList(),
    if (!autoResizeAbilitato) 'autoResizeAbilitato': autoResizeAbilitato,
  };
}

List<T> _decodeItems<T>(Object? value, T Function(dynamic) decode) {
  if (value is! List) return [];
  final items = <T>[];
  for (final item in value) {
    try {
      items.add(decode(item));
    } on FormatException {
      continue;
    } on TypeError {
      continue;
    }
  }
  return items;
}
