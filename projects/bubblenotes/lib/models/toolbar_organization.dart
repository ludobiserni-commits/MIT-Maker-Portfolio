import 'package:material_ui/material_ui.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'canvas_tool.dart';

enum ToolListOrderMode { alfabetico, personalizzato, lastUsed }

enum ToolbarToolId {
  penna,
  evidenziatore,
  secchiello,
  gomma,
  gommaEvidenziatore,
  eliminaBolla,
  eliminaConnessione,
  testo,
  tabella,
  aggiungiImmagine,
  bollaLibera,
  creaConnessione,
  bolleRe,
  spilloPosiziona,
  lasso,
  autoLayout,
  autoResize,
  righello,
}

class ToolbarToolSpec {
  final ToolbarToolId id;
  final String label;
  final String description;
  final IconData icon;
  final Strumento? strumento;
  final bool isImmediateAction;

  const ToolbarToolSpec({
    required this.id,
    required this.label,
    required this.description,
    required this.icon,
    this.strumento,
    this.isImmediateAction = false,
  });
}

class ToolListDefinition {
  final String id;
  final String title;
  final IconData icon;
  final ToolbarToolId defaultMostUseful;
  final List<ToolbarToolId> defaultTools;

  const ToolListDefinition({
    required this.id,
    required this.title,
    required this.icon,
    required this.defaultMostUseful,
    required this.defaultTools,
  });
}

