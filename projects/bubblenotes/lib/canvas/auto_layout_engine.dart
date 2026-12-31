import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui';

import '../models/note_document.dart';
import '../models/stroke.dart';

enum AutoLayoutVariant { original, tree, radial, graph }

class AutoLayoutEngine {
  static Map<String, Offset> compute({
    required NoteDocument document,
    required Iterable<Bolla> selected,
    required Rect bounds,
    required AutoLayoutVariant variant,
  }) {
    final selectedIds = selected.map((b) => b.id).toSet();
    final allSelected = selected.toList();
    if (allSelected.isEmpty) return const {};

    final byId = {for (final b in document.bolle) b.id: b};

    final physical = <String, Map<String, Set<TipoFreccia>>>{};
    for (final b in allSelected) {
      physical[b.id] = {};
      for (final c in b.connessioni) {
        if (!selectedIds.contains(c.idDestinazione)) continue;
        physical[b.id]!.putIfAbsent(c.idDestinazione, () => {}).add(c.tipo);
      }
    }

    final directedOut = <String, Set<String>>{
      for (final id in selectedIds) id: {},
    };
    final directedIn = <String, Set<String>>{
      for (final id in selectedIds) id: {},
    };
    final neutralEdges = <String, Set<String>>{
      for (final id in selectedIds) id: {},
    };

    for (final u in selectedIds) {
      for (final v in selectedIds) {
        final uToV = physical[u]?[v] ?? {};
        final vToU = physical[v]?[u] ?? {};
        if (uToV.isEmpty && vToU.isEmpty) continue;

        if (u == v) {
          if (uToV.any(_isForward) || uToV.any(_isInverse)) {
            directedOut[u]!.add(v);
            directedIn[v]!.add(u);
          }
          continue;
        }

        final hasForward = uToV.any(_isForward) || vToU.any(_isInverse);
        final hasBackward = uToV.any(_isInverse) || vToU.any(_isForward);
        final hasNeutral = uToV.any(_isNeutral) || vToU.any(_isNeutral);

        if ((hasForward && hasBackward) ||
            (hasNeutral && !hasForward && !hasBackward)) {
          neutralEdges[u]!.add(v);
          neutralEdges[v]!.add(u);
        } else if (hasForward) {
          directedOut[u]!.add(v);
          directedIn[v]!.add(u);
        }
      }
    }

    final tarjanAdj = <String, List<String>>{
      for (final id in selectedIds) id: directedOut[id]!.toList(),
    };
    final tarjan = _TarjanSCCSimple(tarjanAdj);
    final sccs = tarjan.compute();
    final inLoopIds = <String>{};
    for (final scc in sccs) {
      if (scc.length > 1) {
        inLoopIds.addAll(scc);
      } else if (scc.length == 1) {
        final node = scc.first;
        if (directedOut[node]!.contains(node)) {
          inLoopIds.add(node);
        }
      }
    }

    for (final b in allSelected) {
      b.inLoop = inLoopIds.contains(b.id);
    }

    final levels = <String, int>{for (final id in selectedIds) id: 1};

    final roots = <String>[];
    for (final id in selectedIds) {
      if (byId[id]!.hasCrown || directedIn[id]!.isEmpty) {
        roots.add(id);
      }
    }
    if (roots.isEmpty && selectedIds.isNotEmpty) {
      var best = selectedIds.first;
      var maxOut = -1;
      for (final id in selectedIds) {
        if (directedOut[id]!.length > maxOut) {
          maxOut = directedOut[id]!.length;
          best = id;
        }
      }
      roots.add(best);
    }

    final queue = DoubleLinkedQueue<String>();
    for (final r in roots) {
      levels[r] = 1;
      queue.add(r);
    }

    final visitedCount = <String, int>{for (final id in selectedIds) id: 0};
    while (queue.isNotEmpty) {
      final u = queue.removeFirst();
      final currentLvl = levels[u]!;

      for (final v in neutralEdges[u]!) {
        if (levels[v]! != currentLvl) {
          levels[v] = currentLvl;
        }
      }

      for (final v in directedOut[u]!) {
        final count = visitedCount[v]! + 1;
        visitedCount[v] = count;
        if (count < 20) {
          final nextLvl = currentLvl + 1;
          if (nextLvl > levels[v]!) {
            levels[v] = nextLvl;
            queue.add(v);
          }
        }
      }
    }

    for (final id in selectedIds) {
      byId[id]?.gradoGerarchico = levels[id] ?? 1;
    }

    final avgW =
        allSelected.map((b) => b.larghezza).reduce((a, b) => a + b) /
        allSelected.length;
    final avgH =
        allSelected.map((b) => b.altezza).reduce((a, b) => a + b) /
        allSelected.length;
    final gap = math.max(65.0, math.min(200.0, (avgW + avgH) * 0.38));

    final effectiveVariant = allSelected.length == 1
        ? AutoLayoutVariant.graph
        : variant;

    if (effectiveVariant == AutoLayoutVariant.tree) {
      final positions = _sortTree(allSelected, bounds);
      return positions;
    }

    final positions = switch (effectiveVariant) {
      AutoLayoutVariant.tree => _sortTree(allSelected, bounds),
      AutoLayoutVariant.radial => _layoutRadialSector(allSelected, levels, gap),
      AutoLayoutVariant.graph || AutoLayoutVariant.original =>
        _layoutForceAnnealing(allSelected, directedOut, gap),
    };

    _centerInBounds(positions, allSelected, bounds);
    _relax(
      positions: positions,
      movable: allSelected,
      bounds: bounds,
      gap: gap,
    );

    return positions;
  }

