import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import '../models/canvas_tool.dart';
import '../models/stroke.dart';

// instradamento delle frecce da eseguire dopo l'auto layout
class ArrowRouter {
  ArrowRouter._();

  static Offset spacedPoint(Bolla b, LatoBolla lato, int idx, int total) {
    if (total <= 1) return b.puntoConnessione(lato);
    final factor = (idx + 1) / (total + 1);
    switch (lato) {
      case LatoBolla.sopra:
        return Offset(b.posizione.dx + b.larghezza * factor, b.posizione.dy);
      case LatoBolla.basso:
        return Offset(
          b.posizione.dx + b.larghezza * factor,
          b.posizione.dy + b.altezza,
        );
      case LatoBolla.sinistro:
        return Offset(b.posizione.dx, b.posizione.dy + b.altezza * factor);
      case LatoBolla.destro:
        return Offset(
          b.posizione.dx + b.larghezza,
          b.posizione.dy + b.altezza * factor,
        );
    }
  }

  static Path connectionPath(
    Offset da,
    Offset a, {
    required LatoBolla latoPartenza,
    required LatoBolla latoArrivo,
    required PacchettoGrafico tema,
    required double backoff,
    double laneOffset = 0.0,
  }) {
    final dxFull = a.dx - da.dx;
    final dyFull = a.dy - da.dy;
    final distFull = math.sqrt(dxFull * dxFull + dyFull * dyFull);
    if (distFull < 1.0) return Path();

    final aScostata = Offset(
      a.dx - (dxFull / distFull) * backoff,
      a.dy - (dyFull / distFull) * backoff,
    );
    final daScostata = Offset(
      da.dx + (dxFull / distFull) * backoff,
      da.dy + (dyFull / distFull) * backoff,
    );

    final pathCurve = Path()..moveTo(daScostata.dx, daScostata.dy);

    if (tema == PacchettoGrafico.ortogonale ||
        tema == PacchettoGrafico.minimalista) {
      if (latoPartenza == LatoBolla.destro ||
          latoPartenza == LatoBolla.sinistro) {
        final midX = (daScostata.dx + aScostata.dx) / 2 + laneOffset;
        pathCurve.lineTo(midX, daScostata.dy);
        pathCurve.lineTo(midX, aScostata.dy);
      } else {
        final midY = (daScostata.dy + aScostata.dy) / 2 + laneOffset;
        pathCurve.lineTo(daScostata.dx, midY);
        pathCurve.lineTo(aScostata.dx, midY);
      }
      pathCurve.lineTo(aScostata.dx, aScostata.dy);
    } else {
      final dx = aScostata.dx - daScostata.dx;
      final dy = aScostata.dy - daScostata.dy;
      final distanza = math.sqrt(dx * dx + dy * dy);

      final curveMult = 0.3;
      final controlPointOffset = math.max(20.0, distanza * curveMult);

      Offset cp1 = daScostata;
      if (latoPartenza == LatoBolla.destro) {
        cp1 = Offset(daScostata.dx + controlPointOffset, daScostata.dy);
      } else if (latoPartenza == LatoBolla.sinistro) {
        cp1 = Offset(daScostata.dx - controlPointOffset, daScostata.dy);
      } else if (latoPartenza == LatoBolla.sopra) {
        cp1 = Offset(daScostata.dx, daScostata.dy - controlPointOffset);
      } else if (latoPartenza == LatoBolla.basso) {
        cp1 = Offset(daScostata.dx, daScostata.dy + controlPointOffset);
      }

      Offset cp2 = aScostata;
      if (latoArrivo == LatoBolla.destro) {
        cp2 = Offset(aScostata.dx + controlPointOffset, aScostata.dy);
      } else if (latoArrivo == LatoBolla.sinistro) {
        cp2 = Offset(aScostata.dx - controlPointOffset, aScostata.dy);
      } else if (latoArrivo == LatoBolla.sopra) {
        cp2 = Offset(aScostata.dx, aScostata.dy - controlPointOffset);
      } else if (latoArrivo == LatoBolla.basso) {
        cp2 = Offset(aScostata.dx, aScostata.dy + controlPointOffset);
      }

      pathCurve.cubicTo(
        cp1.dx,
        cp1.dy,
        cp2.dx,
        cp2.dy,
        aScostata.dx,
        aScostata.dy,
      );
    }

    return pathCurve;
  }

