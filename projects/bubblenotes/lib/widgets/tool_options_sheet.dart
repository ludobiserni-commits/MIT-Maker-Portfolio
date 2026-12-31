import 'package:material_ui/material_ui.dart';
import 'dart:math' as math;

import '../canvas/canvas_state.dart';
import '../models/canvas_tool.dart';
import '../models/color_palette.dart';
import '../models/note_document.dart';
import '../models/stroke.dart';
import '../models/toolbar_organization.dart';
import 'color_palette_picker.dart';

void showActionToolInfoSheet(
  BuildContext context, {
  required ToolbarToolSpec spec,
}) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(spec.icon, size: 22),
                const SizedBox(width: 10),
                Text(
                  spec.label,
                  style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(spec.description),
            const SizedBox(height: 8),
            Text(
              'Nessuna impostazione aggiuntiva disponibile per questo strumento.',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ],
        ),
      ),
    ),
  );
}

void showToolOptionsSheet(
  BuildContext context, {
  required Strumento strumento,
  required CanvasState state,
  required NoteDocument document,
  required VoidCallback onChanged,
  Color? Function(Offset globalPosition)? colorePuroProvider,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => _ToolOptionsSheet(
      strumento: strumento,
      state: state,
      document: document,
      onChanged: onChanged,
      colorePuroProvider: colorePuroProvider,
    ),
  );
}

class _ToolOptionsSheet extends StatefulWidget {
  final Strumento strumento;
  final CanvasState state;
  final NoteDocument document;
  final VoidCallback onChanged;
  final Color? Function(Offset globalPosition)? colorePuroProvider;

  const _ToolOptionsSheet({
    required this.strumento,
    required this.state,
    required this.document,
    required this.onChanged,
    this.colorePuroProvider,
  });

  @override
  State<_ToolOptionsSheet> createState() => _ToolOptionsSheetState();
}

