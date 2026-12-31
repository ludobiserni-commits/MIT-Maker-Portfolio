import 'dart:math' as math;
import 'dart:ui';

import '../models/stroke.dart';

class StrokeSmoother {
  static void smoothLatestPointInPlace(List<PuntoInk> pts) {
    final n = pts.length;
    if (n < 3) return;

    final i = n - 2;
    final prev = pts[i - 1].posizione;
    final curr = pts[i].posizione;
    final succ = pts[i + 1].posizione;

    final v1 = curr - prev;
    final v2 = succ - curr;
    final len1 = v1.distance;
    final len2 = v2.distance;
    if (len1 < 0.001 || len2 < 0.001) return;

    final cosAngle = (v1.dx * v2.dx + v1.dy * v2.dy) / (len1 * len2);
    if (cosAngle < 0.42) return;

    pts[i] = PuntoInk(
      Offset(
        prev.dx * 0.20 + curr.dx * 0.60 + succ.dx * 0.20,
        prev.dy * 0.20 + curr.dy * 0.60 + succ.dy * 0.20,
      ),
      pts[i].pressione,
    );
  }

  static List<PuntoInk> smoothAndSimplify(
    List<PuntoInk> raw, {
    double rdpEpsilon = 0.05,
    int smoothPasses = 1,
  }) {
    if (raw.length <= 2) {
      return List<PuntoInk>.from(raw);
    }

    var pts = List<PuntoInk>.from(raw);

    // smoothing leggero preservando gli spigoli
    for (int pass = 0; pass < smoothPasses; pass++) {
      final next = <PuntoInk>[pts.first];
      for (int i = 1; i < pts.length - 1; i++) {
        final prev = pts[i - 1].posizione;
        final curr = pts[i].posizione;
        final succ = pts[i + 1].posizione;

        final v1 = curr - prev;
        final v2 = succ - curr;
        final len1 = v1.distance;
        final len2 = v2.distance;

        bool isSharpTurn = false;
        if (len1 > 0.001 && len2 > 0.001) {
          final cosAngle = (v1.dx * v2.dx + v1.dy * v2.dy) / (len1 * len2);
          if (cosAngle < 0.42) {
            isSharpTurn = true;
          }
        }

        if (isSharpTurn) {
          next.add(pts[i]);
        } else {
          final smoothedPos = Offset(
            prev.dx * 0.20 + curr.dx * 0.60 + succ.dx * 0.20,
            prev.dy * 0.20 + curr.dy * 0.60 + succ.dy * 0.20,
          );
          final smoothedPress =
              (pts[i - 1].pressione * 0.20 +
                      pts[i].pressione * 0.60 +
                      pts[i + 1].pressione * 0.20)
                  .clamp(0.0, 1.0);
          next.add(PuntoInk(smoothedPos, smoothedPress));
        }
      }
      next.add(pts.last);
      pts = next;
    }

    // rimuove solo i punti praticamente collineari sui tratti dritti
    return _rdp(pts, rdpEpsilon);
  }

  static List<PuntoInk> _rdp(List<PuntoInk> points, double epsilon) {
    if (points.length <= 2) return List<PuntoInk>.from(points);

    double maxDist = 0.0;
    int index = 0;
    final start = points.first.posizione;
    final end = points.last.posizione;

    for (int i = 1; i < points.length - 1; i++) {
      final d = _perpendicularDistance(points[i].posizione, start, end);
      if (d > maxDist) {
        maxDist = d;
        index = i;
      }
    }

    if (maxDist > epsilon) {
      final left = _rdp(points.sublist(0, index + 1), epsilon);
      final right = _rdp(points.sublist(index), epsilon);
      return [...left.sublist(0, left.length - 1), ...right];
    }

    return [points.first, points.last];
  }

  static double _perpendicularDistance(Offset p, Offset a, Offset b) {
    final dx = b.dx - a.dx;
    final dy = b.dy - a.dy;
    final lenSq = dx * dx + dy * dy;
    if (lenSq < 1e-9) {
      return (p - a).distance;
    }
    final num = ((p.dx - a.dx) * dy - (p.dy - a.dy) * dx).abs();
    return num / math.sqrt(lenSq);
  }
}
