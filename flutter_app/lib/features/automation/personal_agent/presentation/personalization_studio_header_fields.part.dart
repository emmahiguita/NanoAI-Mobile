part of 'personalization_studio_screen.dart';

/// PERSONALIZATION-STUDIO-HEADER-FIELDS — Campos y píldoras métricas de la cabecera EMMA.
/// - QUÉ HACE: Extrae `_buildScopeField`, `_metricPill` y acciones en retrato.
/// - CÓMO FUNCIONA: Usa `NanoTextColors.forText` y `colors.onSurfaceVariant` para contraste AA.
extension _PersonalizationStudioHeaderFields on _PersonalizationStudioHeader {
  Widget _buildMetricsRow(BuildContext context, {required bool compact}) {
    final c = NanoThemeExtension.of(context).colors;
    final children = [
      _metricPill(
        context,
        'FRASES',
        '${summary['examples'] ?? 0}',
        Icons.forum_rounded,
        NanoTextColors.forText(const Color(0xFF00E676), c),
      ),
      if (compact) const SizedBox(width: 8),
      _metricPill(
        context,
        'CONTACTOS',
        '${summary['contacts'] ?? 0}',
        Icons.people_alt_rounded,
        NanoTextColors.forText(const Color(0xFF00D2FF), c),
      ),
      if (compact) const SizedBox(width: 8),
      _metricPill(
        context,
        'MEMORIAS',
        '${summary['memories'] ?? 0}',
        Icons.psychology_rounded,
        NanoTextColors.forText(const Color(0xFFFFD54F), c),
      ),
      if (compact) const SizedBox(width: 8),
      _metricPill(
        context,
        'PLANTILLAS',
        '${summary['templates'] ?? 0}',
        Icons.view_quilt_rounded,
        NanoTextColors.forText(const Color(0xFFCE93D8), c),
      ),
    ];
    return Row(
      mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
      mainAxisAlignment: compact
          ? MainAxisAlignment.start
          : MainAxisAlignment.spaceAround,
      children: children,
    );
  }

  Widget _buildPortraitActionButtons(BuildContext context, bool isDark, NanoColors colors) {
    final green = NanoTextColors.forText(const Color(0xFF00E676), colors);
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: !canEdit ? null : onEditStyle,
            icon: const Icon(Icons.tune_rounded, size: 13),
            label: const Text('Configurar estilo', style: TextStyle(fontSize: 10.5)),
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: isDark ? const Color(0x33FFFFFF) : colors.outline),
              padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
        ),
        const SizedBox(width: 6),
        FilledButton.icon(
          onPressed: !canEdit ? null : onOrganizeLearning,
          icon: const Icon(Icons.cleaning_services_rounded, size: 12.5),
          label: const Text('Organizar aprendizaje', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold)),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0x2B00E676),
            foregroundColor: green,
            padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 8),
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
            icon: const Icon(Icons.refresh, size: 18),
          ),
        ),
      ],
    );
  }

  Widget _buildScopeField(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final green = NanoTextColors.forText(const Color(0xFF00E676), colors);
    final effectiveValue = scopes.containsKey(scope)
        ? scope
        : (scopes.keys.firstOrNull ?? 'owner');
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.zero,
      borderSide: BorderSide(
        color: isDark ? const Color(0x22FFFFFF) : colors.outline,
        width: 0.8,
      ),
    );
    final itemStyle = TextStyle(
      fontFamily: 'Inter',
      fontSize: 10.5,
      color: colors.textPrimary,
    );

    return InputDecorator(
      decoration: InputDecoration(
        labelText: 'APLICAR PERFIL A:',
        labelStyle: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.4,
          color: green,
        ),
        filled: true,
        fillColor: isDark
            ? const Color(0x0EFFFFFF)
            : colors.surfaceVariant.withValues(alpha: 0.85),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        border: border,
        enabledBorder: border,
        focusedBorder: border,
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: effectiveValue,
          isExpanded: true,
          isDense: true,
          dropdownColor: isDark ? const Color(0xFF162036) : colors.surface,
          style: itemStyle.copyWith(fontSize: 11),
          items: [
            for (final item in scopes.values)
              DropdownMenuItem(
                value: item.id,
                child: Text(item.label, style: itemStyle, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: working
              ? null
              : (v) {
                  if (v != null) onSelectScope(v);
                },
        ),
      ),
    );
  }

  Widget _metricPill(
    BuildContext context,
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    final colors = NanoThemeExtension.of(context).colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 9.5, color: color),
            const SizedBox(width: 3),
            Text(
              value,
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: color),
            ),
          ],
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 8,
            color: colors.textSecondary,
            letterSpacing: 0.3,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
