part of 'personalization_studio_screen.dart';

/// PERSONALIZATION-STUDIO-HEADER — Cabecera adaptable del estudio EMMA.
///
/// **QUÉ HACE:**
/// Renderiza la barra superior de métricas, selector de ámbito y botones de acción
/// adaptando su disposición entre modo retrato (Column) y paisaje (Row).
///
/// **CÓMO FUNCIONA:**
/// Lee los colores semánticos del tema activo ([NanoThemeExtension]) para garantizar
/// contraste en Modo Claro y Modo Oscuro sin alterar su geometría original.
///
/// **POR QUÉ:**
/// Evita desbordamientos en apaisado y asegura lectura nítida en todos los temas (< 200 líneas).
class _PersonalizationStudioHeader extends StatelessWidget {
  final Map<String, dynamic> summary;
  final String scope;
  final Map<String, _Scope> scopes;
  final bool canEdit;
  final bool working;
  final ValueChanged<String> onSelectScope;
  final VoidCallback onEditStyle;
  final VoidCallback onOrganizeLearning;
  final VoidCallback onRefresh;

  const _PersonalizationStudioHeader({
    required this.summary,
    required this.scope,
    required this.scopes,
    required this.canEdit,
    required this.working,
    required this.onSelectScope,
    required this.onEditStyle,
    required this.onOrganizeLearning,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    final colors = NanoThemeExtension.of(context).colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final panelFill = isDark
        ? const Color(0x0EFFFFFF)
        : colors.surfaceVariant.withValues(alpha: 0.85);
    final panelBorder = isDark ? const Color(0x22FFFFFF) : colors.outline;

    if (isLandscape) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
        child: Row(
          children: [
            Expanded(flex: 3, child: _buildScopeField(context)),
            const SizedBox(width: 8),
            Expanded(
              flex: 4,
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: !canEdit ? null : onEditStyle,
                      icon: const Icon(Icons.tune_rounded, size: 12),
                      label: const Text(
                        'Estilo',
                        style: TextStyle(fontSize: 10),
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          vertical: 4,
                          horizontal: 6,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  FilledButton.icon(
                    onPressed: !canEdit ? null : onOrganizeLearning,
                    icon: const Icon(
                      Icons.cleaning_services_rounded,
                      size: 11,
                    ),
                    label: const Text(
                      'Organizar',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        vertical: 4,
                        horizontal: 6,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Semantics(
                    label: 'Actualizar',
                    child: IconButton(
                      onPressed: working ? null : onRefresh,
                      icon: const Icon(Icons.refresh, size: 16),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: panelFill,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: panelBorder, width: 0.8),
              ),
              child: _buildMetricsRow(context, compact: true),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
      child: Column(
        children: [
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: panelFill,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: panelBorder, width: 0.8),
            ),
            child: _buildMetricsRow(context, compact: false),
          ),
          _buildScopeField(context),
          const SizedBox(height: 6),
          _buildPortraitActionButtons(context, isDark, colors),
        ],
      ),
    );
  }
}
