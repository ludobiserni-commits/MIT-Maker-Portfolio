import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../services/screen_capture.dart';

class EyedropperOverlay extends StatefulWidget {
  final ValueChanged<Color> onColorPicked;
  final VoidCallback onCancel;

  final Color? Function(Offset globalPosition)? colorePuroProvider;

  const EyedropperOverlay({
    super.key,
    required this.onColorPicked,
    required this.onCancel,
    this.colorePuroProvider,
  });

  @override
  State<EyedropperOverlay> createState() => _EyedropperOverlayState();
}

class _EyedropperOverlayState extends State<EyedropperOverlay> {
  static const double _pixelRatio = 1.0;
  static const double _lensSize = 110.0;
  static const int _lensSamples = 9; // griglia 9x9 di pixel ingranditi

  ui.Image? _screenshot;
  ByteData? _byteData;
  bool _loading = true;

  Offset? _fingerPos;
  Color? _currentColor;

  @override
  void initState() {
    super.initState();
    _captureScreen();
  }

  Future<void> _captureScreen() async {
    await Future.delayed(const Duration(milliseconds: 16));
    final image = await ScreenCapture.captureFullScreen(
      pixelRatio: _pixelRatio,
    );
    if (image == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final byteData = await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      if (!mounted) {
        image.dispose();
        return;
      }
      setState(() {
        _screenshot = image;
        _byteData = byteData;
        _loading = false;
      });
    } catch (_) {
      image.dispose();
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _screenshot?.dispose();
    super.dispose();
  }

  Color? _colorAt(Offset globalPos) {
    if (widget.colorePuroProvider != null) {
      return widget.colorePuroProvider!(globalPos);
    }

    final img = _screenshot;
    final data = _byteData;
    if (img == null || data == null) return null;
    return ScreenCapture.colorAt(img, data, globalPos, pixelRatio: _pixelRatio);
  }

  void _updateFinger(Offset globalPos) {
    setState(() {
      _fingerPos = globalPos;
      _currentColor = _colorAt(globalPos);
    });
  }

  void _confirm() {
    if (_currentColor != null) {
      widget.onColorPicked(_currentColor!);
    } else {
      widget.onCancel();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const ColoredBox(
        color: Colors.black26,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanStart: (details) => _updateFinger(details.globalPosition),
      onPanUpdate: (details) => _updateFinger(details.globalPosition),
      onPanEnd: (_) => _confirm(),
      onTapDown: (details) => _updateFinger(details.globalPosition),
      onTapUp: (_) => _confirm(),
      child: Stack(
        children: [
          if (_screenshot != null)
            Positioned.fill(
              child: RawImage(image: _screenshot, fit: BoxFit.fill),
            ),
          Positioned(
            top: 48,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.black87,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'Trascina per scegliere un colore, rilascia per confermare',
                  style: TextStyle(color: Colors.white, fontSize: 13),
                ),
              ),
            ),
          ),
          Positioned(
            top: 48,
            right: 16,
            child: SafeArea(
              child: IconButton.filled(
                onPressed: widget.onCancel,
                icon: const Icon(Icons.close),
                style: IconButton.styleFrom(backgroundColor: Colors.black54),
              ),
            ),
          ),
          if (_fingerPos != null) _buildLens(context),
        ],
      ),
    );
  }

  Widget _buildLens(BuildContext context) {
    final pos = _fingerPos!;
    // posiziona la lente sopra il dito, spostata per non essere coperta
    const offsetSopraDito = Offset(0, -140);
    var lensCenter = pos + offsetSopraDito;

    final size = MediaQuery.sizeOf(context);
    lensCenter = Offset(
      lensCenter.dx.clamp(_lensSize / 2 + 8, size.width - _lensSize / 2 - 8),
      lensCenter.dy.clamp(_lensSize / 2 + 8, size.height - _lensSize / 2 - 8),
    );

    final color = _currentColor;

    return Positioned(
      left: lensCenter.dx - _lensSize / 2 - 20,
      top: lensCenter.dy - _lensSize / 2 - 20,
      child: IgnorePointer(
        child: Container(
          width: _lensSize + 40,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [
              BoxShadow(
                color: Colors.black38,
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: _lensSize,
                  height: _lensSize,
                  child: CustomPaint(
                    painter: _MagnifierPainter(
                      screenshot: _screenshot,
                      centerGlobal: pos,
                      samples: _lensSamples,
                      pixelRatio: _pixelRatio,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: color ?? Colors.transparent,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.black26),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    color != null
                        ? '#${color.toARGB32().toRadixString(16).substring(2).toUpperCase()}'
                        : '-',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MagnifierPainter extends CustomPainter {
  final ui.Image? screenshot;
  final Offset centerGlobal;
  final int samples;
  final double pixelRatio;

  _MagnifierPainter({
    required this.screenshot,
    required this.centerGlobal,
    required this.samples,
    required this.pixelRatio,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final img = screenshot;
    if (img == null) return;

    final cellSize = size.width / samples;
    final half = samples ~/ 2;

    final cx = (centerGlobal.dx * pixelRatio).round();
    final cy = (centerGlobal.dy * pixelRatio).round();

    final srcRect = Rect.fromLTWH(
      (cx - half).toDouble(),
      (cy - half).toDouble(),
      samples.toDouble(),
      samples.toDouble(),
    );
    final dstRect = Rect.fromLTWH(0, 0, size.width, size.height);

    canvas.save();
    canvas.clipRect(dstRect);
    final paint = Paint()
      ..filterQuality = FilterQuality.none; // pixel netti, niente sfocatura
    canvas.drawImageRect(img, srcRect, dstRect, paint);
    canvas.restore();

    // mirino centrale che indica il pixel esatto campionato
    final centerRect = Rect.fromLTWH(
      half * cellSize,
      half * cellSize,
      cellSize,
      cellSize,
    );
    canvas.drawRect(
      centerRect,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    canvas.drawRect(
      centerRect,
      Paint()
        ..color = Colors.black
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(covariant _MagnifierPainter oldDelegate) =>
      oldDelegate.centerGlobal != centerGlobal ||
      oldDelegate.screenshot != screenshot;
}
