// api_provider_settings_form.dart — Formulario desplazable Liquid Glass de proveedor de IA.
part of 'api_provider_settings_card.dart';

/// Formulario desplazable con credenciales, pruebas y activación calibradas en contraste y Liquid Glass.
extension _ApiProviderForm on _McpApiProviderSettingsCardState {
  Widget _buildSettings() {
    final visual = AutomationVisual.of(context);
    final isDark = visual.isDark;
    final config = _config;
    final isLandscape = MediaQuery.orientationOf(context) == Orientation.landscape;
    final bottomReserve = isLandscape ? kNanoBarScrollReserveLandscape : kNanoBarScrollReserve;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const AutomationBackdrop(),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                _buildHeader(context, visual),
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(16, 8, 16, bottomReserve),
                    children: [
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 600),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (_active case final active?)
                                _activeStatus(active, visual),
                              const SizedBox(height: 16),
                              _providerSelector(config, visual, isDark),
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
                                  child: Text(
                                    message,
                                    style: TextStyle(
                                      color: _failed
                                          ? const Color(0xFFEF4444)
                                          : visual.accent,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ],
                              if (config != null) ...[
                                const SizedBox(height: 24),
                                FilledButton.icon(
                                  onPressed: _busy ? null : _save,
                                  style: FilledButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(vertical: 14),
                                  ),
                                  icon: const Icon(Icons.check_rounded, size: 18),
                                  label: const Text('Guardar y activar',
                                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Barra de navegación superior integrada en el backdrop Liquid Glass.
  Widget _buildHeader(BuildContext context, AutomationVisualPalette visual) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_rounded, size: 22),
            color: visual.text,
            tooltip: 'Regresar',
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              'Proveedor del agente',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Inter',
                color: visual.text,
                fontWeight: FontWeight.w700,
                fontSize: 18,
                letterSpacing: -0.3,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Estado activo actual destacado con contraste y micro-bisel Liquid Glass.
  Widget _activeStatus(
    ApiProviderConfig active,
    AutomationVisualPalette visual,
  ) {
    final ready = active.provider == ApiProviderKind.local || active.hasApiKey;
    const errorColor = Color(0xFFEF4444);
    final indicatorColor = ready ? visual.accent : errorColor;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: visual.accent.withValues(alpha: visual.isDark ? 0.16 : 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: visual.accent.withValues(alpha: visual.isDark ? 0.35 : 0.20),
          width: 0.8,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: indicatorColor.withValues(alpha: 0.18),
              shape: BoxShape.circle,
            ),
            child: Icon(
              ready
                  ? Icons.power_settings_new_rounded
                  : Icons.info_outline_rounded,
              color: indicatorColor,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Activo en el chat · ${active.provider.label}',
                  style: TextStyle(
                    color: visual.text,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  active.provider == ApiProviderKind.local
                      ? 'Modelo del dispositivo'
                      : ready
                      ? active.model
                      : '${active.model} · Falta clave guardada',
                  style: TextStyle(color: visual.textMuted, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