  // distanza minima tra una freccia e il bordo delle bolle
  static const double margine = 18.0;

  static const double _penCurva = 36.0;
  static const double _penIncrocio = 260.0;
  static const double _penSovrapposizione = 900.0;
  static const double _penSlot = 500.0;
  static const int _slotPerLato = 3;
  static const int _giriMax = 4;

  // 0 = Est, 1 = Sud, 2 = Ovest, 3 = Nord
  static const List<int> _dx = [1, 0, -1, 0];
  static const List<int> _dy = [0, 1, 0, -1];

  // firma geometrica di un percorso
  static int firmaPercorso(
    List<Offset> pts,
    Bolla a,
    Bolla b,
    List<Bolla> tutte,
  ) {
    var minX = pts.first.dx, maxX = pts.first.dx;
    var minY = pts.first.dy, maxY = pts.first.dy;
    for (final p in pts) {
      minX = math.min(minX, p.dx);
      maxX = math.max(maxX, p.dx);
      minY = math.min(minY, p.dy);
      maxY = math.max(maxY, p.dy);
    }
    final box = Rect.fromLTRB(minX, minY, maxX, maxY).inflate(margine * 2);
    var h = 2166136261 & 0x3fffffff;
    void mix(double v) {
      h = ((h ^ (v * 2).round()) * 16777619) & 0x3fffffff;
    }

    for (final x in tutte) {
      final r = Rect.fromLTWH(
        x.posizione.dx,
        x.posizione.dy,
        x.larghezza,
        x.altezza,
      );
      if (x.id == a.id || x.id == b.id || r.overlaps(box)) {
        mix(r.left);
        mix(r.top);
        mix(r.width);
        mix(r.height);
      }
    }
    return h;
  }

