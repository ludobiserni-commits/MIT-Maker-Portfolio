import 'package:material_ui/material_ui.dart';

import '../canvas/canvas_state.dart';
import '../models/canvas_tool.dart';
import '../models/toolbar_organization.dart';
import '../services/document_session.dart';
import 'tabella_size_dialog.dart';
import 'tool_options_sheet.dart';

class CanvasToolbar extends StatefulWidget {
  final CanvasState state;
  final DocumentSession session;
  final VoidCallback onChanged;
  final void Function([Strumento? strumento]) onShowOptions;
  final VoidCallback onAddBubble;
  final VoidCallback onAddImage;
  final VoidCallback onAutoLayout;
  final VoidCallback? onAutoResize;
  final VoidCallback onUndo;
  final VoidCallback onRedo;
  final VoidCallback? onSettings;

  const CanvasToolbar({
    super.key,
    required this.state,
    required this.session,
    required this.onChanged,
    required this.onShowOptions,
    required this.onAddBubble,
    required this.onAddImage,
    required this.onAutoLayout,
    this.onAutoResize,
    required this.onUndo,
    required this.onRedo,
    this.onSettings,
  });

  @override
  State<CanvasToolbar> createState() => _CanvasToolbarState();
}

class _CanvasToolbarState extends State<CanvasToolbar> {
  final GlobalKey _toolbarKey = GlobalKey();
  CanvasState get state => widget.state;
  DocumentSession get session => widget.session;

  @override
  void initState() {
    super.initState();
    session.addListener(_onSessionChanged);
  }