  static Map<String, Offset> _sortTree(List<Bolla> bubbles, Rect bounds) {
    if (bubbles.isEmpty) return const {};

    const double hGap = 40.0;
    const double vGap = 60.0;

    final byId = {for (final b in bubbles) b.id: b};
    final selectedIds = bubbles.map((b) => b.id).toSet();

    // figli di ogni bolla all'interno della selezione
    final graph = bubbles;
    final connections = <String, List<String>>{
      for (final b in graph)
        b.id: b.connessioni
            .map((c) => c.idDestinazione)
            .where(
              (targetId) => selectedIds.contains(targetId) && targetId != b.id,
            )
            .toSet()
            .toList(),
    };

    final state = <String, int>{}; // 1 = on current path, 2 = finished
    void dfs(String node) {
      state[node] = 1;
      final kids = List<String>.from(connections[node] ?? const []);
      for (final child in kids) {
        if (state[child] == 1) {
          connections[node]!.remove(child);
        } else if (!state.containsKey(child)) {
          dfs(child);
        }
      }
      state[node] = 2;
    }

    final hasIncoming = <String>{
      for (final u in graph)
        for (final c in connections[u.id]!) c,
    };
    final roots = [
      for (final n in graph)
        if (!hasIncoming.contains(n.id)) n.id,
    ];
    final initialRoots = roots.isNotEmpty ? roots : [graph.first.id];

    final order = [...initialRoots, ...graph.map((n) => n.id)];
    for (final n in order) {
      if (!state.containsKey(n)) {
        dfs(n);
      }
    }

    final depth = <String, int>{for (final n in graph) n.id: 0};
    final inDeg = <String, int>{for (final n in graph) n.id: 0};
    for (final n in graph) {
      for (final c in connections[n.id]!) {
        inDeg[c] = (inDeg[c] ?? 0) + 1;
      }
    }
    final queue = [
      for (final n in graph)
        if ((inDeg[n.id] ?? 0) == 0) n.id,
    ];
    while (queue.isNotEmpty) {
      final n = queue.removeLast();
      for (final c in connections[n]!) {
        depth[c] = math.max(depth[c]!, depth[n]! + 1);
        inDeg[c] = inDeg[c]! - 1;
        if (inDeg[c] == 0) {
          queue.add(c);
        }
      }
    }

    for (final b in graph) {
      b.gradoGerarchico = (depth[b.id] ?? 0) + 1;
    }

    final children = <String, List<String>>{for (final n in graph) n.id: []};
    final hasParent = <String>{};
    for (final n in graph) {
      for (final c in connections[n.id]!) {
        if (depth[c] == depth[n.id]! + 1 && !hasParent.contains(c)) {
          children[n.id]!.add(c);
          hasParent.add(c);
        }
      }
    }

    final maxDepth = graph.map((n) => depth[n.id]!).reduce(math.max);
    final layerH = List<double>.filled(maxDepth + 1, 0.0);
    for (final n in graph) {
      layerH[depth[n.id]!] = math.max(layerH[depth[n.id]!], n.altezza);
    }

    final layerCenterY = <double>[];
    double top = 0.0;
    for (final h in layerH) {
      layerCenterY.add(top + h / 2.0);
      top += h + vGap;
    }
    final totalHeight = top - vGap;

    final span = <String, double>{};

    double subtreeWidth(String node) {
      final kids = children[node]!;
      if (kids.isEmpty) {
        span[node] = byId[node]!.larghezza;
      } else {
        final kidsW =
            kids.map(subtreeWidth).reduce((a, b) => a + b) +
            hGap * (kids.length - 1);
        span[node] = math.max(byId[node]!.larghezza, kidsW);
      }
      return span[node]!;
    }

    final pos = <String, Offset>{};

    void place(String node, double left) {
      pos[node] = Offset(left + span[node]! / 2.0, layerCenterY[depth[node]!]);
      final kids = children[node]!;
      if (kids.isEmpty) return;

      final kidsW =
          kids.map((k) => span[k]!).reduce((a, b) => a + b) +
          hGap * (kids.length - 1);
      double x = left + (span[node]! - kidsW) / 2.0;
      for (final k in kids) {
        place(k, x);
        x += span[k]! + hGap;
      }
    }

    final layoutRoots = [
      for (final n in graph)
        if (!hasParent.contains(n.id)) n.id,
    ];
    for (final r in layoutRoots) {
      subtreeWidth(r);
    }

    double x = 0.0;
    for (final r in layoutRoots) {
      place(r, x);
      x += span[r]! + hGap;
    }
    final totalWidth = x - hGap;

    final centerOrigin = bounds.center;
    final result = <String, Offset>{};
    for (final n in graph) {
      final cx = pos[n.id]!.dx - totalWidth / 2.0 + centerOrigin.dx;
      final cy = pos[n.id]!.dy - totalHeight / 2.0 + centerOrigin.dy;
      result[n.id] = Offset(cx - n.larghezza / 2.0, cy - n.altezza / 2.0);
    }

    return result;
  }

