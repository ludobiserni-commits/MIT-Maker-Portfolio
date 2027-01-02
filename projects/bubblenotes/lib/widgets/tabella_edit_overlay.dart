import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/media_object.dart';

class TabellaEditOverlay extends StatefulWidget {
  final MediaObject media;
  final Matrix4 transform;
  final Offset canvasInset;
  final ValueChanged<MediaObject> onChanged;
  final VoidCallback onDismiss;

  const TabellaEditOverlay({
    required this.media,
    required this.transform,
    required this.canvasInset,
    required this.onChanged,
    required this.onDismiss,
    super.key,
  });

  @override
  State<TabellaEditOverlay> createState() => _TabellaEditOverlayState();
}

class _TabellaEditOverlayState extends State<TabellaEditOverlay> {
  late List<List<TextEditingController>> _controllers;

  @override
  void initState() {
    super.initState();
    _controllers = _buildControllers();
  }

  List<List<TextEditingController>> _buildControllers() {
    final m = widget.media;
    return List.generate(
      m.righeTabella,
      (r) => List.generate(
        m.colonneTabella,
        (c) => TextEditingController(
          text: r < m.celleTabella.length && c < m.celleTabella[r].length
              ? m.celleTabella[r][c]
              : '',
        ),
      ),
    );
  }

  void _disposeControllers() {
    for (final row in _controllers) {
      for (final controller in row) {
        controller.dispose();
      }
    }
  }

  @override
  void didUpdateWidget(covariant TabellaEditOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.media.id != widget.media.id) {
      _disposeControllers();
      _controllers = _buildControllers();
      return;
    }
    _syncControllers();
  }

  void _syncControllers() {
    final media = widget.media;
    while (_controllers.length > media.righeTabella) {
      for (final controller in _controllers.removeLast()) {
        controller.dispose();
      }
    }
    while (_controllers.length < media.righeTabella) {
      _controllers.add([]);
    }
    for (var row = 0; row < media.righeTabella; row++) {
      final controllers = _controllers[row];
      while (controllers.length > media.colonneTabella) {
        controllers.removeLast().dispose();
      }
      while (controllers.length < media.colonneTabella) {
        final column = controllers.length;
        final text =
            row < media.celleTabella.length &&
                column < media.celleTabella[row].length
            ? media.celleTabella[row][column]
            : '';
        controllers.add(TextEditingController(text: text));
      }
      for (var column = 0; column < controllers.length; column++) {
        final text =
            row < media.celleTabella.length &&
                column < media.celleTabella[row].length
            ? media.celleTabella[row][column]
            : '';
        final controller = controllers[column];
        if (controller.text == text) continue;
        controller.value = TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(
            offset: controller.selection.extentOffset.clamp(0, text.length),
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _disposeControllers();
    super.dispose();
  }

  void _aggiornaCella(int r, int c, String testo) {
    final m = widget.media;
    while (m.celleTabella.length <= r) {
      m.celleTabella.add(List.generate(m.colonneTabella, (_) => ''));
    }
    while (m.celleTabella[r].length <= c) {
      m.celleTabella[r].add('');
    }
    m.celleTabella[r][c] = testo;
    final painter = TextPainter(
      text: TextSpan(
        text: testo.isEmpty ? ' ' : testo,
        style: TextStyle(fontSize: m.fontSize * 0.7),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: math.max(1.0, m.larghezza / m.colonneTabella - 8));
    m.altezza = math.max(m.altezza, (painter.height + 8) * m.righeTabella);
    painter.dispose();
    widget.onChanged(m);
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.media;
    final scale = widget.transform.getMaxScaleOnAxis();
    final worldTopLeft =
        Offset(m.posizione.dx, m.posizione.dy) + widget.canvasInset;
    final screenTopLeft = MatrixUtils.transformPoint(
      widget.transform,
      worldTopLeft,
    );
    final width = m.larghezza * scale;
    final height = m.altezza * scale;
    final cellW = width / m.colonneTabella;
    final cellH = height / m.righeTabella;

    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onDismiss,
            child: const SizedBox.expand(),
          ),
        ),
        Positioned(
          left: screenTopLeft.dx,
          top: screenTopLeft.dy,
          width: width,
          height: height,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {},
            child: Material(
              color: Colors.white.withValues(alpha: 0.95),
              child: Column(
                children: [
                  for (var r = 0; r < m.righeTabella; r++)
                    Expanded(
                      child: Row(
                        children: [
                          for (var c = 0; c < m.colonneTabella; c++)
                            _buildCell(m, r, c, cellW, cellH, scale),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCell(
    MediaObject m,
    int r,
    int c,
    double cellW,
    double cellH,
    double scale,
  ) {
    final controller = _controllers[r][c];

    return Container(
      width: cellW,
      height: cellH,
      decoration: BoxDecoration(
        border: Border.all(color: m.strokeColor, width: 1),
      ),
      child: TextField(
        controller: controller,
        keyboardType: TextInputType.multiline,
        textInputAction: TextInputAction.newline,
        maxLines: null,
        minLines: null,
        expands: true,
        textAlign: TextAlign.left,
        style: TextStyle(
          color: m.coloreTesto,
          fontSize: m.fontSize * 0.7 * scale,
        ),
        decoration: const InputDecoration(
          isDense: true,
          contentPadding: EdgeInsets.all(4),
          border: InputBorder.none,
        ),
        onChanged: (testo) => _aggiornaCella(r, c, testo),
      ),
    );
  }
}