const Map<ToolbarToolId, ToolbarToolSpec> toolbarToolSpecs = {
  ToolbarToolId.penna: ToolbarToolSpec(
    id: ToolbarToolId.penna,
    label: 'Penna',
    description: 'Scrivi e disegna a mano libera sulle bolle o sul foglio.',
    icon: Icons.edit,
    strumento: Strumento.penna,
  ),
  ToolbarToolId.evidenziatore: ToolbarToolSpec(
    id: ToolbarToolId.evidenziatore,
    label: 'Evidenziatore',
    description: 'Evidenzia appunti e schemi con tratto semitrasparente.',
    icon: Icons.highlight,
    strumento: Strumento.evidenziatore,
  ),
  ToolbarToolId.secchiello: ToolbarToolSpec(
    id: ToolbarToolId.secchiello,
    label: 'Secchiello',
    description: 'Riempi di colore le bolle o le aree chiuse.',
    icon: Icons.format_color_fill,
    strumento: Strumento.secchiello,
  ),
  ToolbarToolId.gomma: ToolbarToolSpec(
    id: ToolbarToolId.gomma,
    label: 'Gomma',
    description: 'Cancella tratti di penna ed evidenziatore.',
    icon: Symbols.ink_eraser_rounded,
    strumento: Strumento.gomma,
  ),
  ToolbarToolId.gommaEvidenziatore: ToolbarToolSpec(
    id: ToolbarToolId.gommaEvidenziatore,
    label: 'Cancella evidenziatore',
    description: 'Rimuove soltanto i tratti dell\'evidenziatore.',
    icon: Icons.format_color_reset,
    strumento: Strumento.gommaEvidenziatore,
  ),
  ToolbarToolId.eliminaBolla: ToolbarToolSpec(
    id: ToolbarToolId.eliminaBolla,
    label: 'Elimina bolla',
    description: 'Tocca una bolla per eliminarla dal documento.',
    icon: Icons.delete_outline,
    strumento: Strumento.eliminaBolla,
  ),
  ToolbarToolId.eliminaConnessione: ToolbarToolSpec(
    id: ToolbarToolId.eliminaConnessione,
    label: 'Elimina freccia',
    description: 'Tocca un collegamento per eliminarlo.',
    icon: Icons.link_off,
    strumento: Strumento.eliminaConnessione,
  ),
  ToolbarToolId.testo: ToolbarToolSpec(
    id: ToolbarToolId.testo,
    label: 'Casella di testo',
    description:
        'Trascina sul canvas per inserire una casella di testo digitato.',
    icon: Icons.text_fields,
    strumento: Strumento.testo,
  ),
  ToolbarToolId.tabella: ToolbarToolSpec(
    id: ToolbarToolId.tabella,
    label: 'Tabella',
    description: 'Inserisce una tabella modificabile sul foglio.',
    icon: Icons.table_chart_outlined,
    strumento: Strumento.tabella,
  ),
  ToolbarToolId.aggiungiImmagine: ToolbarToolSpec(
    id: ToolbarToolId.aggiungiImmagine,
    label: 'Immagine',
    description: 'Importa una nuova immagine o riusa quelle già caricate.',
    icon: Icons.image_outlined,
    isImmediateAction: true,
  ),
  ToolbarToolId.bollaLibera: ToolbarToolSpec(
    id: ToolbarToolId.bollaLibera,
    label: 'Nuova bolla',
    description: 'Crea subito una nuova bolla al centro della vista.',
    icon: Icons.circle_outlined,
    strumento: Strumento.bollaLibera,
    isImmediateAction: true,
  ),
  ToolbarToolId.creaConnessione: ToolbarToolSpec(
    id: ToolbarToolId.creaConnessione,
    label: 'Crea collegamento',
    description: 'Collega due bolle tracciando una freccia tra di esse.',
    icon: Icons.link,
    strumento: Strumento.creaConnessione,
  ),
  ToolbarToolId.bolleRe: ToolbarToolSpec(
    id: ToolbarToolId.bolleRe,
    label: 'Bolla Re (radice)',
    description: 'Imposta una bolla come nodo radice principale della mappa.',
    icon: Icons.workspace_premium,
    strumento: Strumento.bolleRe,
  ),
  ToolbarToolId.spilloPosiziona: ToolbarToolSpec(
    id: ToolbarToolId.spilloPosiziona,
    label: 'Spillo (pin)',
    description: 'Aggiunge uno spillo interno a una bolla per ancorare frecce.',
    icon: Icons.push_pin_outlined,
    strumento: Strumento.spilloPosiziona,
  ),
  ToolbarToolId.lasso: ToolbarToolSpec(
    id: ToolbarToolId.lasso,
    label: 'Lasso',
    description: 'Seleziona bolle, tratti e oggetti da spostare o copiare.',
    icon: Icons.highlight_alt,
    strumento: Strumento.lasso,
  ),
  ToolbarToolId.autoLayout: ToolbarToolSpec(
    id: ToolbarToolId.autoLayout,
    label: 'Auto layout',
    description:
        'Dispone automaticamente le bolle (Albero, Radiale, Grafo, Originale).',
    icon: Icons.account_tree_outlined,
    isImmediateAction: true,
  ),
  ToolbarToolId.autoResize: ToolbarToolSpec(
    id: ToolbarToolId.autoResize,
    label: 'Auto resize bolle',
    description:
        'Adatta automaticamente le dimensioni delle bolle al contenuto.',
    icon: Icons.aspect_ratio_outlined,
    isImmediateAction: true,
  ),
  ToolbarToolId.righello: ToolbarToolSpec(
    id: ToolbarToolId.righello,
    label: 'Righello',
    description: 'Misura la distanza tra due punti del foglio.',
    icon: Icons.straighten,
    strumento: Strumento.righello,
  ),
};

const List<ToolListDefinition> defaultToolListDefinitions = [
  ToolListDefinition(
    id: 'scrittura',
    title: 'Scrittura',
    icon: Icons.edit,
    defaultMostUseful: ToolbarToolId.penna,
    defaultTools: [
      ToolbarToolId.penna,
      ToolbarToolId.evidenziatore,
      ToolbarToolId.secchiello,
    ],
  ),
  ToolListDefinition(
    id: 'cancellazione',
    title: 'Cancella',
    icon: Icons.backspace_outlined,
    defaultMostUseful: ToolbarToolId.gomma,
    defaultTools: [
      ToolbarToolId.gomma,
      ToolbarToolId.gommaEvidenziatore,
      ToolbarToolId.eliminaBolla,
      ToolbarToolId.eliminaConnessione,
    ],
  ),
  ToolListDefinition(
    id: 'contenuti',
    title: 'Contenuti',
    icon: Icons.text_fields,
    defaultMostUseful: ToolbarToolId.testo,
    defaultTools: [
      ToolbarToolId.testo,
      ToolbarToolId.tabella,
      ToolbarToolId.aggiungiImmagine,
    ],
  ),
  ToolListDefinition(
    id: 'bolle',
    title: 'Bolle',
    icon: Icons.circle_outlined,
    defaultMostUseful: ToolbarToolId.bollaLibera,
    defaultTools: [
      ToolbarToolId.bollaLibera,
      ToolbarToolId.creaConnessione,
      ToolbarToolId.bolleRe,
      ToolbarToolId.spilloPosiziona,
    ],
  ),
  ToolListDefinition(
    id: 'layout',
    title: 'Layout',
    icon: Icons.highlight_alt,
    defaultMostUseful: ToolbarToolId.lasso,
    defaultTools: [
      ToolbarToolId.lasso,
      ToolbarToolId.autoLayout,
      ToolbarToolId.autoResize,
      ToolbarToolId.righello,
    ],
  ),
];