  static Map<String, Offset> _layoutRadialSector(
    List<Bolla> bubbles,
    Map<String, int> levels,
    double gap,
  ) {
    final result = <String, Offset>{};

    final byLevel = <int, List<Bolla>>{};
    for (final b in bubbles) {
      final lvl = levels[b.id] ?? 1;
      byLevel.putIfAbsent(lvl, () => []).add(b);
    }
    final levelKeys = byLevel.keys.toList()..sort();

    for (final lvl in levelKeys) {
      final ring = byLevel[lvl]!;
      if (lvl == levelKeys.first) {
        final radius = ring.length == 1 ? 0.0 : gap * 1.2;
        for (var i = 0; i < ring.length; i++) {
          final angle = -math.pi / 2 + (2 * math.pi * i / ring.length);
          final b = ring[i];
          result[b.id] = Offset(
            math.cos(angle) * radius - b.larghezza / 2,
            math.sin(angle) * radius - b.altezza / 2,
          );
        }
        continue;
      }

      final maxDim = ring
          .map((b) => math.max(b.larghezza, b.altezza))
          .fold<double>(0.0, math.max);
      final radius = (lvl - levelKeys.first) * (maxDim + gap * 1.4);

      for (var i = 0; i < ring.length; i++) {
        final angle = -math.pi / 2 + (2 * math.pi * i / ring.length);
        final b = ring[i];
        result[b.id] = Offset(
          math.cos(angle) * radius - b.larghezza / 2,
          math.sin(angle) * radius - b.altezza / 2,
        );
      }
    }

    return result;
  }

