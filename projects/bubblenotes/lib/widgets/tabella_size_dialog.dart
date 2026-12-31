import 'package:material_ui/material_ui.dart';

// dialog per scegliere numero di righe e colonne di una nuova tabella
class TabellaSizeDialog extends StatefulWidget {
  final int righeIniziali;
  final int colonneIniziali;

  const TabellaSizeDialog({
    super.key,
    this.righeIniziali = 3,
    this.colonneIniziali = 3,
  });

  @override
  State<TabellaSizeDialog> createState() => _TabellaSizeDialogState();
}

class _TabellaSizeDialogState extends State<TabellaSizeDialog> {
  late int _righe = widget.righeIniziali;
  late int _colonne = widget.colonneIniziali;

  static const _min = 1;
  static const _max = 20;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nuova tabella'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _stepperRow(
            label: 'Righe',
            value: _righe,
            onChanged: (v) => setState(() => _righe = v),
          ),
          const SizedBox(height: 12),
          _stepperRow(
            label: 'Colonne',
            value: _colonne,
            onChanged: (v) => setState(() => _colonne = v),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annulla'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, (_righe, _colonne)),
          child: const Text('Crea'),
        ),
      ],
    );
  }

  Widget _stepperRow({
    required String label,
    required int value,
    required ValueChanged<int> onChanged,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        IconButton(
          onPressed: value > _min ? () => onChanged(value - 1) : null,
          icon: const Icon(Icons.remove_circle_outline),
        ),
        SizedBox(
          width: 32,
          child: Text(
            '$value',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ),
        IconButton(
          onPressed: value < _max ? () => onChanged(value + 1) : null,
          icon: const Icon(Icons.add_circle_outline),
        ),
      ],
    );
  }
}