  @override
  void didUpdateWidget(covariant CanvasToolbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session) {
      oldWidget.session.removeListener(_onSessionChanged);
      widget.session.addListener(_onSessionChanged);
    }
  }

  void _onSessionChanged() {
    if (!mounted) return;
    setState(() {});
  }

  @override
  void dispose() {
    session.removeListener(_onSessionChanged);
    super.dispose();
  }

  bool _isToolActive(ToolbarToolId toolId) {
    final spec = specOfTool(toolId);
    if (spec.isImmediateAction || spec.strumento == null) return false;
    return state.strumentoAttivo == spec.strumento;
  }

  void _activateOrRunTool(ToolbarToolId toolId) {
    final spec = specOfTool(toolId);
    if (spec.strumento != null && spec.strumento != Strumento.lasso) {
      state.clearLasso();
    }
    session.recordToolUsed(toolId);

    switch (toolId) {
      case ToolbarToolId.bollaLibera:
        widget.onAddBubble();
        return;
      case ToolbarToolId.aggiungiImmagine:
        widget.onAddImage();
        return;
      case ToolbarToolId.autoLayout:
        widget.onAutoLayout();
        return;
      case ToolbarToolId.autoResize:
        widget.onAutoResize?.call();
        return;
      default:
        final strumento = specOfTool(toolId).strumento;
        if (strumento != null) {
          state.strumentoAttivo = strumento;
          state.bollaSorgenteConnessione = null;
          state.spilloSorgenteConnessioneIndex = null;
          session.saveCanvasToolPrefs(state);
          widget.onChanged();
        }
    }
  }

  void _openToolSettings(ToolbarToolId toolId) {
    if (toolId == ToolbarToolId.tabella) {
      _mostraOpzioniTabella(context);
      return;
    }
    if (toolId == ToolbarToolId.autoLayout) {
      _mostraOpzioniAutoLayout(context);
      return;
    }
    final spec = specOfTool(toolId);
    if (spec.strumento != null) {
      widget.onShowOptions(spec.strumento);
    } else {
      showActionToolInfoSheet(context, spec: spec);
    }
  }

  (IconData, String, int?) _iconAndTooltipForTool(ToolbarToolId toolId) {
    if (toolId == ToolbarToolId.autoLayout) {
      final layoutIndex =
          (state.document.autoLayoutState?['index'] as num? ?? 0).toInt() % 2;
      final (iconData, tooltipMsg) = switch (layoutIndex) {
        1 => (Icons.account_tree_outlined, 'Auto layout: Albero'),
        _ => (Icons.restore_outlined, 'Auto layout: Originale'),
      };
      return (iconData, tooltipMsg, layoutIndex);
    }
    final spec = specOfTool(toolId);
    return (spec.icon, spec.label, null);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final barBg = isDark ? const Color(0xFF262629) : const Color(0xFFF2F2F5);
    return Material(
      key: _toolbarKey,
      elevation: 4,
      color: barBg,
      child: Container(
        decoration: BoxDecoration(
          color: barBg,
          border: Border(
            bottom: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.6)),
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: SizedBox(
          height: 34,
          child: Row(
            children: [
              _iconButton(
                cs,
                Icons.undo,
                'Indietro',
                widget.onUndo,
                enabled: state.canUndo,
              ),
              _iconButton(
                cs,
                Icons.redo,
                'Avanti',
                widget.onRedo,
                enabled: state.canRedo,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final toolId in ToolbarToolId.values.where(
                        (id) =>
                            id != ToolbarToolId.tabella &&
                            id != ToolbarToolId.secchiello &&
                            id != ToolbarToolId.bolleRe,
                      ))
                        _buildFlatToolButton(context, cs, toolId),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              _scritturaDitoButton(cs),
              _iconButton(cs, Icons.settings_outlined, 'Impostazioni', () {
                if (widget.onSettings != null) {
                  widget.onSettings!();
                } else {
                  Navigator.of(context).pushNamed('/settings');
                }
              }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFlatToolButton(
    BuildContext context,
    ColorScheme cs,
    ToolbarToolId toolId,
  ) {
    final (icon, label, _) = _iconAndTooltipForTool(toolId);
    final isActive = _isToolActive(toolId);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Tooltip(
        message: label,
        child: GestureDetector(
          onLongPress: () => _openToolSettings(toolId),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () {
              if (isActive) {
                _openToolSettings(toolId);
              } else {
                _activateOrRunTool(toolId);
              }
            },
            child: Container(
              width: 32,
              height: 30,
              decoration: BoxDecoration(
                color: isActive ? cs.primary : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                icon,
                size: 18,
                weight: toolId == ToolbarToolId.gomma ? 600 : null,
                opticalSize: toolId == ToolbarToolId.gomma ? 24 : null,
                color: isActive ? cs.onPrimary : cs.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _mostraOpzioniAutoLayout(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => SafeArea(
          child: SwitchListTile(
            title: const Text('Auto layout su tutta la pagina'),
            subtitle: Text(
              state.autoLayoutTuttaPagina
                  ? 'Pagina corrente'
                  : 'Ultimo insieme collegato',
            ),
            value: state.autoLayoutTuttaPagina,
            onChanged: (value) {
              state.autoLayoutTuttaPagina = value;
              setModalState(() {});
              widget.onChanged();
            },
          ),
        ),
      ),
    );
  }

  Widget _scritturaDitoButton(ColorScheme cs) {
    final attivo = state.scritturaColDito;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Tooltip(
        message: attivo
            ? 'Scrittura col dito: ATTIVA (pan solo con 2 dita)'
            : 'Scrittura col dito: DISATTIVA (tocca per scrivere col dito)',
        child: InkWell(
          onTap: () {
            state.scritturaColDito = !state.scritturaColDito;
            widget.onChanged();
          },
          borderRadius: BorderRadius.circular(10),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: attivo ? cs.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: attivo ? cs.primary : cs.outlineVariant,
              ),
            ),
            child: Icon(
              Icons.touch_app,
              size: 18,
              color: attivo ? cs.onPrimary : cs.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }

  Widget _iconButton(
    ColorScheme cs,
    IconData icon,
    String tooltip,
    VoidCallback onTap, {
    bool enabled = true,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: enabled ? Colors.transparent : cs.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: cs.outlineVariant),
            ),
            child: Icon(icon, size: 18, color: cs.onSurfaceVariant),
          ),
        ),
      ),
    );
  }

  Future<void> _mostraOpzioniTabella(BuildContext context) async {
    final result = await showDialog<(int, int)>(
      context: context,
      builder: (_) => const TabellaSizeDialog(),
    );
    if (result != null && mounted) {
      state.tabellaRigheDefault = result.$1;
      state.tabellaColonneDefault = result.$2;
      widget.onChanged();
    }
  }
}
