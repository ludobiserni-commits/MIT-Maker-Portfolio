import 'package:material_ui/material_ui.dart';
import 'dart:math' as math;

import '../canvas/canvas_state.dart';
import '../models/canvas_tool.dart';
import '../services/document_session.dart';
import 'color_wheel_dialog.dart';

class FloatingColorPalette extends StatefulWidget {
  final DocumentSession session;
  final CanvasState state;
  final VoidCallback onChanged;

  const FloatingColorPalette({
    super.key,
    required this.session,
    required this.state,
    required this.onChanged,
  });

  @override
  State<FloatingColorPalette> createState() => _FloatingColorPaletteState();
}

class _FloatingColorPaletteState extends State<FloatingColorPalette> {
  String? get _toolKey => switch (widget.state.strumentoAttivo) {
    Strumento.penna => 'pen',
    Strumento.evidenziatore => 'highlighter',
    Strumento.secchiello => 'bucket',
    _ => null,
  };

  Color get _activeColor => switch (_toolKey) {
    'pen' => widget.state.coloreCorrente,
    'highlighter' => widget.state.coloreEvidenziatore,
    'bucket' => widget.state.coloreSecchiello,
    _ => Colors.transparent,
  };

  void _apply(Color color) {
    switch (_toolKey) {
      case 'pen':
        widget.state.coloreCorrente = color;
      case 'highlighter':
        widget.state.coloreEvidenziatore = color;
      case 'bucket':
        widget.state.coloreSecchiello = color;
    }
    widget.session.saveCanvasToolPrefs(widget.state);
    widget.onChanged();
  }

  Future<void> _editColor(int index, Color oldColor) async {
    final color = await showDialog<Color>(
      context: context,
      builder: (_) => ColorWheelDialog(coloreIniziale: oldColor),
    );
    if (!mounted) return;
    final key = _toolKey;
    if (color == null || key == null) return;
    final colors = widget.session.paletteForTool(key);
    colors[index] = color;
    await widget.session.savePaletteForTool(key, colors);
    if (!mounted) return;
    _apply(color);
    if (mounted) setState(() {});
  }

  void _snapToEdge(Size size) {
    const width = 42.0;
    const height = 140.0;
    final p = widget.session.floatingPalettePosition;
    final minX = 0.0;
    final maxX = math.max(0.0, size.width - width);
    final maxY = math.max(0.0, size.height - height - 8.0);
    final minY = math.min(48.0, maxY);
    final leftGap = p.dx;
    final rightGap = size.width - (p.dx + width);
    final snapped = Offset(
      leftGap <= rightGap ? minX : maxX,
      p.dy.clamp(minY, maxY),
    );
    widget.session.floatingPalettePosition = snapped;
    widget.session.saveFloatingPalettePosition(snapped);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.state.modalitaStudio) return const SizedBox.shrink();
    final key = _toolKey;
    if (key == null) return const SizedBox.shrink();
    return Positioned.fill(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final mediaSize = MediaQuery.sizeOf(context);
          final width = constraints.hasBoundedWidth && constraints.maxWidth > 0
              ? constraints.maxWidth
              : mediaSize.width;
          final height =
              constraints.hasBoundedHeight && constraints.maxHeight > 0
              ? constraints.maxHeight
              : mediaSize.height;
          final bounds = Size(width, height);
          final pos = widget.session.floatingPalettePosition;
          final colors = widget.session.paletteForTool(key).take(3).toList();
          const barW = 42.0;
          const barH = 140.0;
          final maxY = math.max(0.0, bounds.height - barH - 8.0);
          final minY = math.min(48.0, maxY);
          final maxX = math.max(0.0, bounds.width - barW);
          final left = pos.dx.clamp(0.0, maxX).toDouble();
          final top = pos.dy.clamp(minY, maxY).toDouble();
          final availablePaletteHeight = math.max(
            0.0,
            bounds.height - top - math.min(8.0, bounds.height),
          );
          if (left != pos.dx || top != pos.dy) {
            widget.session.floatingPalettePosition = Offset(left, top);
          }

          return Align(
            alignment: Alignment.topLeft,
            child: Padding(
              padding: EdgeInsets.only(left: left, top: top),
              child: Material(
                elevation: 3,
                color: Theme.of(
                  context,
                ).colorScheme.surface.withValues(alpha: 0.94),
                borderRadius: BorderRadius.circular(10),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: availablePaletteHeight,
                  ),
                  child: SingleChildScrollView(
                    child: SizedBox(
                      width: barW,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onPanUpdate: (details) {
                              final cur =
                                  widget.session.floatingPalettePosition;
                              final next = Offset(
                                (cur.dx + details.delta.dx).clamp(0.0, maxX),
                                (cur.dy + details.delta.dy).clamp(minY, maxY),
                              );
                              widget.session.floatingPalettePosition = next;
                              setState(() {});
                            },
                            onPanEnd: (_) => _snapToEdge(bounds),
                            child: const SizedBox(
                              width: barW,
                              height: 30,
                              child: Icon(Icons.drag_handle, size: 18),
                            ),
                          ),
                          ...colors.asMap().entries.map(
                            (entry) => GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => _apply(entry.value),
                              onLongPress: () =>
                                  _editColor(entry.key, entry.value),
                              child: SizedBox(
                                width: barW,
                                height: 34,
                                child: Center(
                                  child: Container(
                                    width: 22,
                                    height: 22,
                                    decoration: BoxDecoration(
                                      color: entry.value,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: entry.value == _activeColor
                                            ? Theme.of(
                                                context,
                                              ).colorScheme.primary
                                            : Theme.of(context)
                                                  .colorScheme
                                                  .onSurface
                                                  .withValues(alpha: 0.4),
                                        width: entry.value == _activeColor
                                            ? 3
                                            : 1,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
