import 'package:material_ui/material_ui.dart';

import '../models/media_object.dart';

class TestoEditOverlay extends StatefulWidget {
  final MediaObject media;
  final Matrix4 transform;
  final Offset canvasInset;
  final ValueChanged<String> onChanged;
  final VoidCallback onDismiss;
  final KeyEventResult Function(FocusNode, KeyEvent)? onKeyEvent;
  final FocusNode? focusNode;
  final TextEditingController? controller;
  final bool followsCanvasTransform;
  final double rotationRadians;

  const TestoEditOverlay({
    required this.media,
    required this.transform,
    required this.canvasInset,
    required this.onChanged,
    required this.onDismiss,
    this.onKeyEvent,
    this.focusNode,
    this.controller,
    this.followsCanvasTransform = false,
    this.rotationRadians = 0.0,
    super.key,
  });

  @override
  State<TestoEditOverlay> createState() => _TestoEditOverlayState();
}

class _TestoEditOverlayState extends State<TestoEditOverlay> {
  late TextEditingController _controller;
  late FocusNode _focusNode;
  bool _ownsController = false;
  bool _ownsFocusNode = false;

  TextEditingController _createController() => TextEditingController.fromValue(
    TextEditingValue(
      text: widget.media.testo,
      selection: TextSelection.collapsed(offset: widget.media.testo.length),
    ),
  );

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? _createController();
    _ownsController = widget.controller == null;
    _focusNode = widget.focusNode ?? FocusNode(onKeyEvent: widget.onKeyEvent);
    _ownsFocusNode = widget.focusNode == null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _focusNode.requestFocus();
      }
    });
  }

  @override
  void didUpdateWidget(covariant TestoEditOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      if (_ownsController) _controller.dispose();
      _controller = widget.controller ?? _createController();
      _ownsController = widget.controller == null;
    }
    if (oldWidget.focusNode != widget.focusNode) {
      if (_ownsFocusNode) _focusNode.dispose();
      _focusNode = widget.focusNode ?? FocusNode(onKeyEvent: widget.onKeyEvent);
      _ownsFocusNode = widget.focusNode == null;
    }
    if (oldWidget.media.id != widget.media.id) {
      _controller.value = TextEditingValue(
        text: widget.media.testo,
        selection: TextSelection.collapsed(offset: widget.media.testo.length),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focusNode.requestFocus();
      });
    } else if (_controller.text != widget.media.testo) {
      final selection = _controller.selection;
      _controller.value = TextEditingValue(
        text: widget.media.testo,
        selection: TextSelection.collapsed(
          offset: selection.extentOffset.clamp(0, widget.media.testo.length),
        ),
      );
    }
  }

  @override
  void dispose() {
    if (_ownsController) _controller.dispose();
    if (_ownsFocusNode) _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.media;
    final scale = widget.followsCanvasTransform
        ? 1.0
        : widget.transform.getMaxScaleOnAxis();
    final worldTopLeft =
        Offset(m.posizione.dx, m.posizione.dy) + widget.canvasInset;
    final screenTopLeft = widget.followsCanvasTransform
        ? worldTopLeft
        : MatrixUtils.transformPoint(widget.transform, worldTopLeft);
    final width = m.larghezza * scale;
    final height = m.altezza * scale;

    return Positioned(
      left: screenTopLeft.dx,
      top: screenTopLeft.dy,
      width: width,
      height: height,
      child: Transform.rotate(
        angle: widget.rotationRadians,
        alignment: Alignment.center,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {}, // assorbe il tap per non chiudere la modifica
          child: Material(
            color: Colors.transparent,
            child: TextField(
              controller: _controller,
              focusNode: _focusNode,
              autofocus: true,
              magnifierConfiguration: TextMagnifierConfiguration.disabled,
              enableInteractiveSelection: true,
              keyboardType: TextInputType.multiline,
              textInputAction: TextInputAction.newline,
              maxLines: null,
              minLines: null,
              expands: true,
              textAlign: m.testoAllineamento,
              textAlignVertical: m.testoAllineamento == TextAlign.center
                  ? TextAlignVertical.center
                  : TextAlignVertical.top,
              style: TextStyle(
                color: m.coloreTesto,
                backgroundColor: m.coloreEvidenziazione,
                fontSize: m.fontSize * scale,
                fontFamily: m.fontFamily,
                fontWeight: m.testoGrassetto
                    ? FontWeight.bold
                    : FontWeight.normal,
                fontStyle: m.testoCorsivo ? FontStyle.italic : FontStyle.normal,
                decoration: TextDecoration.combine([
                  if (m.testoSottolineato) TextDecoration.underline,
                  if (m.testoBarrato) TextDecoration.lineThrough,
                ]),
              ),
              decoration: const InputDecoration(
                isDense: true,
                contentPadding: EdgeInsets.zero,
                border: InputBorder.none,
              ),
              onChanged: widget.onChanged,
            ),
          ),
        ),
      ),
    );
  }
}
