import 'package:material_ui/material_ui.dart';

// cinque colori predefiniti + cinque slot personalizzabili dall'utente
class ColorPalette {
  static const List<Color> pennaPreset = [
    Color(0xFF000000),
    Color(0xFFD32F2F),
    Color(0xFF1976D2),
    Color(0xFF388E3C),
    Color(0xFF757575),
  ];

  static const List<Color> evidenziatorePreset = [
    Color(0xFFFFEB3B),
    Color(0xFFCDDC39),
    Color(0xFFF48FB1),
    Color(0xFFFFB74D),
    Color(0xFF80DEEA),
  ];

  static List<Color> defaultCustomPen() =>
      List.filled(5, const Color(0xFF9E9E9E));

  static List<Color> defaultCustomHighlighter() =>
      List.filled(5, const Color(0xFFFFEB3B));

  static List<Color> pennaCompleta(List<Color> custom) => [
    ...pennaPreset,
    ...custom.take(5).padRight(5, const Color(0xFF9E9E9E)),
  ];

  static List<Color> evidenziatoreCompleta(List<Color> custom) => [
    ...evidenziatorePreset,
    ...custom.take(5).padRight(5, const Color(0xFFFFEB3B)),
  ];
}

extension _PadRight<E> on Iterable<E> {
  List<E> padRight(int count, E fill) {
    final list = take(count).toList();
    while (list.length < count) {
      list.add(fill);
    }
    return list;
  }
}
