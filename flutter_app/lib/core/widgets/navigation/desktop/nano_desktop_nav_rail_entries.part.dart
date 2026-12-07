// nano_desktop_nav_rail_entries.part.dart — Catálogo real de accesos de la barra PC (< 130 líneas).
//
// QUÉ HACE:
// Construye las entradas reales de navegación principal y herramientas de escritorio
// (Inicio, Chat, Modelos, Navegador Web, Terminal, WhatsApp Web, Panel Dual, Datos,
// MCP y Skills, Documentos, Negocio y Ajustes) conectadas a rutas reales de GoRouter.
//
// POR QUÉ EXISTE:
// Separa la definición de accesos del layout visual del rail para mantener SRP (< 199 líneas).
part of 'nano_desktop_nav_rail.dart';

class _DesktopRailEntry {
  const _DesktopRailEntry({
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.selected,
    required this.onTap,
    this.workspaceTool,
    this.shortcut,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
  final bool selected;
  final VoidCallback onTap;
  final DesktopWorkspaceTool? workspaceTool;
  final String? shortcut;
}

/// Construye los accesos principales de la barra lateral de escritorio.
List<_DesktopRailEntry> _buildPrimaryDesktopEntries({
  required NanoDestination? selected,
  required String location,
  required ValueChanged<int> onSelectDestination,
  required GoRouter router,
}) => <_DesktopRailEntry>[
  _DesktopRailEntry(
    label: 'Inicio',
    icon: CupertinoIcons.house,
    activeIcon: CupertinoIcons.house_fill,
    selected:
        selected == NanoDestination.automation &&
        !location.startsWith('/browser'),
    shortcut: 'Ctrl+1',
    workspaceTool: DesktopWorkspaceTool.dashboard,
    onTap: () => onSelectDestination(NanoDestination.automation.index),
  ),
  _DesktopRailEntry(
    label: 'Chat IA',
    icon: CupertinoIcons.chat_bubble_2,
    activeIcon: CupertinoIcons.chat_bubble_2_fill,
    selected: location.startsWith('/chat'),
    workspaceTool: DesktopWorkspaceTool.chat,
    shortcut: 'Ctrl+2',
    onTap: () => router.go('/chat'),
  ),
  _DesktopRailEntry(
    label: 'Modelos',
    icon: CupertinoIcons.cube_box,
    activeIcon: CupertinoIcons.cube_box_fill,
    selected: selected == NanoDestination.models,
    workspaceTool: DesktopWorkspaceTool.models,
    shortcut: 'Ctrl+3',
    onTap: () => onSelectDestination(NanoDestination.models.index),
  ),
  _DesktopRailEntry(
    label: 'Navegador Web',
    icon: CupertinoIcons.globe,
    activeIcon: CupertinoIcons.globe,
    selected: location.startsWith('/browser'),
    workspaceTool: DesktopWorkspaceTool.browser,
    shortcut: 'Ctrl+5',
    onTap: () => router.go('/browser'),
  ),
  _DesktopRailEntry(
    label: 'Terminal',
    icon: CupertinoIcons.chevron_left_slash_chevron_right,
    activeIcon: CupertinoIcons.chevron_left_slash_chevron_right,
    selected:
        selected == NanoDestination.terminal &&
        !location.startsWith('/database'),
    workspaceTool: DesktopWorkspaceTool.terminal,
    shortcut: 'Ctrl+6',
    onTap: () => onSelectDestination(NanoDestination.terminal.index),
  ),
];

/// Construye las herramientas reales de escritorio (WhatsApp Web, Panel Dual, Datos, etc.).
List<_DesktopRailEntry> _buildToolDesktopEntries({
  required WidgetRef ref,
  required String location,
  required bool splitOpen,
  required GoRouter router,
}) => <_DesktopRailEntry>[
  _DesktopRailEntry(
    label: 'WhatsApp Web',
    icon: CupertinoIcons.chat_bubble_text,
    activeIcon: CupertinoIcons.chat_bubble_text_fill,
    selected: location.startsWith('/whatsapp-web'),
    workspaceTool: DesktopWorkspaceTool.whatsapp,
    onTap: () => router.go('/whatsapp-web'),
  ),
  _DesktopRailEntry(
    label: 'Panel Dual',
    icon: CupertinoIcons.square_split_2x1,
    activeIcon: CupertinoIcons.square_split_2x1_fill,
    selected: splitOpen,
    shortcut: 'Ctrl+\\',
    onTap: () => ref.read(nanoDesktopWorkspaceProvider.notifier).togglePane(),
  ),
  _DesktopRailEntry(
    label: 'Datos',
    icon: CupertinoIcons.table,
    activeIcon: CupertinoIcons.table_fill,
    selected: location.startsWith('/database'),
    workspaceTool: DesktopWorkspaceTool.database,
    onTap: () => router.go('/database'),
  ),
  _DesktopRailEntry(
    label: 'MCP y Skills',
    icon: CupertinoIcons.sparkles,
    activeIcon: CupertinoIcons.sparkles,
    selected: location.startsWith('/automation/skills-mcp'),
    workspaceTool: DesktopWorkspaceTool.skills,
    onTap: () => router.go('/automation/skills-mcp'),
  ),
  _DesktopRailEntry(
    label: 'Documentos',
    icon: CupertinoIcons.doc_text,
    activeIcon: CupertinoIcons.doc_text_fill,
    selected: location.startsWith('/document-studio'),
    workspaceTool: DesktopWorkspaceTool.documents,
    onTap: () => router.go('/document-studio'),
  ),
  _DesktopRailEntry(
    label: 'Negocio',
    icon: CupertinoIcons.briefcase,
    activeIcon: CupertinoIcons.briefcase_fill,
    selected: location.startsWith('/business'),
    workspaceTool: DesktopWorkspaceTool.business,
    onTap: () => router.go('/business'),
  ),
];
