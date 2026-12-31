import 'package:material_ui/material_ui.dart';

import '../models/color_palette.dart';
import '../models/note_document.dart';
import 'color_wheel_dialog.dart';

// riga di 5 preset + 5 personalizzabili con ruota colori
class ColorPalettePicker extends StatelessWidget {
  final List<Color> preset;
  final List<Color> custom;
  final Color selected;
  final ValueChanged<Color> onSelected;
  final void Function(int index, Color color) onCustomChanged;
  // fornito al sottomenù "colore personalizzato" per la pipetta con lente d'ingrandimento
  final Color? Function(Offset globalPosition)? colorePuroProvider;

  const ColorPalettePicker({
    super.key,
    required this.preset,
    required this.custom,
    required this.selected,
    required this.onSelected,
    required this.onCustomChanged,
    this.colorePuroProvider,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (var i = 0; i < preset.length; i++)
          _Swatch(
            color: preset[i],
            selected: selected == preset[i],
            onTap: () => onSelected(preset[i]),
          ),
        for (var i = 0; i < 5; i++)
          _CustomSwatch(
            color: custom[i],
            selected: selected == custom[i],
            onTap: () => onSelected(custom[i]),
            onEdit: () => _editCustom(context, i),
          ),
      ],
    );
  }

  Future<void> _editCustom(BuildContext context, int index) async {
    final picked = await showDialog<Color>(
      context: context,
      builder: (_) => ColorWheelDialog(
        coloreIniziale: custom[index],
        colorePuroProvider: colorePuroProvider,
      ),
    );
    if (picked != null && context.mounted) {
      onCustomChanged(index, picked);
      onSelected(picked);
    }
  }
}

class _Swatch extends StatelessWidget {
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _Swatch({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? Colors.blue.shade400 : Colors.grey.shade300,
            width: selected ? 3 : 1.5,
          ),
          boxShadow: color.computeLuminance() > 0.85
              ? const [BoxShadow(color: Colors.black12, blurRadius: 2)]
              : null,
        ),
      ),
    );
  }
}

class _CustomSwatch extends StatelessWidget {
  final Color color;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onEdit;

  const _CustomSwatch({
    required this.color,
    required this.selected,
    required this.onTap,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onEdit,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? Colors.blue.shade400 : Colors.grey.shade300,
                width: selected ? 3 : 1.5,
              ),
            ),
          ),
          Positioned(
            right: -2,
            bottom: -2,
            child: GestureDetector(
              onTap: onEdit,
              child: Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.grey.shade400),
                ),
                child: Icon(
                  Icons.palette,
                  size: 10,
                  color: Colors.grey.shade700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// helper per palette penna/evidenziatore di un documento
class DocumentColors {
  static List<Color> penna(NoteDocument doc) =>
      ColorPalette.pennaCompleta(doc.coloriPennaCustom);

  static List<Color> evidenziatore(NoteDocument doc) =>
      ColorPalette.evidenziatoreCompleta(doc.coloriEvidenziatoreCustom);
}
