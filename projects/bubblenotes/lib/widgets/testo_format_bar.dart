import 'package:material_ui/material_ui.dart';

import '../canvas/canvas_state.dart';
import 'format_bar_shell.dart';
import '../models/media_object.dart';
import '../models/stroke.dart';
import '../models/color_palette.dart';
import '../models/note_document.dart';

class TestoFormatBar extends StatelessWidget {
  final CanvasState state;
  final NoteDocument document;
  final VoidCallback onChanged;
  final VoidCallback onDone;

  const TestoFormatBar({
    super.key,
    required this.state,
    required this.document,
    required this.onChanged,
    required this.onDone,
  });

  MediaObject? get _casella =>
      state.mediaById(state.mediaInModificaTestoId ?? '');

  @override
  Widget build(BuildContext context) {
    final m = _casella;
    if (m == null) return const SizedBox.shrink();

    return FormatBarShell(
      onDone: onDone,
      children: [
        _sizeStepper(m),
        const SizedBox(width: 4),
        _fontFamilyButton(m),
        const SizedBox(width: 4),
        _toggle(
          icon: Icons.format_bold,
          attivo: m.testoGrassetto,
          tooltip: 'Grassetto',
          onTap: () {
            m.testoGrassetto = !m.testoGrassetto;
            onChanged();
          },
        ),
        _toggle(
          icon: Icons.format_italic,
          attivo: m.testoCorsivo,
          tooltip: 'Corsivo',
          onTap: () {
            m.testoCorsivo = !m.testoCorsivo;
            onChanged();
          },
        ),
        _toggle(
          icon: Icons.format_underline,
          attivo: m.testoSottolineato,
          tooltip: 'Sottolineato',
          onTap: () {
            m.testoSottolineato = !m.testoSottolineato;
            onChanged();
          },
        ),
        _toggle(
          icon: Icons.format_strikethrough,
          attivo: m.testoBarrato,
          tooltip: 'Barrato',
          onTap: () {
            m.testoBarrato = !m.testoBarrato;
            onChanged();
          },
        ),
        const SizedBox(width: 4),
        _allineamentoButton(m),
        _elencoButton(m),
        _evidenziaButton(m),
        const SizedBox(width: 4),
        _anchorStatusButton(m),
        const SizedBox(width: 4),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: _coloreRapido(m),
          ),
        ),
      ],
    );
  }

  Widget _fontFamilyButton(MediaObject m) {
    const fonts = <String, String?>{
      'Default': null,
      'Serif': 'serif',
      'Sans': 'sans-serif',
      'Mono': 'monospace',
    };
    return Builder(
      builder: (context) {
        final cs = Theme.of(context).colorScheme;
        return PopupMenuButton<String?>(
          tooltip: 'Carattere',
          initialValue: m.fontFamily,
          onSelected: (font) {
            m.fontFamily = font;
            onChanged();
          },
          itemBuilder: (ctx) => [
            for (final entry in fonts.entries)
              PopupMenuItem(
                value: entry.value,
                child: Text(
                  entry.key,
                  style: TextStyle(fontFamily: entry.value),
                ),
              ),
          ],
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: cs.outlineVariant.withValues(alpha: 0.5),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  fonts.entries
                      .firstWhere(
                        (e) => e.value == m.fontFamily,
                        orElse: () => const MapEntry('Font', null),
                      )
                      .key,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Icon(Icons.arrow_drop_down, size: 14),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _anchorStatusButton(MediaObject m) {
    return Builder(
      builder: (context) {
        final cs = Theme.of(context).colorScheme;
        final isAnchored = m.parentBubbleId != null;
        return IconButton(
          tooltip: isAnchored
              ? 'Ancorata a una bolla'
              : 'Non ancorata (libera sullo sfondo)',
          icon: Icon(
            isAnchored ? Icons.link : Icons.link_off,
            size: 17,
            color: isAnchored ? cs.primary : cs.outline,
          ),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          onPressed: () {
            if (isAnchored) {
              m.parentBubbleId = null;
            } else {
              // cerca bolla sotto la casella
              final centro =
                  m.posizione + Offset(m.larghezza / 2, m.altezza / 2);
              Bolla? b;
              for (final candidata in state.bolle.reversed) {
                final r = Rect.fromLTWH(
                  candidata.posizione.dx,
                  candidata.posizione.dy,
                  candidata.larghezza,
                  candidata.altezza,
                );
                if (r.contains(centro)) {
                  b = candidata;
                  break;
                }
              }
              if (b != null) {
                m.parentBubbleId = b.id;
              }
            }
            onChanged();
          },
        );
      },
    );
  }

  Widget _sizeStepper(MediaObject m) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Testo più piccolo',
          icon: const Icon(Icons.remove, size: 16),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          onPressed: () {
            m.fontSize = (m.fontSize - 2).clamp(8.0, 96.0);
            onChanged();
          },
        ),
        SizedBox(
          width: 28,
          child: Text(
            m.fontSize.toStringAsFixed(0),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
        IconButton(
          tooltip: 'Testo più grande',
          icon: const Icon(Icons.add, size: 16),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          onPressed: () {
            m.fontSize = (m.fontSize + 2).clamp(8.0, 96.0);
            onChanged();
          },
        ),
      ],
    );
  }

  Widget _toggle({
    required IconData icon,
    required bool attivo,
    required VoidCallback onTap,
    String? tooltip,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: Builder(
        builder: (context) {
          final cs = Theme.of(context).colorScheme;
          Widget w = InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: attivo ? cs.primary : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                icon,
                size: 17,
                color: attivo ? cs.onPrimary : cs.onSurfaceVariant,
              ),
            ),
          );
          if (tooltip != null) {
            w = Tooltip(message: tooltip, child: w);
          }
          return w;
        },
      ),
    );
  }

  Widget _allineamentoButton(MediaObject m) {
    return Builder(
      builder: (context) {
        final cs = Theme.of(context).colorScheme;
        const ordine = [
          TextAlign.left,
          TextAlign.center,
          TextAlign.right,
          TextAlign.justify,
        ];
        final icone = {
          TextAlign.left: Icons.format_align_left,
          TextAlign.center: Icons.format_align_center,
          TextAlign.right: Icons.format_align_right,
          TextAlign.justify: Icons.format_align_justify,
        };
        return InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () {
            final idx = ordine.indexOf(m.testoAllineamento);
            m.testoAllineamento = ordine[(idx + 1) % ordine.length];
            onChanged();
          },
          child: Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            child: Icon(
              icone[m.testoAllineamento] ?? Icons.format_align_left,
              size: 17,
              color: cs.onSurfaceVariant,
            ),
          ),
        );
      },
    );
  }

  Widget _elencoButton(MediaObject m) {
    const icone = [
      Icons.format_list_bulleted_add,
      Icons.format_list_bulleted,
      Icons.format_list_numbered,
    ];
    const tips = ['Nessun elenco', 'Elenco puntato', 'Elenco numerato'];
    return _toggle(
      icon: icone[m.elencoTipo.clamp(0, 2)],
      attivo: m.elencoTipo != 0,
      tooltip: tips[m.elencoTipo.clamp(0, 2)],
      onTap: () {
        m.elencoTipo = (m.elencoTipo + 1) % 3;
        onChanged();
      },
    );
  }

  Widget _evidenziaButton(MediaObject m) {
    const colori = <Color?>[
      null,
      Color(0xFFFFF176),
      Color(0xFFA5D6A7),
      Color(0xFF81D4FA),
      Color(0xFFF48FB1),
      Color(0xFFFFCC80),
    ];
    return Builder(
      builder: (context) {
        final cs = Theme.of(context).colorScheme;
        return PopupMenuButton<int>(
          tooltip: 'Evidenzia testo',
          padding: EdgeInsets.zero,
          onSelected: (i) {
            m.coloreEvidenziazione = colori[i];
            onChanged();
          },
          itemBuilder: (ctx) => [
            for (int i = 0; i < colori.length; i++)
              PopupMenuItem(
                value: i,
                child: Row(
                  children: [
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: colori[i],
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.black26),
                      ),
                      child: colori[i] == null
                          ? const Icon(Icons.block, size: 14)
                          : null,
                    ),
                    const SizedBox(width: 8),
                    Text(colori[i] == null ? 'Nessuna' : 'Evidenzia'),
                  ],
                ),
              ),
          ],
          child: Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: m.coloreEvidenziazione,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              Icons.border_color,
              size: 17,
              color: cs.onSurfaceVariant,
            ),
          ),
        );
      },
    );
  }

  Widget _coloreRapido(MediaObject m) {
    final colori = ColorPalette.pennaPreset;
    return Row(
      children: [
        for (final c in [...colori, ...document.coloriPennaCustom])
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: GestureDetector(
              onTap: () {
                m.coloreTesto = c;
                onChanged();
              },
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: c,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: m.coloreTesto == c
                        ? const Color(0xFF1F6FEB)
                        : Colors.black26,
                    width: m.coloreTesto == c ? 2.4 : 1.0,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
