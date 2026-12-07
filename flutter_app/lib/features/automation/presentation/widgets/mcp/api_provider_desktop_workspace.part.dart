// api_provider_desktop_workspace.part.dart — Estudio maestro-detalle PC para conectar APIs y claves (< 195 líneas).
part of 'api_provider_settings_card.dart';

extension _ApiProviderDesktopWorkspace on _McpApiProviderSettingsCardState {
  /// Secciones compartidas de detalle, feedback y guardado para móvil y PC.
  List<Widget> _detailSections(
    ApiProviderConfig? config,
    AutomationVisualPalette visual,
    bool isDark,
  ) => [
    if (config != null) ...[
      const SizedBox(height: 16),
      if (config.provider == ApiProviderKind.local)
        _localStatusCard(visual)
      else
        ..._remoteFields(config, visual, isDark),
    ],
    if (_busy) ...[
      const SizedBox(height: 16),
      const LinearProgressIndicator(),
    ],
    if (_feedback case final message?) ...[
      const SizedBox(height: 12),
      Semantics(
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: (_failed ? const Color(0xFFEF4444) : visual.accent)
                .withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            message,
            style: TextStyle(
              color: _failed ? const Color(0xFFEF4444) : visual.accent,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ),
      ),
    ],
    if (config != null) ...[
      const SizedBox(height: 20),
      FilledButton.icon(
        onPressed: _busy ? null : _save,
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
        ),
        icon: const Icon(Icons.check_rounded, size: 18),
        label: const Text(
          'Guardar y activar',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
    ],
  ];

  /// Layout maestro-detalle PC con barra lateral de proveedores y formulario animado.
  Widget _buildDesktopWorkspace(
    BuildContext context,
    ApiProviderConfig? config,
    AutomationVisualPalette visual,
    bool isDark,
  ) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1040),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 292,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_active case final active?) ...[
                      _activeStatus(active, visual),
                      const SizedBox(height: 14),
                    ],
                    Text(
                      'PROVEEDORES Y MOTORES',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                        color: visual.textMuted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.only(right: 6),
                        children: [
                          for (final kind in ApiProviderKind.values)
                            _DesktopProviderRailTile(
                              kind: kind,
                              selected: config?.provider == kind,
                              activeInChat: _active?.provider == kind,
                              visual: visual,
                              isDark: isDark,
                              onTap: _busy ? null : () => _selectProvider(kind),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: VerticalDivider(width: 1, color: visual.line),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: reduced
                      ? Duration.zero
                      : NanoMotionDurations.standard,
                  switchInCurve: NanoMotionCurves.emphasized,
                  child: ListView(
                    key: ValueKey(config?.provider),
                    padding: const EdgeInsets.fromLTRB(4, 4, 8, 24),
                    children: [
                      if (config != null)
                        _buildProviderHeroBanner(config, visual),
                      ..._detailSections(config, visual, isDark),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
