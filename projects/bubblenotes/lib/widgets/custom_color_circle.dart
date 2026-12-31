import 'package:material_ui/material_ui.dart';

class CustomColorCircle extends StatelessWidget {
  final Color? color;

  const CustomColorCircle({super.key, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: color ?? Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.grey),
      ),
      child: color == null ? const Icon(Icons.colorize, size: 20) : null,
    );
  }
}