  static Map<String, Offset> _layoutForceAnnealing(
    List<Bolla> bubbles,
    Map<String, Set<String>> directedOut,
    double gap,
  ) {
    final result = <String, Offset>{};
    final n = bubbles.length;
    final byId = {for (final bubble in bubbles) bubble.id: bubble};
    final r = math.max(gap * 2.2, n * gap / math.pi);

    for (var i = 0; i < n; i++) {
      final angle = -math.pi / 2 + (math.pi * 2 * i / n);
      final b = bubbles[i];
      result[b.id] = Offset(
        math.cos(angle) * r - b.larghezza / 2,
        math.sin(angle) * r - b.altezza / 2,
      );
    }

    var temp = gap * 2.5;
    const coolRate = 0.975;

    for (var step = 0; step < 250; step++) {
      final delta = {for (final b in bubbles) b.id: Offset.zero};

      for (var i = 0; i < n; i++) {
        for (var j = i + 1; j < n; j++) {
          final a = bubbles[i];
          final b = bubbles[j];
          final ac = result[a.id]! + Offset(a.larghezza / 2, a.altezza / 2);
          final bc = result[b.id]! + Offset(b.larghezza / 2, b.altezza / 2);
          final diff = ac - bc;
          final d = math.max(1.0, diff.distance);
          final desired =
              (a.larghezza + b.larghezza + a.altezza + b.altezza) / 4 +
              gap * 1.2;
          final push = diff / d * (desired * desired / d) * 0.025;
          delta[a.id] = delta[a.id]! + push;
          delta[b.id] = delta[b.id]! - push;
        }
      }

      for (final a in bubbles) {
        final ac = result[a.id]! + Offset(a.larghezza / 2, a.altezza / 2);
        for (final targetId in directedOut[a.id]!) {
          final b = byId[targetId];
          if (b == null || b.id == a.id) continue;
          final bc = result[b.id]! + Offset(b.larghezza / 2, b.altezza / 2);
          final diff = bc - ac;
          final d = math.max(1.0, diff.distance);
          final pull = diff / d * (d - gap * 1.5) * 0.04;
          delta[a.id] = delta[a.id]! + pull;
          delta[b.id] = delta[b.id]! - pull;
        }
      }

      for (final b in bubbles) {
        final disp = delta[b.id]!;
        final dMag = math.max(0.001, disp.distance);
        final cappedDisp = disp / dMag * math.min(dMag, temp);
        result[b.id] = result[b.id]! + cappedDisp;
      }

      temp *= coolRate;
    }

    return result;
  }

  static void _centerInBounds(
    Map<String, Offset> positions,
    List<Bolla> bubbles,
    Rect bounds,
  ) {
    if (positions.isEmpty) return;
    var left = double.infinity, top = double.infinity;
    var right = -double.infinity, bottom = -double.infinity;
    for (final b in bubbles) {
      final p = positions[b.id] ?? b.posizione;
      left = math.min(left, p.dx);
      top = math.min(top, p.dy);
      right = math.max(right, p.dx + b.larghezza);
      bottom = math.max(bottom, p.dy + b.altezza);
    }
    final rect = Rect.fromLTRB(left, top, right, bottom);

    final scaleX = bounds.width / math.max(1.0, rect.width);
    final scaleY = bounds.height / math.max(1.0, rect.height);
    final scaleFactor = math.max(0.60, math.min(1.0, math.min(scaleX, scaleY)));

    final layoutCenter = rect.center;
    for (final id in positions.keys.toList()) {
      final p = positions[id]!;
      if (scaleFactor < 1.0) {
        final rel = p - layoutCenter;
        positions[id] = layoutCenter + rel * scaleFactor;
      }
    }

    final shift = bounds.center - layoutCenter;
    for (final id in positions.keys.toList()) {
      positions[id] = positions[id]! + shift;
    }
  }

