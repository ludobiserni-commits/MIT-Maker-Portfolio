part of '../canvas_painter.dart';

extension PitturaBolle on CanvasPainter {
  void _disegnaBollaRender(
    Canvas canvas,
    Bolla bolla, {
    bool fantasma = false,
    Color? coloreSfondoOverride,
  }) {
    final visual = _visual(bolla);
    final area = Rect.fromLTWH(
      bolla.posizione.dx,
      bolla.posizione.dy,
      visual.larghezza,
      visual.altezza,
    );
    final rrect = RRect.fromRectAndRadius(
      area,
      Radius.circular(visual.raggioBordo),
    );
    final alpha = fantasma ? 0.4 : 1.0;

    final trasparente = tema == PacchettoGrafico.trasparente;
    final lavagna = tema == PacchettoGrafico.lavagna;
    final neon = tema == PacchettoGrafico.neon;
    final minimalista = tema == PacchettoGrafico.minimalista;

    final noSfondo =
        (trasparente || minimalista) && coloreSfondoOverride == null;

    if (!noSfondo) {
      if (!fantasma && !lavagna && !neon) {
        canvas.drawShadow(
          Path()..addRRect(rrect),
          Colors.black.withValues(alpha: 0.15),
          6.0,
          false,
        );
      }

      final colSfondo =
          coloreSfondoOverride ??
          bolla.coloreSfondo ??
          (bolla.coloreGerarchico
              ? coloreGerarchico(
                  _profonditaBolla(bolla),
                  intensitaGradienteGerarchico,
                )
              : null) ??
          (lavagna
              ? const Color(0xFF2C3E50)
              : neon
              ? Colors.black
              : stileBolla.coloreSfondo);
      final colSfondoDue = coloreSfondoOverride != null
          ? Color.lerp(colSfondo, Colors.black, 0.05)!
          : lavagna
          ? const Color(0xFF1A252F)
          : neon
          ? const Color(0xFF111111)
          : Color.lerp(colSfondo, Colors.black, 0.05)!;

      final paintSfondo = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colSfondo.withValues(alpha: alpha),
            colSfondoDue.withValues(alpha: alpha),
          ],
        ).createShader(area);

