import 'package:material_ui/material_ui.dart';
import 'custom_color_circle.dart';
import '../models/note_document.dart';
import '../models/stroke.dart';
import 'color_wheel_dialog.dart';

class DocumentSettingsDialog extends StatefulWidget {
  final NoteDocument document;
  final VoidCallback onChanged;

  const DocumentSettingsDialog({
    super.key,
    required this.document,
    required this.onChanged,
  });

  @override
  State<DocumentSettingsDialog> createState() => _DocumentSettingsDialogState();
}

class _DocumentSettingsDialogState extends State<DocumentSettingsDialog> {
  late Set<TipoFreccia> _tipiFreccia;
  late PacchettoGrafico _tema;
  late SfondoDocumento _sfondo;
  Color? _coloreSfondoCustom;

  @override
  void initState() {
    super.initState();
    _tipiFreccia = Set.from(widget.document.tipiFrecciaAbilitati);
    if (_tipiFreccia.isEmpty) {
      _tipiFreccia.add(TipoFreccia.freccia); // fall-back if empty
    }
    _tema = widget.document.tema;
    _sfondo = widget.document.sfondo;
    _coloreSfondoCustom = widget.document.coloreSfondoCustom;
  }

  void _save() {
    if (_tipiFreccia.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Seleziona almeno un tipo di freccia.')),
      );
      return;
    }
    widget.document.tipiFrecciaAbilitati = _tipiFreccia;
    widget.document.tema = _tema;
    widget.document.sfondo = _sfondo;
    widget.document.coloreSfondoCustom = _coloreSfondoCustom;
    widget.onChanged();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Impostazioni Documento'),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Tipi di Freccia Abilitati',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: TipoFreccia.values.map((tipo) {
                final isSelected = _tipiFreccia.contains(tipo);
                return FilterChip(
                  label: Text(_labelForFreccia(tipo)),
                  selected: isSelected,
                  onSelected: (selected) {
                    setState(() {
                      if (selected) {
                        _tipiFreccia.add(tipo);
                      } else {
                        _tipiFreccia.remove(tipo);
                      }
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            const Text('Sfondo', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            DropdownButtonFormField<SfondoDocumento>(
              initialValue: _sfondo,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
              ),
              items: SfondoDocumento.values.map((sfondo) {
                return DropdownMenuItem(
                  value: sfondo,
                  child: Text(_labelForSfondo(sfondo)),
                );
              }).toList(),
              onChanged: (val) {
                if (val != null) {
                  setState(() {
                    _sfondo = val;
                    if (val != SfondoDocumento.bianco) {
                      _coloreSfondoCustom =
                          null; // reset custom color if using specific grid pattern
                    }
                  });
                }
              },
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Text(
                  'Colore Sfondo',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                ...[
                  const Color(0xFFFFF9E6), // Giallo tenue
                  const Color(0xFFE6F3FF), // Azzurro
                  const Color(0xFFF2E6FF), // Lilla
                  const Color(0xFFE6FFE6), // Verdino
                  const Color(0xFFFFE6E6), // Rosato
                ].map(
                  (color) => GestureDetector(
                    onTap: () => setState(() {
                      _coloreSfondoCustom = color;
                      _sfondo = SfondoDocumento.bianco;
                    }),
                    child: Container(
                      width: 28,
                      height: 28,
                      margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _coloreSfondoCustom == color
                              ? Colors.blue
                              : Colors.grey.shade400,
                          width: _coloreSfondoCustom == color ? 2.0 : 1.0,
                        ),
                      ),
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: () async {
                    final color = await showDialog<Color>(
                      context: context,
                      builder: (_) => ColorWheelDialog(
                        coloreIniziale: _coloreSfondoCustom ?? Colors.white,
                      ),
                    );
                    if (color != null) {
                      setState(() {
                        _coloreSfondoCustom = color;
                        _sfondo = SfondoDocumento
                            .bianco; // force base background to bianco
                      });
                    }
                  },
                  child: CustomColorCircle(color: _coloreSfondoCustom),
                ),
                if (_coloreSfondoCustom != null)
                  IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () => setState(() => _coloreSfondoCustom = null),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            const Text(
              'Pacchetto Grafico',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<PacchettoGrafico>(
              initialValue: _tema,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
              ),
              items: PacchettoGrafico.values.map((t) {
                return DropdownMenuItem(
                  value: t,
                  child: Text(_labelForTema(t)),
                );
              }).toList(),
              onChanged: (val) {
                if (val != null) {
                  setState(() => _tema = val);
                }
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annulla'),
        ),
        ElevatedButton(onPressed: _save, child: const Text('Salva')),
      ],
    );
  }

  String _labelForFreccia(TipoFreccia t) {
    switch (t) {
      case TipoFreccia.linea:
        return 'Linea';
      case TipoFreccia.freccia:
        return 'Freccia';
      case TipoFreccia.doppiaFreccia:
        return 'Doppia Freccia';
      case TipoFreccia.zigrinata:
        return 'Tratteggiata';
      case TipoFreccia.parallela:
        return 'Parallela';
      case TipoFreccia.inversa:
        return 'Inversa';
      case TipoFreccia.puntaTonda:
        return 'Punta Tonda';
      case TipoFreccia.diamante:
        return 'Diamante';
      case TipoFreccia.doppiaInversa:
        return 'Doppia Inversa';
      case TipoFreccia.tratteggiataLarga:
        return 'Tratteggiata Larga';
      case TipoFreccia.frecciaPiena:
        return 'Freccia Piena';
    }
  }

  String _labelForTema(PacchettoGrafico t) {
    switch (t) {
      case PacchettoGrafico.defaultTema:
        return 'Default (Curve)';
      case PacchettoGrafico.ortogonale:
        return 'Ortogonale (Spigoli)';
      case PacchettoGrafico.trasparente:
        return 'Trasparente (Senza Sfondo)';
      case PacchettoGrafico.lavagna:
        return 'Lavagna (Scuro)';
      case PacchettoGrafico.neon:
        return 'Neon (Fluo)';
      case PacchettoGrafico.minimalista:
        return 'Minimalista';
    }
  }

  String _labelForSfondo(SfondoDocumento s) => switch (s) {
    SfondoDocumento.bianco => 'Bianco',
    SfondoDocumento.quadretti => 'Quadretti',
    SfondoDocumento.righe => 'Righe',
    SfondoDocumento.puntini => 'Puntini',
  };
}
