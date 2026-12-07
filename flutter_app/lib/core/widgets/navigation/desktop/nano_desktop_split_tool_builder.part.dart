// QUÉ HACE: Construye destinos reales del workspace y evita duplicar la vista principal.
// CÓMO FUNCIONA: Usa la ruta activa para sustituir una segunda instancia por un aviso útil.
// POR QUÉ: Conserva el estado global y evita dos copias de vistas con sesiones compartidas.
part of 'nano_desktop_split_workspace.dart';

/// Crea una única instancia visible de cada herramienta con estado o sesión compartidos.
Widget _buildWorkspaceTool(
  BuildContext context,
  DesktopWorkspaceTool tool,
  DesktopWorkspaceTool? primaryTool,
) {
  if (primaryTool == tool) return _buildPrimaryToolNotice(context, tool);
  return switch (tool) {
    DesktopWorkspaceTool.dashboard => const DashboardScreen(),
    DesktopWorkspaceTool.chat => const ChatScreen(),
    DesktopWorkspaceTool.models => const ModelsScreen(),
    DesktopWorkspaceTool.terminal => const TerminalTabScreen(embedded: true),
    DesktopWorkspaceTool.whatsapp => const WhatsAppWebScreen(),
    DesktopWorkspaceTool.browser => const BrowserScreen(),
    DesktopWorkspaceTool.database => const DatabaseStudioScreen(),
    DesktopWorkspaceTool.skills => const McpSkillsHubScreen(),
    DesktopWorkspaceTool.documents => const DocumentStudioScreen(),
    DesktopWorkspaceTool.business => const NanoBusinessScreen(),
    DesktopWorkspaceTool.settings => const SettingsScreen(),
  };
}

/// Explica por qué la herramienta principal no se duplica en el panel lateral.
Widget _buildPrimaryToolNotice(
  BuildContext context,
  DesktopWorkspaceTool tool,
) {
  final colors = NanoThemeExtension.of(context).colors;
  return Center(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(tool.icon, size: 24, color: colors.accent),
          const SizedBox(height: 10),
          Text(
            'Esta herramienta ya está abierta en el panel principal.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: colors.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Usa esa vista para conservar su sesión y estado.',
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
          ),
        ],
      ),
    ),
  );
}
