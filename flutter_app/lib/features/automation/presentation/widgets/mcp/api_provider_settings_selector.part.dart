// api_provider_settings_selector.part.dart — Selector y tarjeta local de proveedor de IA.
part of 'api_provider_settings_card.dart';

/// Extension con el selector de proveedor y tarjeta informativa local.
extension _ApiProviderSelectorPart on _McpApiProviderSettingsCardState {
  /// Selector de proveedor con etiqueta superior y contenedor traslúcido.
  Widget _providerSelector(
    ApiProviderConfig? config,
    AutomationVisualPalette visual,
    bool isDark,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Proveedor',
          style: TextStyle(
            color: visual.text,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          decoration: BoxDecoration(
            color: isDark ? Colors.white.withValues(alpha: 0.06) : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : Colors.black.withValues(alpha: 0.10),
              width: 0.6,
            ),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<ApiProviderKind>(
              value: config?.provider,
              isExpanded: true,
              dropdownColor: isDark ? const Color(0xFF1E232B) : Colors.white,
              icon: Icon(
                Icons.keyboard_arrow_down_rounded,
                color: visual.textMuted,
              ),
              style: TextStyle(
                color: visual.text,
                fontSize: 14.5,
                fontWeight: FontWeight.w500,
              ),
              items: [
                for (final provider in ApiProviderKind.values)
                  DropdownMenuItem(
                    value: provider,
                    child: Text(
                      provider.label,
                      style: TextStyle(color: visual.text),
                    ),
                  ),
              ],
              onChanged: _busy ? null : _selectProvider,
            ),
          ),
        ),
      ],
    );
  }

  /// Tarjeta informativa cuando el proveedor seleccionado es Local On-device.
  Widget _localStatusCard(AutomationVisualPalette visual) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: visual.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: visual.line, width: 0.5),
      ),
      child: Row(
        children: [
          Icon(Icons.memory_rounded, color: visual.accent, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'El chat usa el motor y modelos instalados en tu dispositivo.',
              style: TextStyle(color: visual.text, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}