  // calcola i percorsi per tutte le connessioni tra bolle di selezionate
  static Map<Connessione, List<Offset>> route({
    required List<Bolla> tutte,
    required List<Bolla> selezionate,
  }) {
    final out = <Connessione, List<Offset>>{};
    if (selezionate.isEmpty) return out;

    final ids = {for (final b in selezionate) b.id};
    final byId = {for (final b in tutte) b.id: b};

    final archi = <_Arco>[];
    for (final b in selezionate) {
      for (final c in b.connessioni) {
        final t = byId[c.idDestinazione];
        if (t == null || t.id == b.id || !ids.contains(t.id)) continue;
        archi.add(_Arco(b, t, c));
      }
    }
    if (archi.isEmpty) return out;

    Rect rectOf(Bolla b) =>
        Rect.fromLTWH(b.posizione.dx, b.posizione.dy, b.larghezza, b.altezza);

    var area = rectOf(selezionate.first);
    for (final b in selezionate) {
      area = area.expandToInclude(rectOf(b));
    }
    final frame0 = area.inflate(140);

    final ostacoli = <Rect>[];
    var frame = frame0;
    for (final b in tutte) {
      final r = rectOf(b).inflate(margine);
      if (r.overlaps(frame0)) {
        ostacoli.add(r);
        frame = frame.expandToInclude(r);
      }
    }

    final leads = <Offset>[];
    for (final e in archi) {
      e.sDa = _slots(e.da, e.conn.spilloPartenzaIndex);
      e.sA = _slots(e.a, e.conn.spilloArrivoIndex);
      for (final s in e.sDa) {
        leads.add(s.lead);
      }
      for (final s in e.sA) {
        leads.add(s.lead);
      }
    }

    final grid = _Grid.build(ostacoli, frame, leads);

    // associa gli slot ai nodi della griglia e scarta quelli bloccati
    for (final e in archi) {
      for (final lista in [e.sDa, e.sA]) {
        for (final s in lista) {
          s.nodo = grid.nodoVicino(s.lead);
        }
        lista.removeWhere((s) => s.nodo < 0 || grid.nodeBlocked[s.nodo] != 0);
      }
    }
    final da = [
      for (final e in archi)
        if (e.sDa.isNotEmpty && e.sA.isNotEmpty) e,
    ];
    if (da.isEmpty) return out;

    da.sort((p, q) {
      final dp = (p.da.centro - p.a.centro);
      final dq = (q.da.centro - q.a.centro);
      return (dp.dx.abs() + dp.dy.abs()).compareTo(dq.dx.abs() + dq.dy.abs());
    });

    final slotUse = <String, int>{};
    void usaSlot(_Slot? s, int delta) {
      if (s == null) return;
      final v = (slotUse[s.chiave] ?? 0) + delta;
      if (v <= 0) {
        slotUse.remove(s.chiave);
      } else {
        slotUse[s.chiave] = v;
      }
    }

    List<List<Offset>?> poli = List<List<Offset>?>.filled(da.length, null);
    List<List<Offset>?> migliore = List<List<Offset>?>.filled(da.length, null);
    var migliorePunteggio = 1 << 30;
    var ordine = List<int>.generate(da.length, (i) => i);

    for (var giro = 0; giro < _giriMax; giro++) {
      for (final k in ordine) {
        final e = da[k];
        if (e.nodi != null) {
          grid.usa(e.nodi!, -1);
          usaSlot(e.slotDa, -1);
          usaSlot(e.slotA, -1);
          e.nodi = null;
          e.slotDa = null;
          e.slotA = null;
          poli[k] = null;
        }
        for (final s in e.sDa) {
          s.costo = (slotUse[s.chiave] ?? 0) * _penSlot;
        }
        for (final s in e.sA) {
          s.costo = (slotUse[s.chiave] ?? 0) * _penSlot;
        }
        final r = grid.cerca(e.sDa, e.sA);
        if (r == null) continue;
        e.nodi = r.$1;
        e.slotDa = r.$2;
        e.slotA = r.$3;
        grid.usa(r.$1, 1);
        usaSlot(r.$2, 1);
        usaSlot(r.$3, 1);
        poli[k] = _poli(grid, r.$1, r.$2, r.$3);
      }

      final conteggi = List<int>.filled(da.length, 0);
      var totale = 0;
      for (var i = 0; i < da.length; i++) {
        final pi = poli[i];
        if (pi == null) continue;
        for (var j = i + 1; j < da.length; j++) {
          final pj = poli[j];
          if (pj == null) continue;
          if (_polilineeSiIncrociano(pi, pj)) {
            conteggi[i]++;
            conteggi[j]++;
            totale++;
          }
        }
      }
      if (totale < migliorePunteggio) {
        migliorePunteggio = totale;
        migliore = List<List<Offset>?>.from(poli);
      }
      if (totale == 0) break;

      ordine = List<int>.generate(da.length, (i) => i)
        ..sort((p, q) => conteggi[q].compareTo(conteggi[p]));
    }

    for (var k = 0; k < da.length; k++) {
      final p = migliore[k];
      if (p != null && p.length >= 2) out[da[k].conn] = p;
    }
    return out;
  }

  static List<_Slot> _slots(Bolla b, int? pin) {
    final r = Rect.fromLTWH(
      b.posizione.dx,
      b.posizione.dy,
      b.larghezza,
      b.altezza,
    );
    if (pin != null && pin >= 0 && pin < b.spilliRelativi.length) {
      final p = b.posizione + b.spilliRelativi[pin];
      final dists = [
        (r.right - p.dx).abs(),
        (r.bottom - p.dy).abs(),
        (p.dx - r.left).abs(),
        (p.dy - r.top).abs(),
      ];
      var dir = 0;
      for (var k = 1; k < 4; k++) {
        if (dists[k] < dists[dir]) dir = k;
      }
      final lead = switch (dir) {
        0 => Offset(r.right + margine, p.dy),
        1 => Offset(p.dx, r.bottom + margine),
        2 => Offset(r.left - margine, p.dy),
        _ => Offset(p.dx, r.top - margine),
      };
      return [_Slot(p, lead, dir, '${b.id}|pin|$pin')];
    }

    final res = <_Slot>[];
    for (var k = 1; k <= _slotPerLato; k++) {
      final f = k / (_slotPerLato + 1);
      final y = r.top + r.height * f;
      final x = r.left + r.width * f;
      res.add(
        _Slot(
          Offset(r.right, y),
          Offset(r.right + margine, y),
          0,
          '${b.id}|0|$k',
        ),
      );
      res.add(
        _Slot(
          Offset(x, r.bottom),
          Offset(x, r.bottom + margine),
          1,
          '${b.id}|1|$k',
        ),
      );
      res.add(
        _Slot(
          Offset(r.left, y),
          Offset(r.left - margine, y),
          2,
          '${b.id}|2|$k',
        ),
      );
      res.add(
        _Slot(Offset(x, r.top), Offset(x, r.top - margine), 3, '${b.id}|3|$k'),
      );
    }
    return res;
  }