      canvas.drawRRect(rrect, paintSfondo);
    }

    final isAttiva = bolla == bollaAttiva || bolla == bollaSelezionata;
    final isConnessioneSourceBubble =
        bollaSorgenteConnessione != null &&
        bollaSorgenteConnessione!.id == bolla.id;
    final isSorgenteConnessione =
        isConnessioneSourceBubble &&
        !(strumentoAttivo == Strumento.creaConnessione &&
            spilloSorgenteConnessioneIndex != null);

    if (!trasparente) {
      if (isSorgenteConnessione && !fantasma) {
        final isElimina = strumentoAttivo == Strumento.eliminaConnessione;
        final isCrea = strumentoAttivo == Strumento.creaConnessione;
        final isTightGlow = isElimina || isCrea;
        final glowColor = isElimina
            ? const Color(0xFFFF1744)
            : isCrea
            ? const Color(0xFF00E676)
            : const Color(0xFF1F6FEB);
        canvas.drawRRect(
          rrect,
          Paint()
            ..color = glowColor.withValues(
              alpha: alpha * (isTightGlow ? 0.92 : 0.72),
            )
            ..maskFilter = MaskFilter.blur(
              BlurStyle.normal,
              isTightGlow ? 6.0 : 9.0,
            )
            ..style = PaintingStyle.stroke
            ..strokeWidth = isTightGlow ? 5.0 : 7.0,
        );
      }

      final colBordo = lavagna
          ? Colors.white
          : neon
          ? Colors.cyanAccent
          : (isSorgenteConnessione || isAttiva)
          ? const Color(0xFF1F6FEB)
          : stileBolla.coloreBordo;
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = colBordo.withValues(alpha: alpha)
          ..strokeWidth = (isSorgenteConnessione || isAttiva)
              ? stileBolla.spessoreBordo * 2.5
              : stileBolla.spessoreBordo
          ..style = PaintingStyle.stroke,
      );
    }

    if (includeRecognizedText && !fantasma && bolla.testoRiconosciuto != null) {
      _disegnaTestoRiconosciuto(
        canvas,
        bolla,
        visual,
        trasparente,
        lavagna || neon,
      );
    }

    if (!fantasma && !trasparente) {
      final raggioHandle = math.min(
        16.0,
        math.max(10.0, math.min(area.width, area.height) * 0.12),
      );
      final offsetAngolo = raggioHandle * 0.2;

      if (!modalitaStudio && !renderForExport) {
        _disegnaHandle(
          canvas,
          area.bottomRight - Offset(offsetAngolo, offsetAngolo),
          CanvasPainter._coloreRidimensiona,
          icon: Icons.open_in_full,
          raggio: raggioHandle,
        );
        _disegnaHandle(
          canvas,
          area.topLeft + Offset(offsetAngolo, offsetAngolo),
          CanvasPainter._coloreRidimensiona,
          icon: Icons.open_in_full,
          raggio: raggioHandle,
        );
      }

      for (
        int i = 0;
        i < (modalitaStudio ? 0 : bolla.spilliRelativi.length);
        i++
      ) {
        final pinPos = area.topLeft + bolla.spilliRelativi[i];
        final isSourcePin =
            strumentoAttivo == Strumento.creaConnessione &&
            isConnessioneSourceBubble &&
            spilloSorgenteConnessioneIndex == i;
        if (isSourcePin) {
          canvas.drawCircle(
            pinPos,
            12,
            Paint()
              ..color = const Color(0xFF00E676).withValues(alpha: 0.9)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
          );
          canvas.drawCircle(
            pinPos,
            9,
            Paint()
              ..color = const Color(0xFF00E676).withValues(alpha: 0.85)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2,
          );
        }
        canvas.drawCircle(
          pinPos,
          6.5,
          Paint()
            ..color = const Color(0xFF111111).withValues(alpha: 0.06)
            ..style = PaintingStyle.fill,
        );
        canvas.drawCircle(
          pinPos,
          6.5,
          Paint()
            ..color = const Color(0xFF111111).withValues(alpha: 0.55)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.3,
        );
        canvas.drawCircle(
          pinPos,
          2.0,
          Paint()
            ..color = const Color(0xFF111111).withValues(alpha: 0.50)
            ..style = PaintingStyle.fill,
        );
      }

      if (bolla.isAnchored &&
          mostraAncore &&
          !modalitaStudio &&
          !renderForExport) {
        final anchorPos =
            area.topRight +
            Offset(-offsetAngolo - raggioHandle, offsetAngolo + raggioHandle);
        canvas.drawCircle(
          anchorPos,
          raggioHandle,
          Paint()..color = const Color(0xFFF59E0B).withValues(alpha: 0.95),
        );
        canvas.drawCircle(
          anchorPos,
          raggioHandle,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
        final iconPainter = TextPainter(
          text: TextSpan(
            text: String.fromCharCode(Icons.anchor.codePoint),
            style: TextStyle(
              fontFamily: Icons.anchor.fontFamily,
              package: Icons.anchor.fontPackage,
              fontSize: raggioHandle * 1.1,
              color: Colors.white,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        iconPainter.paint(
          canvas,
          anchorPos - Offset(iconPainter.width / 2, iconPainter.height / 2),
        );
      }

      if (bolla.hasCrown) {
        _disegnaCorona(canvas, bolla);
      }
    }
  }

  void _disegnaTestoRiconosciuto(
    Canvas canvas,
    Bolla bolla,
    BubbleVisualState visual,
    bool trasparente,
    bool scuro,
  ) {
    final testo = bolla.testoRiconosciuto!;
    final area = Rect.fromLTWH(
      bolla.posizione.dx,
      bolla.posizione.dy,
      visual.larghezza,
      visual.altezza,
    );
    final rrect = RRect.fromRectAndRadius(
      area,
      Radius.circular(visual.raggioBordo),
    );

    if (!trasparente) {
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = (scuro ? Colors.black : Colors.white).withValues(
            alpha: 0.92,
          ),
      );
    }

    final righeStimate = (testo.split('\n').length).clamp(1, 20);
    final padding = 10.0;
    final altezzaDisponibile = visual.altezza - padding * 2;
    final fontSize = (altezzaDisponibile / righeStimate).clamp(10.0, 32.0);

    final paragrafi = testo.split('\n');
    double y = area.top + padding;

    for (final paragrafo in paragrafi) {
      if (paragrafo.trim().isEmpty) {
        y += fontSize * 0.5;
        continue;
      }
      final tp = TextPainter(
        text: TextSpan(
          text: paragrafo,
          style: TextStyle(
            fontSize: fontSize,
            color: scuro ? Colors.white : Colors.black87,
            height: 1.3,
            fontFamily: 'Roboto',
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: null,
      )..layout(maxWidth: visual.larghezza - padding * 2);

      canvas.save();
      canvas.clipRRect(rrect);
      tp.paint(canvas, Offset(area.left + padding, y));
      canvas.restore();

      y += tp.height + fontSize * 0.2;
      if (y > area.bottom - padding) break;
    }
  }

  void _disegnaHandle(
    Canvas canvas,
    Offset centro,
    Color colore, {
    required IconData icon,
    double raggio = 16.0,
  }) {
    canvas.drawCircle(
      centro,
      raggio,
      Paint()..color = colore.withValues(alpha: 0.92),
    );
    canvas.drawCircle(
      centro,
      raggio,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.25,
    );
    final dimensioneIcona = raggio;
    final iconPainter = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: dimensioneIcona,
          color: Colors.white,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    iconPainter.layout();
    iconPainter.paint(
      canvas,
      centro - Offset(iconPainter.width / 2, iconPainter.height / 2),
    );
  }

  void _disegnaDentroBolla(
    Canvas canvas,
    Bolla bolla,
    List<PuntoInk> punti, {
    Color colore = Colors.black,
    double opacita = 1.0,
    double spessoreBase = 2.0,
    BubbleVisualState? visual,
    TipoPenna tipoPenna = TipoPenna.biro,
  }) {
    if (punti.length < 2) return;
    final v = visual ?? _visual(bolla);
    final area = Rect.fromLTWH(
      bolla.posizione.dx,
      bolla.posizione.dy,
      v.larghezza,
      v.altezza,
    );
    final rrect = RRect.fromRectAndRadius(area, Radius.circular(v.raggioBordo));
    canvas.save();
    canvas.clipRRect(rrect);
    canvas.translate(bolla.posizione.dx, bolla.posizione.dy);
    _disegnaTratti(
      canvas,
      punti,
      colore: colore,
      opacita: opacita,
      spessoreBase: spessoreBase,
      tipoPenna: tipoPenna,
    );
    canvas.restore();
  }

  void _disegnaGruppoTratti(
    Canvas canvas,
    List<List<PuntoInk>> listPunti, {
    Color colore = Colors.black,
    double opacita = 1.0,
    double spessoreBase = 2.0,
    double sensibilitaPressione = 1.5,
    bool filled = false,
    TipoPenna tipoPenna = TipoPenna.biro,
  }) {
    for (final punti in listPunti) {
      if (punti.length < 2) continue;
      _disegnaTratti(
        canvas,
        punti,
        colore: colore,
        opacita: opacita,
        spessoreBase: spessoreBase,
        sensibilitaPressione: sensibilitaPressione,
        filled: filled,
        tipoPenna: tipoPenna,
      );
    }
  }
}