ToolbarToolSpec specOfTool(ToolbarToolId id) => toolbarToolSpecs[id]!;

ToolbarToolId? toolIdFromStrumento(Strumento s) {
  for (final spec in toolbarToolSpecs.values) {
    if (spec.strumento == s) return spec.id;
  }
  return null;
}

Map<String, List<ToolbarToolId>> defaultCustomToolLists() => {
  for (final def in defaultToolListDefinitions)
    def.id: List<ToolbarToolId>.from(def.defaultTools),
};

Map<String, ToolbarToolId> defaultLastUsedTools() => {
  for (final def in defaultToolListDefinitions) def.id: def.defaultMostUseful,
};

List<ToolbarToolId> defaultToolRecency() => [
  // prima gli strumenti più utili di ciascuna lista, poi gli altri
  for (final def in defaultToolListDefinitions) def.defaultMostUseful,
  for (final def in defaultToolListDefinitions)
    for (final tool in def.defaultTools)
      if (tool != def.defaultMostUseful) tool,
];

Map<String, List<ToolbarToolId>> sanitizeCustomToolLists(
  Map<String, List<ToolbarToolId>>? raw,
) {
  if (raw == null) return defaultCustomToolLists();
  final seen = <ToolbarToolId>{};
  final result = <String, List<ToolbarToolId>>{};

  for (final def in defaultToolListDefinitions) {
    final incoming = raw[def.id] ?? const <ToolbarToolId>[];
    final cleaned = <ToolbarToolId>[];
    for (final id in incoming) {
      if (seen.add(id)) {
        cleaned.add(id);
      }
    }
    result[def.id] = cleaned;
  }

  // Re-inserisce eventuali tool mancanti nella loro lista predefinita
  for (final def in defaultToolListDefinitions) {
    for (final tool in def.defaultTools) {
      if (seen.add(tool)) {
        result[def.id]!.add(tool);
      }
    }
  }

  // se una lista dovesse risultare comunque vuota, ripristina tutto al default
  for (final def in defaultToolListDefinitions) {
    if (result[def.id]!.isEmpty) {
      return defaultCustomToolLists();
    }
  }
  return result;
}

List<ToolbarToolId> sortToolsForList({
  required List<ToolbarToolId> tools,
  required ToolListOrderMode mode,
  required List<ToolbarToolId> recencyOrder,
}) {
  final copy = List<ToolbarToolId>.from(tools);
  switch (mode) {
    case ToolListOrderMode.personalizzato:
      return copy;
    case ToolListOrderMode.alfabetico:
      copy.sort(
        (a, b) => specOfTool(
          a,
        ).label.toLowerCase().compareTo(specOfTool(b).label.toLowerCase()),
      );
      return copy;
    case ToolListOrderMode.lastUsed:
      final rank = <ToolbarToolId, int>{
        for (int i = 0; i < recencyOrder.length; i++) recencyOrder[i]: i,
      };
      copy.sort((a, b) {
        final ra = rank[a] ?? 10000;
        final rb = rank[b] ?? 10000;
        if (ra != rb) return ra.compareTo(rb);
        return tools.indexOf(a).compareTo(tools.indexOf(b));
      });
      return copy;
  }
}