class _ToolOptionsSheetState extends State<_ToolOptionsSheet> {
  Strumento get strumento => widget.strumento;
  CanvasState get state => widget.state;
  NoteDocument get document => widget.document;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 24,
        bottom: 24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _titoloStrumento(strumento),
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            // mostra lo slider spessore solo per gli strumenti di tratto/gomma
            if (strumento == Strumento.penna ||
                strumento == Strumento.evidenziatore ||
                strumento == Strumento.gomma ||
                strumento == Strumento.gommaEvidenziatore) ...[
              Builder(
                builder: (context) {
                  final showRealSizeDetent = !document.formato.isInfinito;
                  final ratio = showRealSizeDetent
                      ? math.sqrt(
                          document.pageSize.width *
                              document.pageSize.height /
                              (NoteDocument.a4Size.width *
                                  NoteDocument.a4Size.height),
                        )
                      : 1.0;
                  final realSize =
                      _misuraRealeA4 * (showRealSizeDetent ? ratio : 1.0);
                  final sliderMax =
                      _spessoreMax * (showRealSizeDetent ? ratio : 1.0);
                  final currentVal = _spessoreCorrente.clamp(0.5, sliderMax);
                  final isAtRealSize =
                      showRealSizeDetent &&
                      (currentVal - realSize).abs() < 0.05;

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'Spessore',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          if (showRealSizeDetent) ...[
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: () {
                                setState(() => _setSpessore(realSize));
                                widget.onChanged();
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.surfaceContainerHighest,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  'Reale (${_misuraRealeMm.toStringAsFixed(1)} mm)',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: isAtRealSize
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ),
                          ],
                          const Spacer(),
                          Text(
                            _spessoreCorrente.toStringAsFixed(2),
                            style: const TextStyle(
                              fontSize: 13,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          const trackPad = 24.0;
                          final trackWidth =
                              (constraints.maxWidth - trackPad * 2).clamp(
                                1.0,
                                double.infinity,
                              );
                          final fraction =
                              ((realSize - 0.5) / (sliderMax - 0.5)).clamp(
                                0.0,
                                1.0,
                              );
                          final markerX = trackPad + trackWidth * fraction;

                          return Stack(
                            alignment: Alignment.centerLeft,
                            children: [
                              if (showRealSizeDetent)
                                Positioned(
                                  left: markerX - 1,
                                  child: IgnorePointer(
                                    child: Container(
                                      width: 2,
                                      height: 22,
                                      decoration: BoxDecoration(
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.primary,
                                        borderRadius: BorderRadius.circular(2),
                                      ),
                                    ),
                                  ),
                                ),
                              Slider(
                                value: currentVal,
                                min: 0.5,
                                max: sliderMax,
                                onChanged: (v) {
                                  final snapDistance =
                                      (sliderMax - 0.5) * 0.025;
                                  final next =
                                      showRealSizeDetent &&
                                          (v - realSize).abs() <= snapDistance
                                      ? realSize
                                      : v;
                                  setState(() => _setSpessore(next));
                                  widget.onChanged();
                                },
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                  );
                },
              ),
            ],
            if (strumento == Strumento.lasso) ...[
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Seleziona per linee'),
                subtitle: const Text('Off: seleziona per punti'),
                value: state.lassoSelezionaPerLinee,
                onChanged: (v) {
                  setState(() => state.lassoSelezionaPerLinee = v);
                  widget.onChanged();
                },
              ),
              const SizedBox(height: 12),
              const Text(
                'Forma selezione',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<bool>(
                initialValue: state.lassoFormaQuadrato,
                decoration: const InputDecoration(
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem<bool>(
                    value: false,
                    child: Text('A mano libera'),
                  ),
                  DropdownMenuItem<bool>(
                    value: true,
                    child: Text('Rettangolare'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) {
                    setState(() => state.lassoFormaQuadrato = v);
                    widget.onChanged();
                  }
                },
              ),
            ],
            if (strumento == Strumento.gomma ||
                strumento == Strumento.gommaEvidenziatore) ...[
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Cancella per punti'),
                subtitle: const Text('Off: elimina l\'intero tratto'),
                value: state.gommaPerPunti,
                onChanged: (v) {
                  setState(() => state.gommaPerPunti = v);
                  widget.onChanged();
                },
              ),
            ],
            if (strumento == Strumento.penna) ...[
              const SizedBox(height: 12),
              const Text(
                'Tipo di penna',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: TipoPenna.values.map((tipo) {
                  return ChoiceChip(
                    avatar: Icon(tipo.icon, size: 16),
                    label: Text(tipo.label),
                    selected: state.tipoPenna == tipo,
                    onSelected: (_) {
                      setState(() => state.tipoPenna = tipo);
                      widget.onChanged();
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 6),
              Text(
                state.tipoPenna.description,
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Text(
                    'Scorrevolezza',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const Spacer(),
                  Text(
                    state.arrotondamentoPennino.toStringAsFixed(2),
                    style: const TextStyle(fontSize: 13, color: Colors.grey),
                  ),
                ],
              ),
              Slider(
                value: state.arrotondamentoPennino,
                min: 0.0,
                max: 1.0,
                onChanged: (v) {
                  setState(() => state.arrotondamentoPennino = v);
                  widget.onChanged();
                },
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Text(
                    'Sensibilita pressione',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const Spacer(),
                  Text(
                    state.sensibilitaPressione.toStringAsFixed(2),
                    style: const TextStyle(fontSize: 13, color: Colors.grey),
                  ),
                ],
              ),
              Slider(
                value: state.sensibilitaPressione.clamp(0.0, 5.0),
                min: 0.0,
                max: 5.0,
                onChanged: (v) {
                  setState(() => state.sensibilitaPressione = v);
                  widget.onChanged();
                },
              ),
              if (state.tipoPenna == TipoPenna.matita) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Text(
                      'Densità punti matita',
                      style: TextStyle(fontWeight: FontWeight.w500),
                    ),
                    const Spacer(),
                    Text(
                      state.densitaMatita.toStringAsFixed(1),
                      style: const TextStyle(fontSize: 13, color: Colors.grey),
                    ),
                  ],
                ),
                Slider(
                  value: state.densitaMatita.clamp(0.2, 3.0),
                  min: 0.2,
                  max: 3.0,
                  onChanged: (v) {
                    setState(() => state.densitaMatita = v);
                    widget.onChanged();
                  },
                ),
              ],
              if (state.tipoPenna == TipoPenna.pennarello) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Text(
                      'Opacità pennarello',
                      style: TextStyle(fontWeight: FontWeight.w500),
                    ),
                    const Spacer(),
                    Text(
                      '${(state.opacitaPennarello * 100).round()}%',
                      style: const TextStyle(fontSize: 13, color: Colors.grey),
                    ),
                  ],
                ),
                Slider(
                  value: state.opacitaPennarello.clamp(0.1, 1.0),
                  min: 0.1,
                  max: 1.0,
                  onChanged: (v) {
                    setState(() => state.opacitaPennarello = v);
                    widget.onChanged();
                  },
                ),
              ],
              const SizedBox(height: 12),
              const Text(
                'Colore',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              ColorPalettePicker(
                preset: ColorPalette.pennaPreset,
                custom: document.coloriPennaCustom,
                selected: state.coloreCorrente,
                colorePuroProvider: widget.colorePuroProvider,
                onSelected: (c) {
                  setState(() => state.coloreCorrente = c);
                  widget.onChanged();
                },
                onCustomChanged: (i, c) {
                  setState(() => document.coloriPennaCustom[i] = c);
                  widget.onChanged();
                },
              ),
              const SizedBox(height: 4),
              Text(
                'Tocca un colore personalizzato per usarlo. Tieni premuto o icona per modificarlo.',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Scrivi fuori dalle bolle'),
                subtitle: const Text('Off: scrive solo dentro le bolle'),
                value: state.pennaScriviFuoriBolle,
                onChanged: (v) {
                  setState(() => state.pennaScriviFuoriBolle = v);
                  widget.onChanged();
                },
              ),
            ],
            if (strumento == Strumento.evidenziatore) ...[
              const SizedBox(height: 12),
              const Text(
                'Colore',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              ColorPalettePicker(
                preset: ColorPalette.evidenziatorePreset,
                custom: document.coloriEvidenziatoreCustom,
                selected: state.coloreEvidenziatore,
                colorePuroProvider: widget.colorePuroProvider,
                onSelected: (c) {
                  setState(() => state.coloreEvidenziatore = c);
                  widget.onChanged();
                },
                onCustomChanged: (i, c) {
                  setState(() => document.coloriEvidenziatoreCustom[i] = c);
                  widget.onChanged();
                },
              ),
              const SizedBox(height: 12),
              const Text(
                'Opacità',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              Slider(
                value: state.opacitaEvidenziatore,
                min: 0.1,
                max: 1.0,
                onChanged: (v) {
                  setState(() => state.opacitaEvidenziatore = v);
                  widget.onChanged();
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Linea retta'),
                value: state.evidenziatoreLineaRetta,
                onChanged: (v) {
                  setState(() => state.evidenziatoreLineaRetta = v);
                  widget.onChanged();
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Evidenzia fuori dalle bolle'),
                value: state.evidenziatoreFuoriBolle,
                onChanged: (v) {
                  setState(() => state.evidenziatoreFuoriBolle = v);
                  widget.onChanged();
                },
              ),
            ],
            if (strumento == Strumento.testo) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  const Text(
                    'Dimensione testo',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const Spacer(),
                  Text(
                    state.testoFontSizeDefault.toStringAsFixed(0),
                    style: const TextStyle(fontSize: 13, color: Colors.grey),
                  ),
                ],
              ),
              Slider(
                value: state.testoFontSizeDefault,
                min: 10.0,
                max: 64.0,
                onChanged: (v) {
                  setState(() => state.testoFontSizeDefault = v);
                  widget.onChanged();
                },
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  FilterChip(
                    label: const Text('Grassetto'),
                    selected: state.testoGrassettoDefault,
                    onSelected: (v) {
                      setState(() => state.testoGrassettoDefault = v);
                      widget.onChanged();
                    },
                  ),
                  FilterChip(
                    label: const Text('Corsivo'),
                    selected: state.testoCorsivoDefault,
                    onSelected: (v) {
                      setState(() => state.testoCorsivoDefault = v);
                      widget.onChanged();
                    },
                  ),
                  FilterChip(
                    label: const Text('Sottolineato'),
                    selected: state.testoSottolineatoDefault,
                    onSelected: (v) {
                      setState(() => state.testoSottolineatoDefault = v);
                      widget.onChanged();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'Allineamento',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              SegmentedButton<TextAlign>(
                segments: const [
                  ButtonSegment(
                    value: TextAlign.left,
                    icon: Icon(Icons.format_align_left),
                  ),
                  ButtonSegment(
                    value: TextAlign.center,
                    icon: Icon(Icons.format_align_center),
                  ),
                  ButtonSegment(
                    value: TextAlign.right,
                    icon: Icon(Icons.format_align_right),
                  ),
                ],
                selected: {state.testoAllineamentoDefault},
                onSelectionChanged: (s) {
                  setState(() => state.testoAllineamentoDefault = s.first);
                  widget.onChanged();
                },
              ),
              const SizedBox(height: 12),
              const Text(
                'Colore',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              ColorPalettePicker(
                preset: ColorPalette.pennaPreset,
                custom: document.coloriPennaCustom,
                selected: state.testoColoreDefault,
                colorePuroProvider: widget.colorePuroProvider,
                onSelected: (c) {
                  setState(() => state.testoColoreDefault = c);
                  widget.onChanged();
                },
                onCustomChanged: (i, c) {
                  setState(() => document.coloriPennaCustom[i] = c);
                  widget.onChanged();
                },
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Scrivi fuori dalle bolle'),
                subtitle: const Text('Off: crea caselle solo dentro le bolle'),
                value: state.testoScriviFuoriBolle,
                onChanged: (v) {
                  setState(() => state.testoScriviFuoriBolle = v);
                  widget.onChanged();
                },
              ),
              const SizedBox(height: 4),
              Text(
                'Trascina sul canvas per creare una casella di testo. Tocco singolo per selezionare/spostare, doppio tocco per scrivere.',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
            ],
            if (strumento == Strumento.secchiello) ...[
              const SizedBox(height: 12),
              const Text(
                'Colore riempimento',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              ColorPalettePicker(
                preset: ColorPalette.pennaPreset,
                custom: document.coloriPennaCustom,
                selected: state.coloreSecchiello,
                onSelected: (c) {
                  setState(() => state.coloreSecchiello = c);
                  widget.onChanged();
                },
                onCustomChanged: (i, c) {
                  setState(() => document.coloriPennaCustom[i] = c);
                  widget.onChanged();
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Riempi anche fuori dalle bolle'),
                value: state.secchielloFuoriBolle,
                onChanged: (v) {
                  setState(() => state.secchielloFuoriBolle = v);
                  widget.onChanged();
                },
              ),
            ],

            if (strumento == Strumento.eliminaBolla ||
                strumento == Strumento.eliminaConnessione ||
                strumento == Strumento.creaConnessione ||
                strumento == Strumento.bolleRe ||
                strumento == Strumento.bollaLibera ||
                strumento == Strumento.spilloPosiziona) ...[
              Text(_descrizioneStrumento(strumento)),
              const SizedBox(height: 8),
              Text(
                'Nessuna impostazione aggiuntiva disponibile per questo strumento.',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _descrizioneStrumento(Strumento s) {
    final toolId = toolIdFromStrumento(s);
    if (toolId != null) {
      return specOfTool(toolId).description;
    }
    return '';
  }

  String _titoloStrumento(Strumento s) => switch (s) {
    Strumento.penna => 'Penna',
    Strumento.evidenziatore => 'Evidenziatore',
    Strumento.gomma => 'Gomma',
    Strumento.gommaEvidenziatore => 'Cancella evidenziatore',
    Strumento.secchiello => 'Secchiello',
    Strumento.lasso => 'Lasso',
    Strumento.testo => 'Casella di testo',
    Strumento.tabella => 'Tabella',
    Strumento.righello => 'Righello',
    Strumento.bollaLibera => 'Nuova bolla',
    Strumento.eliminaBolla => 'Elimina bolla',
    Strumento.eliminaConnessione => 'Elimina freccia',
    Strumento.creaConnessione => 'Crea collegamento',
    Strumento.bolleRe => 'Bolla Re (radice)',
    Strumento.spilloPosiziona => 'Spillo (pin)',
    Strumento.ancora => 'Ancora',
  };

  double get _spessoreCorrente => switch (strumento) {
    Strumento.evidenziatore => state.spessoreEvidenziatore,
    Strumento.gomma || Strumento.gommaEvidenziatore => state.spessoreGomma,
    _ => state.spessorePenna,
  };

  double get _spessoreMax => switch (strumento) {
    Strumento.evidenziatore => 60.0,
    Strumento.gomma || Strumento.gommaEvidenziatore => 120.0,
    _ => 20.0,
  };

  double get _misuraRealeA4 => switch (strumento) {
    Strumento.penna => NoteDocument.pennaA4Fine,
    Strumento.evidenziatore => NoteDocument.pennaA4Evidenziatore,
    Strumento.gomma || Strumento.gommaEvidenziatore => 40.0,
    _ => NoteDocument.pennaA4Fine,
  };

  double get _misuraRealeMm => switch (strumento) {
    Strumento.penna => 0.85,
    Strumento.evidenziatore => 4.0,
    Strumento.gomma || Strumento.gommaEvidenziatore => 13.3,
    _ => 0.5,
  };

  void _setSpessore(double v) {
    switch (strumento) {
      case Strumento.evidenziatore:
        state.spessoreEvidenziatore = v;
      case Strumento.gomma:
      case Strumento.gommaEvidenziatore:
        state.spessoreGomma = v;
      default:
        state.spessorePenna = v;
    }
  }
}
