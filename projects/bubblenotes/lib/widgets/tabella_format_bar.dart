import 'package:material_ui/material_ui.dart';

import '../canvas/canvas_state.dart';
import 'format_bar_shell.dart';
import '../models/media_object.dart';
import '../models/note_document.dart';

// barra che sostituisce la CanvasToolbar mentre si modifica una tabella
class TabellaFormatBar extends StatelessWidget {
  final CanvasState state;
  final NoteDocument document;
  final VoidCallback onChanged;
  final VoidCallback onDone;

  const TabellaFormatBar({
    super.key,
    required this.state,
    required this.document,
    required this.onChanged,
    required this.onDone,
  });

  MediaObject? get _tabella =>
      state.mediaById(state.mediaInModificaTestoId ?? '');

  void _aggiungiRiga(MediaObject m) {
    m.righeTabella++;
    m.celleTabella.add(List.generate(m.colonneTabella, (_) => ''));
    onChanged();
  }

  void _rimuoviRiga(MediaObject m) {
    if (m.righeTabella <= 1) return;
    m.righeTabella--;
    if (m.celleTabella.length > m.righeTabella) m.celleTabella.removeLast();
    onChanged();
  }

  void _aggiungiColonna(MediaObject m) {
    m.colonneTabella++;
    for (final riga in m.celleTabella) {
      riga.add('');
    }
    onChanged();
  }

  void _rimuoviColonna(MediaObject m) {
    if (m.colonneTabella <= 1) return;
    m.colonneTabella--;
    for (final riga in m.celleTabella) {
      if (riga.length > m.colonneTabella) riga.removeLast();
    }
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final m = _tabella;
    if (m == null) return const SizedBox.shrink();

    return FormatBarShell(
      onDone: onDone,
      gap: 8,
      children: [
        _stepper(
          icon: Icons.table_rows_outlined,
          label: '${m.righeTabella} righe',
          onAdd: () => _aggiungiRiga(m),
          onRemove: () => _rimuoviRiga(m),
        ),
        const SizedBox(width: 12),
        _stepper(
          icon: Icons.view_column_outlined,
          label: '${m.colonneTabella} colonne',
          onAdd: () => _aggiungiColonna(m),
          onRemove: () => _rimuoviColonna(m),
        ),
      ],
    );
  }

  Widget _stepper({
    required IconData icon,
    required String label,
    required VoidCallback onAdd,
    required VoidCallback onRemove,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16),
        const SizedBox(width: 4),
        IconButton(
          icon: const Icon(Icons.remove_circle_outline, size: 18),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          onPressed: onRemove,
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
        IconButton(
          icon: const Icon(Icons.add_circle_outline, size: 18),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          onPressed: onAdd,
        ),
      ],
    );
  }
}
