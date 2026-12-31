import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'eyedropper_overlay.dart';

// dialog per la scelta di un colore personalizzato
class ColorWheelDialog extends StatefulWidget {
  final Color coloreIniziale;

  // se fornito, usato dalla pipetta quando il toggle "colore reale" è attivo
  final Color? Function(Offset globalPosition)? colorePuroProvider;

  const ColorWheelDialog({
    super.key,
    required this.coloreIniziale,
    this.colorePuroProvider,
  });

  @override
  State<ColorWheelDialog> createState() => _ColorWheelDialogState();
}

class _ColorWheelDialogState extends State<ColorWheelDialog> {
  static const bool _coloreRealeAbilitato = false;

  // piccola protezione di sicurezza per lo Slider
  static HSVColor _hsvSicuro(Color colore) {
    final hsv = HSVColor.fromColor(colore);
    return hsv.withValue(hsv.value.clamp(0.0, 1.0));
  }

  late HSVColor _hsv = _hsvSicuro(widget.coloreIniziale);

  // ON  = colore reale dello stroke OFF = colore visivo a schermo
  bool _pipettaColoreReale = true;

  Future<void> _avviaPipetta() async {
    final navigator = Navigator.of(context, rootNavigator: true);

    final risultato = await navigator.push<Color>(
      PageRouteBuilder(
        opaque: false,
        barrierColor: Colors.transparent,
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (ctx, _, _) => EyedropperOverlay(
          onColorPicked: (color) => Navigator.of(ctx).pop(color),
          onCancel: () => Navigator.of(ctx).pop(),
          colorePuroProvider: (_coloreRealeAbilitato && _pipettaColoreReale)
              ? widget.colorePuroProvider
              : null,
        ),
      ),
    );

    if (risultato != null && mounted) {
      setState(() => _hsv = _hsvSicuro(risultato));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Scegli colore'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onPanDown: (details) => _pick(details.localPosition),
            onPanUpdate: (details) => _pick(details.localPosition),
            child: CustomPaint(
              size: const Size.square(220),
              painter: _ColorWheelPainter(value: _hsv.value),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: _hsv.toColor(),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.black26),
                ),
              ),
              Expanded(
                child: Slider(
                  value: _hsv.value,
                  min: 0.0,
                  max: 1.0,
                  onChanged: (value) {
                    setState(() => _hsv = _hsv.withValue(value));
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 12),
          Row(
            children: [
              _PipetteButtonInline(onTap: _avviaPipetta),
              if (_coloreRealeAbilitato) ...[
                const SizedBox(width: 10),
                Expanded(child: _buildToggle(context)),
              ],
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annulla'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _hsv.toColor()),
          child: const Text('OK'),
        ),
      ],
    );
  }

  Widget _buildToggle(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Tooltip(
      message: _pipettaColoreReale
          ? 'Pipetta: colore reale (ignora opacità/sfondo). Tocca per usare il colore visivo a schermo.'
          : 'Pipetta: colore visivo a schermo (con opacità/sfondo). Tocca per usare il colore reale.',
      child: GestureDetector(
        onTap: () => setState(() => _pipettaColoreReale = !_pipettaColoreReale),
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: _pipettaColoreReale
                ? cs.primaryContainer
                : cs.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: cs.outlineVariant),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _pipettaColoreReale ? Icons.opacity_outlined : Icons.gradient,
                size: 16,
                color: _pipettaColoreReale
                    ? cs.onPrimaryContainer
                    : cs.onSurfaceVariant,
              ),
              const SizedBox(width: 4),
              Text(
                _pipettaColoreReale ? 'Colore reale' : 'Colore visivo',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: _pipettaColoreReale
                      ? cs.onPrimaryContainer
                      : cs.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _pick(Offset pos) {
    const size = 220.0;
    final center = const Offset(size / 2, size / 2);
    final delta = pos - center;
    final radius = size / 2;
    final distance = delta.distance.clamp(0.0, radius);
    final angle = math.atan2(delta.dy, delta.dx);
    final hue = ((angle * 180 / math.pi) + 360) % 360;
    final saturation = (distance / radius).clamp(0.0, 1.0);
    setState(() => _hsv = HSVColor.fromAHSV(1, hue, saturation, _hsv.value));
  }
}

class _PipetteButtonInline extends StatelessWidget {
  final VoidCallback onTap;
  const _PipetteButtonInline({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          shape: BoxShape.circle,
          border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
        child: const Icon(Icons.colorize_outlined, size: 18),
      ),
    );
  }
}

class _ColorWheelPainter extends CustomPainter {
  final double value;

  const _ColorWheelPainter({required this.value});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    const steps = 96;
    final paint = Paint()..style = PaintingStyle.fill;

    for (var i = 0; i < steps; i++) {
      final start = i * 2 * math.pi / steps;
      final sweep = 2 * math.pi / steps + 0.01;
      paint.shader = SweepGradient(
        startAngle: start,
        endAngle: start + sweep,
        colors: [
          HSVColor.fromAHSV(1, i * 360 / steps, 1, value).toColor(),
          HSVColor.fromAHSV(1, (i + 1) * 360 / steps, 1, value).toColor(),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start,
        sweep,
        true,
        paint,
      );
    }

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = const RadialGradient(
          colors: [Colors.white, Colors.transparent],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.black26,
    );
  }

  @override
  bool shouldRepaint(covariant _ColorWheelPainter oldDelegate) =>
      oldDelegate.value != value;
}
