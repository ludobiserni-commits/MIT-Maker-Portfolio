import 'package:material_ui/material_ui.dart';

import '../services/document_session.dart';

class DocumentTabsBar extends StatelessWidget {
  final DocumentSession session;
  final VoidCallback onTabChanged;

  const DocumentTabsBar({
    super.key,
    required this.session,
    required this.onTabChanged,
  });

  @override
  Widget build(BuildContext context) {
    final docs = session.openDocuments;
    final activeId = session.activeDocumentId;
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Material(
      color: isDark ? cs.surfaceContainerHigh : const Color(0xFFE8EAED),
      child: SizedBox(
        height: 34,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final doc = docs[index];
            final active = doc.id == activeId;
            return _TabChip(
              title: doc.titolo,
              active: active,
              colorScheme: cs,
              isDark: isDark,
              onTap: () {
                session.switchTo(doc.id);
                onTabChanged();
              },
              onClose: () async {
                await session.closeTab(doc.id);
                if (context.mounted) onTabChanged();
              },
            );
          },
        ),
      ),
    );
  }
}

class _TabChip extends StatelessWidget {
  final String title;
  final bool active;
  final ColorScheme colorScheme;
  final bool isDark;
  final VoidCallback onTap;
  final VoidCallback onClose;

  const _TabChip({
    required this.title,
    required this.active,
    required this.colorScheme,
    required this.isDark,
    required this.onTap,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final bg = active
        ? (isDark ? colorScheme.surface : Colors.white)
        : (isDark ? colorScheme.surfaceContainer : const Color(0xFFDADCE0));
    final fg = isDark ? colorScheme.onSurface : Colors.black87;

    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        elevation: active ? 1 : 0,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 200),
            child: Padding(
              padding: const EdgeInsets.only(
                left: 12,
                top: 6,
                bottom: 6,
                right: 4,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      title,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: active
                            ? FontWeight.w600
                            : FontWeight.normal,
                        color: fg,
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: onClose,
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        Icons.close,
                        size: 16,
                        color: fg.withValues(alpha: 0.65),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