  static List<Offset> _poli(_Grid g, List<int> nodi, _Slot s, _Slot t) {
    final pts = <Offset>[s.porta];
    for (final n in nodi) {
      pts.add(Offset(g.xs[n % g.w], g.ys[n ~/ g.w]));
    }
    pts.add(t.porta);

    final res = <Offset>[];
    for (final p in pts) {
      if (res.isNotEmpty && (res.last - p).distance < 0.5) continue;
      res.add(p);
      while (res.length >= 3) {
        final a = res[res.length - 3];
        final b = res[res.length - 2];
        final c = res.last;
        final collX = (a.dx - b.dx).abs() < 0.6 && (b.dx - c.dx).abs() < 0.6;
        final collY = (a.dy - b.dy).abs() < 0.6 && (b.dy - c.dy).abs() < 0.6;
        if (collX || collY) {
          res.removeAt(res.length - 2);
        } else {
          break;
        }
      }
    }
    return res;
  }

  static bool _polilineeSiIncrociano(List<Offset> p, List<Offset> q) {
    for (var i = 0; i + 1 < p.length; i++) {
      for (var j = 0; j + 1 < q.length; j++) {
        if (_segmentiSiIncrociano(p[i], p[i + 1], q[j], q[j + 1])) return true;
      }
    }
    return false;
  }

  static bool _segmentiSiIncrociano(Offset a, Offset b, Offset c, Offset d) {
    final ah = (a.dy - b.dy).abs() < 0.6;
    final av = (a.dx - b.dx).abs() < 0.6;
    final ch = (c.dy - d.dy).abs() < 0.6;
    final cv = (c.dx - d.dx).abs() < 0.6;
    if (ah && ch) {
      if ((a.dy - c.dy).abs() > 1.5) return false;
      final lo = math.max(math.min(a.dx, b.dx), math.min(c.dx, d.dx));
      final hi = math.min(math.max(a.dx, b.dx), math.max(c.dx, d.dx));
      return hi - lo > 2;
    }
    if (av && cv) {
      if ((a.dx - c.dx).abs() > 1.5) return false;
      final lo = math.max(math.min(a.dy, b.dy), math.min(c.dy, d.dy));
      final hi = math.min(math.max(a.dy, b.dy), math.max(c.dy, d.dy));
      return hi - lo > 2;
    }
    if (ah && cv) return _hv(a, b, c, d);
    if (av && ch) return _hv(c, d, a, b);
    return false;
  }

  static bool _hv(Offset h1, Offset h2, Offset v1, Offset v2) {
    final y = h1.dy;
    final x = v1.dx;
    return x > math.min(h1.dx, h2.dx) + 0.5 &&
        x < math.max(h1.dx, h2.dx) - 0.5 &&
        y > math.min(v1.dy, v2.dy) + 0.5 &&
        y < math.max(v1.dy, v2.dy) - 0.5;
  }
}

class _Slot {
  final Offset porta;
  final Offset lead;
  final int dir; // direzione di uscita dalla bolla
  final String chiave;
  int nodo = -1;
  double costo = 0;
  _Slot(this.porta, this.lead, this.dir, this.chiave);
}

class _Arco {
  final Bolla da;
  final Bolla a;
  final Connessione conn;
  List<_Slot> sDa = [];
  List<_Slot> sA = [];
  List<int>? nodi;
  _Slot? slotDa;
  _Slot? slotA;
  _Arco(this.da, this.a, this.conn);
}

class _Heap {
  final List<double> _k = [];
  final List<int> _v = [];

  bool get isNotEmpty => _k.isNotEmpty;

  void push(double key, int val) {
    _k.add(key);
    _v.add(val);
    var i = _k.length - 1;
    while (i > 0) {
      final p = (i - 1) >> 1;
      if (_k[p] <= _k[i]) break;
      _swap(p, i);
      i = p;
    }
  }

