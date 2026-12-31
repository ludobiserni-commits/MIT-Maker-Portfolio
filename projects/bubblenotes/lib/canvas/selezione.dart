import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

import '../models/media_object.dart';
import '../models/stroke.dart';

// rettangolo che racchiude tutto quello preso col lazo
Rect? ingombroSelezione(
  List<Bolla> bolle,
  Set<String> bolleSelezionate,
  List<Stroke> strokeSelezionati,
  Map<String, List<Stroke>> strokeSelezionatiInBolla,
  List<MediaObject> mediaSelezionati,
) {
  double minX = double.infinity, minY = double.infinity;
  double maxX = -double.infinity, maxY = -double.infinity;

  void includeRect(Rect r) {
    if (r.left < minX) minX = r.left;
    if (r.top < minY) minY = r.top;
    if (r.right > maxX) maxX = r.right;
    if (r.bottom > maxY) maxY = r.bottom;
  }

  void includePoint(Offset p, double pad) {
    if (p.dx - pad < minX) minX = p.dx - pad;
    if (p.dy - pad < minY) minY = p.dy - pad;
    if (p.dx + pad > maxX) maxX = p.dx + pad;
    if (p.dy + pad > maxY) maxY = p.dy + pad;
  }

  for (final b in bolle) {
    if (bolleSelezionate.contains(b.id)) {
      includeRect(
        Rect.fromLTWH(b.posizione.dx, b.posizione.dy, b.larghezza, b.altezza),
      );
    }
  }
  for (final s in strokeSelezionati) {
    final pad = math.max(2.0, s.spessoreBase / 2);
    for (final pt in s.punti) {
      includePoint(pt.posizione, pad);
    }
  }
  for (final entry in strokeSelezionatiInBolla.entries) {
    final idx = bolle.indexWhere((b) => b.id == entry.key);
    if (idx < 0) continue;
    final bPos = bolle[idx].posizione;
    for (final s in entry.value) {
      final pad = math.max(2.0, s.spessoreBase / 2);
      for (final pt in s.punti) {
        includePoint(pt.posizione + bPos, pad);
      }
    }
  }
  for (final m in mediaSelezionati) {
    final center = m.posizione + Offset(m.larghezza / 2, m.altezza / 2);
    final c = math.cos(m.rotationRadians);
    final s = math.sin(m.rotationRadians);
    Offset rotate(Offset point) {
      final delta = point - center;
      return center +
          Offset(delta.dx * c - delta.dy * s, delta.dx * s + delta.dy * c);
    }

    final corners = [
      m.posizione,
      m.posizione + Offset(m.larghezza, 0),
      m.posizione + Offset(0, m.altezza),
      m.posizione + Offset(m.larghezza, m.altezza),
    ].map(rotate);
    var left = double.infinity;
    var top = double.infinity;
    var right = double.negativeInfinity;
    var bottom = double.negativeInfinity;
    for (final point in corners) {
      left = math.min(left, point.dx);
      top = math.min(top, point.dy);
      right = math.max(right, point.dx);
      bottom = math.max(bottom, point.dy);
    }
    includeRect(Rect.fromLTRB(left, top, right, bottom));
  }

  if (!minX.isFinite || !minY.isFinite || !maxX.isFinite || !maxY.isFinite) {
    return null;
  }
  return Rect.fromLTRB(minX, minY, maxX, maxY);
}
