import 'dart:math' as math;
import 'dart:ui';

import '../models/stroke.dart';

// stato visivo animato di una bolla per espansione morfica fluida
class BubbleVisualState {
  double larghezza;
  double altezza;
  double raggioBordo;
  double targetLarghezza;
  double targetAltezza;
  double targetRaggio;

  BubbleVisualState({
    required this.larghezza,
    required this.altezza,
    this.raggioBordo = 16.0,
  }) : targetLarghezza = larghezza,
       targetAltezza = altezza,
       targetRaggio = raggioBordo;

  factory BubbleVisualState.fromBolla(Bolla bolla, {double raggio = 16.0}) =>
      BubbleVisualState(
        larghezza: bolla.larghezza,
        altezza: bolla.altezza,
        raggioBordo: raggio,
      );

  void syncTargetFrom(Bolla bolla, {double raggio = 16.0}) {
    targetLarghezza = bolla.larghezza;
    targetAltezza = bolla.altezza;
    targetRaggio = raggio;
  }

  bool get isAnimating =>
      (targetLarghezza - larghezza).abs() > 0.3 ||
      (targetAltezza - altezza).abs() > 0.3 ||
      (targetRaggio - raggioBordo).abs() > 0.2;

  void setTarget({
    required double larghezza,
    required double altezza,
    double? raggio,
  }) {
    targetLarghezza = larghezza;
    targetAltezza = altezza;
    if (raggio != null) targetRaggio = raggio;
  }

  // ritorna true se l'animazione è ancora in corso
  bool tick({double stiffness = 0.48, double morphBoost = 6.0}) {
    final prevL = larghezza;
    final prevA = altezza;

    larghezza += (targetLarghezza - larghezza) * stiffness;
    altezza += (targetAltezza - altezza) * stiffness;

    final delta =
        ((targetLarghezza - prevL).abs() + (targetAltezza - prevA).abs()) / 2;
    final morphTarget = delta > 0.5 ? targetRaggio + morphBoost : targetRaggio;
    raggioBordo += (morphTarget - raggioBordo) * (stiffness * 1.6);

    return isAnimating;
  }

  Rect get rect => Rect.fromLTWH(0, 0, larghezza, altezza);
}

// coordina gli stati visivi animati per tutte le bolle
class BubbleAnimator {
  final Map<String, BubbleVisualState> _states = {};
  static const double _raggioBase = 16.0;
  static const double _espansione = 8.0;
  static const double _margineMin = 16.0;
  static const double _margineMax = 80.0;

  BubbleVisualState stateFor(Bolla bolla) => _states.putIfAbsent(
    bolla.id,
    () => BubbleVisualState.fromBolla(bolla, raggio: _raggioBase),
  );

  void registerSpawn(Bolla bolla) {
    final s = BubbleVisualState(
      larghezza: 0.0,
      altezza: 0.0,
      raggioBordo: bolla.larghezza / 2,
    );
    s.setTarget(
      larghezza: bolla.larghezza,
      altezza: bolla.altezza,
      raggio: _raggioBase,
    );
    _states[bolla.id] = s;
  }

  void syncAll(List<Bolla> bolle) {
    for (final bolla in bolle) {
      final s = stateFor(bolla);
      s.syncTargetFrom(bolla, raggio: _raggioBase);
    }
    final ids = bolle.map((b) => b.id).toSet();
    _states.removeWhere((id, _) => !ids.contains(id));
  }

  Offset expandIfNeeded(
    Bolla bolla,
    Offset posInBolla, {
    double zoomScale = 1.0,
    Rect? bounds,
  }) {
    final s = stateFor(bolla);
    var changed = false;
    var shiftX = 0.0;
    var shiftY = 0.0;
    final sizeFactor = math.max(
      0.75,
      math.min(bolla.larghezza, bolla.altezza) / 220.0,
    );
    final zoomFactor = 1.0 / math.max(0.35, zoomScale);
    final margine = (_margineMax * sizeFactor * zoomFactor).clamp(
      _margineMin,
      _margineMax,
    );

    if (posInBolla.dx > bolla.larghezza - margine) {
      final room = bounds == null
          ? _espansione
          : math.max(0.0, bounds.right - bolla.posizione.dx - bolla.larghezza);
      final growth = math.min(_espansione, room);
      if (growth > 0) {
        bolla.larghezza += growth;
        changed = true;
      }
    } else if (posInBolla.dx < margine) {
      final room = bounds == null
          ? _espansione
          : math.max(0.0, bolla.posizione.dx - bounds.left);
      final growth = math.min(_espansione, room);
      if (growth > 0) {
        bolla.posizione = Offset(
          bolla.posizione.dx - growth,
          bolla.posizione.dy,
        );
        bolla.larghezza += growth;
        shiftX = growth;
        changed = true;
      }
    }

    if (posInBolla.dy > bolla.altezza - margine) {
      final room = bounds == null
          ? _espansione
          : math.max(0.0, bounds.bottom - bolla.posizione.dy - bolla.altezza);
      final growth = math.min(_espansione, room);
      if (growth > 0) {
        bolla.altezza += growth;
        changed = true;
      }
    } else if (posInBolla.dy < margine) {
      final room = bounds == null
          ? _espansione
          : math.max(0.0, bolla.posizione.dy - bounds.top);
      final growth = math.min(_espansione, room);
      if (growth > 0) {
        bolla.posizione = Offset(
          bolla.posizione.dx,
          bolla.posizione.dy - growth,
        );
        bolla.altezza += growth;
        shiftY = growth;
        changed = true;
      }
    }

    if (changed) {
      if (shiftX != 0.0 || shiftY != 0.0) {
        for (final stroke in bolla.strokes) {
          for (final p in stroke.punti) {
            p.posizione = Offset(
              p.posizione.dx + shiftX,
              p.posizione.dy + shiftY,
            );
          }
        }
      }
      s.setTarget(
        larghezza: bolla.larghezza,
        altezza: bolla.altezza,
        raggio: _raggioBase + 8,
      );
    }
    return Offset(shiftX, shiftY);
  }

  void onResize(Bolla bolla) {
    stateFor(bolla).setTarget(
      larghezza: bolla.larghezza,
      altezza: bolla.altezza,
      raggio: _raggioBase,
    );
  }

  // allinea subito il rendering al modello
  void snapFrom(Bolla bolla, {double raggio = _raggioBase}) {
    final s = stateFor(bolla);
    s.larghezza = bolla.larghezza;
    s.altezza = bolla.altezza;
    s.raggioBordo = raggio;
    s.targetLarghezza = bolla.larghezza;
    s.targetAltezza = bolla.altezza;
    s.targetRaggio = raggio;
  }

  bool get hasActiveAnimations =>
      _states.values.any((state) => state.isAnimating);

  bool tickAll() {
    var animating = false;
    for (final state in _states.values) {
      if (state.tick()) animating = true;
    }
    return animating;
  }

  Map<String, BubbleVisualState> get states => _states;
}