  int pop() {
    final top = _v[0];
    final lk = _k.removeLast();
    final lv = _v.removeLast();
    if (_k.isNotEmpty) {
      _k[0] = lk;
      _v[0] = lv;
      var i = 0;
      final n = _k.length;
      while (true) {
        final l = 2 * i + 1;
        final r = l + 1;
        var m = i;
        if (l < n && _k[l] < _k[m]) m = l;
        if (r < n && _k[r] < _k[m]) m = r;
        if (m == i) break;
        _swap(i, m);
        i = m;
      }
    }
    return top;
  }

  void _swap(int a, int b) {
    final tk = _k[a];
    _k[a] = _k[b];
    _k[b] = tk;
    final tv = _v[a];
    _v[a] = _v[b];
    _v[b] = tv;
  }
}

class _Grid {
  final List<double> xs;
  final List<double> ys;
  final int w;
  final int h;
  final Uint8List nodeBlocked;
  final Uint8List hBlocked; // segmento (i,j)-(i+1,j): indice j*(w-1)+i
  final Uint8List vBlocked; // segmento (i,j)-(i,j+1): indice j*w+i
  final Map<int, int> nodeUse = {};
  final Map<int, int> edgeUse = {};

  _Grid(this.xs, this.ys, this.nodeBlocked, this.hBlocked, this.vBlocked)
    : w = xs.length,
      h = ys.length;

  static _Grid build(List<Rect> ostacoli, Rect frame, List<Offset> leads) {
    final xr = <double>[frame.left, frame.right];
    final yr = <double>[frame.top, frame.bottom];
    for (final o in ostacoli) {
      xr
        ..add(o.left)
        ..add(o.right);
      yr
        ..add(o.top)
        ..add(o.bottom);
    }
    for (final p in leads) {
      xr.add(p.dx);
      yr.add(p.dy);
    }

    var gap = 60.0;
    var xs = _coordinate(xr, gap);
    var ys = _coordinate(yr, gap);
    while ((xs.length > 150 || ys.length > 150) && gap < 4000) {
      gap *= 1.4;
      xs = _coordinate(xr, gap);
      ys = _coordinate(yr, gap);
    }

    final w = xs.length;
    final h = ys.length;
    const eps = 0.01;

    bool dentro(double x, double y) {
      for (final o in ostacoli) {
        if (x > o.left + eps &&
            x < o.right - eps &&
            y > o.top + eps &&
            y < o.bottom - eps) {
          return true;
        }
      }
      return false;
    }

    final nb = Uint8List(w * h);
    for (var j = 0; j < h; j++) {
      for (var i = 0; i < w; i++) {
        nb[j * w + i] = dentro(xs[i], ys[j]) ? 1 : 0;
      }
    }
    final hb = Uint8List(math.max(0, (w - 1) * h));
    for (var j = 0; j < h; j++) {
      for (var i = 0; i < w - 1; i++) {
        hb[j * (w - 1) + i] = dentro((xs[i] + xs[i + 1]) / 2, ys[j]) ? 1 : 0;
      }
    }
    final vb = Uint8List(w * math.max(0, h - 1));
    for (var j = 0; j < h - 1; j++) {
      for (var i = 0; i < w; i++) {
        vb[j * w + i] = dentro(xs[i], (ys[j] + ys[j + 1]) / 2) ? 1 : 0;
      }
    }
    return _Grid(xs, ys, nb, hb, vb);
  }

  static List<double> _coordinate(List<double> raw, double maxGap) {
    final sorted = List<double>.from(raw)..sort();
    final uniche = <double>[];
    for (final v in sorted) {
      if (uniche.isEmpty || v - uniche.last > 0.5) uniche.add(v);
    }
    final res = <double>[];
    for (var i = 0; i < uniche.length; i++) {
      res.add(uniche[i]);
      if (i + 1 < uniche.length) {
        final g = uniche[i + 1] - uniche[i];
        if (g > maxGap) {
          final k = (g / maxGap).ceil();
          for (var j = 1; j < k; j++) {
            res.add(uniche[i] + g * j / k);
          }
        }
      }
    }
    return res;
  }

  static int _vicino(List<double> a, double v) {
    var best = 0;
    var bd = double.infinity;
    for (var i = 0; i < a.length; i++) {
      final d = (a[i] - v).abs();
      if (d < bd) {
        bd = d;
        best = i;
      }
    }
    return best;
  }