  static void _relax({
    required Map<String, Offset> positions,
    required List<Bolla> movable,
    required Rect bounds,
    required double gap,
  }) {
    final movableIds = positions.keys.toSet();

    Rect rectOf(Bolla b) => Rect.fromLTWH(
      positions[b.id]?.dx ?? b.posizione.dx,
      positions[b.id]?.dy ?? b.posizione.dy,
      b.larghezza,
      b.altezza,
    );

    for (final b in movable) {
      if (positions.containsKey(b.id)) {
        positions[b.id] = _clamp(positions[b.id]!, b, bounds);
      }
    }

    for (var step = 0; step < 160; step++) {
      final delta = {for (final id in movableIds) id: Offset.zero};

      for (var i = 0; i < movable.length; i++) {
        for (var j = i + 1; j < movable.length; j++) {
          final a = movable[i];
          final b = movable[j];
          if (!positions.containsKey(a.id) || !positions.containsKey(b.id)) {
            continue;
          }

          final ar = rectOf(a).inflate(gap * 0.15);
          final br = rectOf(b).inflate(gap * 0.15);
          if (!ar.overlaps(br)) continue;

          final diff = ar.center - br.center;
          final dir = diff.distance < 0.1
              ? const Offset(1, 0)
              : diff / diff.distance;
          final overlapX = math.min(ar.right - br.left, br.right - ar.left);
          final overlapY = math.min(ar.bottom - br.top, br.bottom - ar.top);
          final pushMag = math.min(overlapX, overlapY) + 6.0;

          if (a.isAnchored && !b.isAnchored) {
            delta[b.id] = delta[b.id]! - dir * pushMag * 0.8;
          } else if (!a.isAnchored && b.isAnchored) {
            delta[a.id] = delta[a.id]! + dir * pushMag * 0.8;
          } else {
            final factor = (a.isAnchored && b.isAnchored) ? 0.3 : 0.45;
            delta[a.id] = delta[a.id]! + dir * pushMag * factor;
            delta[b.id] = delta[b.id]! - dir * pushMag * factor;
          }
        }
      }

      var moved = false;
      for (final b in movable) {
        if (!positions.containsKey(b.id)) continue;
        final next = _clamp(positions[b.id]! + delta[b.id]!, b, bounds);
        if ((next - positions[b.id]!).distance > 0.05) moved = true;
        positions[b.id] = next;
      }
      if (!moved) break;
    }
  }

  static Offset _clamp(Offset p, Bolla b, Rect bounds) {
    final maxX = math.max(bounds.left, bounds.right - b.larghezza);
    final maxY = math.max(bounds.top, bounds.bottom - b.altezza);
    return Offset(p.dx.clamp(bounds.left, maxX), p.dy.clamp(bounds.top, maxY));
  }

  static bool _isForward(TipoFreccia tipo) => switch (tipo) {
    TipoFreccia.freccia ||
    TipoFreccia.zigrinata ||
    TipoFreccia.puntaTonda ||
    TipoFreccia.diamante ||
    TipoFreccia.tratteggiataLarga ||
    TipoFreccia.frecciaPiena ||
    TipoFreccia.parallela => true,
    _ => false,
  };

  static bool _isInverse(TipoFreccia tipo) => switch (tipo) {
    TipoFreccia.inversa || TipoFreccia.doppiaInversa => true,
    _ => false,
  };

  static bool _isNeutral(TipoFreccia tipo) => switch (tipo) {
    TipoFreccia.linea || TipoFreccia.doppiaFreccia => true,
    _ => false,
  };
}

// TARJAN SCC FOR DIRECTED LOOPS

class _TarjanSCCSimple {
  final Map<String, List<String>> adj;
  final Map<String, int> _index = {};
  final Map<String, int> _lowlink = {};
  final List<String> _stack = [];
  final Set<String> _onStack = {};
  int _idx = 0;
  final List<List<String>> _sccs = [];

  _TarjanSCCSimple(this.adj);

  List<List<String>> compute() {
    for (final v in adj.keys) {
      if (!_index.containsKey(v)) {
        _strongconnect(v);
      }
    }
    return _sccs;
  }

  void _strongconnect(String v) {
    _index[v] = _idx;
    _lowlink[v] = _idx;
    _idx++;
    _stack.add(v);
    _onStack.add(v);

    for (final w in adj[v] ?? const []) {
      if (!_index.containsKey(w)) {
        _strongconnect(w);
        _lowlink[v] = math.min(_lowlink[v]!, _lowlink[w]!);
      } else if (_onStack.contains(w)) {
        _lowlink[v] = math.min(_lowlink[v]!, _index[w]!);
      }
    }

    if (_lowlink[v] == _index[v]) {
      final scc = <String>[];
      String w;
      do {
        w = _stack.removeLast();
        _onStack.remove(w);
        scc.add(w);
      } while (w != v);
      _sccs.add(scc);
    }
  }
}
