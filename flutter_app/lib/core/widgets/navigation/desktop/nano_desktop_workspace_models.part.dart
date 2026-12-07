// nano_desktop_workspace_models.part.dart — Enumeración y estado inmutable del workspace PC.
// QUÉ HACE: Define `DesktopWorkspaceTool` y `NanoDesktopWorkspaceState` con `copyWith`.
// CÓMO FUNCIONA: Se integra como `part` de `nano_desktop_workspace_provider.dart`.
// POR QUÉ EXISTE: Separa modelos de estado de la lógica de transición (SRP, < 100 líneas).
part of 'nano_desktop_workspace_provider.dart';

/// Herramientas reales acoplables como pestañas individuales en el panel lateral PC.
enum DesktopWorkspaceTool {
  dashboard('Inicio', CupertinoIcons.house),
  chat('Chat IA', CupertinoIcons.chat_bubble_2),
  models('Modelos', CupertinoIcons.cube_box),
  terminal('Terminal', CupertinoIcons.chevron_left_slash_chevron_right),
  whatsapp('WhatsApp', CupertinoIcons.chat_bubble_text),
  browser('Navegador', CupertinoIcons.globe),
  database('Datos', CupertinoIcons.table),
  skills('MCP y Skills', CupertinoIcons.sparkles),
  documents('Documentos', CupertinoIcons.doc_text),
  business('Negocio', CupertinoIcons.briefcase),
  settings('Ajustes', CupertinoIcons.gear);

  const DesktopWorkspaceTool(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// Estado serializable de pestañas, herramienta activa y vistas simultáneas del escritorio.
class NanoDesktopWorkspaceState {
  const NanoDesktopWorkspaceState({
    this.isOpen = false,
    this.openTabs = const [DesktopWorkspaceTool.chat],
    this.activeTab = DesktopWorkspaceTool.chat,
    this.parallelTools = const [],
    this.splitRatio = 0.58,
    this.colWeights = const [],
    this.rowWeights = const [],
  });

  final bool isOpen;
  final List<DesktopWorkspaceTool> openTabs;
  final DesktopWorkspaceTool activeTab;
  final List<DesktopWorkspaceTool> parallelTools;
  final double splitRatio;
  final List<double> colWeights;
  final List<double> rowWeights;

  /// Copia el estado preservando listas existentes cuando no se solicita un cambio.
  NanoDesktopWorkspaceState copyWith({
    bool? isOpen,
    List<DesktopWorkspaceTool>? openTabs,
    DesktopWorkspaceTool? activeTab,
    List<DesktopWorkspaceTool>? parallelTools,
    double? splitRatio,
    List<double>? colWeights,
    List<double>? rowWeights,
  }) => NanoDesktopWorkspaceState(
    isOpen: isOpen ?? this.isOpen,
    openTabs: openTabs ?? this.openTabs,
    activeTab: activeTab ?? this.activeTab,
    parallelTools: parallelTools ?? this.parallelTools,
    splitRatio: splitRatio ?? this.splitRatio,
    colWeights: colWeights ?? this.colWeights,
    rowWeights: rowWeights ?? this.rowWeights,
  );
}