  int nodoVicino(Offset p) {
    final i = _vicino(xs, p.dx);
    final j = _vicino(ys, p.dy);
    if ((xs[i] - p.dx).abs() > 1.0 || (ys[j] - p.dy).abs() > 1.0) return -1;
    return j * w + i;
  }

  void usa(List<int> nodi, int delta) {
    for (var k = 0; k < nodi.length; k++) {
      final n = nodi[k];
      final v = (nodeUse[n] ?? 0) + delta;
      if (v <= 0) {
        nodeUse.remove(n);
      } else {
        nodeUse[n] = v;
      }
      if (k > 0) {
        final a = nodi[k - 1];
        final key = (math.min(a, n) << 1) | ((a - n).abs() == 1 ? 0 : 1);
        final e = (edgeUse[key] ?? 0) + delta;
        if (e <= 0) {
          edgeUse.remove(key);
        } else {
          edgeUse[key] = e;
        }
      }
    }
  }

  // A* da uno qualunque degli slot starts a uno qualunque degli slot goals
  (List<int>, _Slot, _Slot)? cerca(List<_Slot> starts, List<_Slot> goals) {
    if (starts.isEmpty || goals.isEmpty) return null;
    final goalMap = <int, _Slot>{for (final g in goals) g.nodo: g};
    final n = w * h;
    final dist = Float64List(n * 4)..fillRange(0, n * 4, double.infinity);
    final parent = Int32List(n * 4)..fillRange(0, n * 4, -1);
    final closed = Uint8List(n * 4);
    final heap = _Heap();
    final startOfNode = <int, _Slot>{};

    double eur(int node) {
      final x = xs[node % w];
      final y = ys[node ~/ w];
      var best = double.infinity;
      for (final g in goals) {
        final d = (g.lead.dx - x).abs() + (g.lead.dy - y).abs();
        if (d < best) best = d;
      }
      return best;
    }

    for (final s in starts) {
      final st = s.nodo * 4 + s.dir;
      if (s.costo < dist[st]) {
        dist[st] = s.costo;
        startOfNode[s.nodo] = s;
        heap.push(s.costo + eur(s.nodo), st);
      }
    }

    while (heap.isNotEmpty) {
      final st = heap.pop();
      if (closed[st] != 0) continue;
      closed[st] = 1;
      final node = st >> 2;
      final d = st & 3;

      final goal = goalMap[node];
      if (goal != null) {
        final nodi = <int>[];
        var s = st;
        while (s != -1) {
          nodi.add(s >> 2);
          s = parent[s];
        }
        final rev = nodi.reversed.toList();
        final start = startOfNode[rev.first];
        if (start == null) return null;
        return (rev, start, goal);
      }

      final i = node % w;
      final j = node ~/ w;
      final gCur = dist[st];

      for (var nd = 0; nd < 4; nd++) {
        if (nd == ((d + 2) & 3)) continue;
        final ni = i + ArrowRouter._dx[nd];
        final nj = j + ArrowRouter._dy[nd];
        if (ni < 0 || nj < 0 || ni >= w || nj >= h) continue;
        final nn = nj * w + ni;
        if (nodeBlocked[nn] != 0) continue;
        if (nd == 0 && hBlocked[j * (w - 1) + i] != 0) continue;
        if (nd == 2 && hBlocked[j * (w - 1) + ni] != 0) continue;
        if (nd == 1 && vBlocked[j * w + i] != 0) continue;
        if (nd == 3 && vBlocked[nj * w + i] != 0) continue;

        var cost = (xs[ni] - xs[i]).abs() + (ys[nj] - ys[j]).abs();
        if (nd != d) cost += ArrowRouter._penCurva;
        final key = (math.min(node, nn) << 1) | (nd & 1);
        final ue = edgeUse[key];
        if (ue != null) cost += ArrowRouter._penSovrapposizione * ue;
        final un = nodeUse[nn];
        if (un != null) cost += ArrowRouter._penIncrocio * un;
        final gl = goalMap[nn];
        if (gl != null) {
          cost +=
              gl.costo + (nd != ((gl.dir + 2) & 3) ? ArrowRouter._penCurva : 0);
        }

        final ns = nn * 4 + nd;
        final ng = gCur + cost;
        if (ng < dist[ns]) {
          dist[ns] = ng;
          parent[ns] = st;
          heap.push(ng + eur(nn), ns);
        }
      }
    }
    return null;
  }
}
