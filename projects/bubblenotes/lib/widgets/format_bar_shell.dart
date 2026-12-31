import 'package:material_ui/material_ui.dart';

class FormatBarShell extends StatelessWidget {
  final VoidCallback onDone;
  final double gap;
  final List<Widget> children;

  const FormatBarShell({
    super.key,
    required this.onDone,
    required this.children,
    this.gap = 4,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      elevation: 0,
      color: cs.surfaceContainerHighest,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
          child: SizedBox(
            height: 34,
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Fine',
                  icon: Icon(Icons.check, color: cs.primary),
                  iconSize: 20,
                  onPressed: onDone,
                ),
                SizedBox(width: gap),
                ...children,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
