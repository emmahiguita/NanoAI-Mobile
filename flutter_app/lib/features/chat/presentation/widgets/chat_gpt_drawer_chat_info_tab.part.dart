// chat_gpt_drawer_chat_info_tab.part.dart — Espacio dedicado a info y ajustes del módulo Chat.
// QUÉ HACE: Renderiza dentro del drawer unificado una sección separada con el estado en vivo
//           del módulo Chat (modelo, motor, mensajes, voz) y sus configuraciones/herramientas.
// CÓMO FUNCIONA: Observa providers reales (`settingsProvider`, `ChatState`) y delega acciones al
//                propio `ChatScreen` o rutas de Modelos/API sin duplicar estado ni lógica.
// POR QUÉ EXISTE: Separa conversaciones, configuración del Chat y navegación Nano (< 170 líneas).
part of 'chat_gpt_drawer.dart';

extension _ChatGptDrawerInfoTab on _ChatGptDrawerState {
  /// Separador limpio alineado a las filas del menú Nano.
  Widget _sectionDivider(ColorScheme scheme) => Divider(
    height: 1,
    indent: NanoDrawerLayout.indicatorInset + NanoDrawerLayout.rowInset,
    endIndent: NanoDrawerLayout.indicatorInset + NanoDrawerLayout.rowInset,
    color: scheme.onSurface.withValues(alpha: 0.08),
  );

  /// Fila de acordeón limpia para abrir o cerrar cada bloque del Chat sin recuadros pesados.
  Widget _accordionRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool expanded,
    required VoidCallback onTap,
    required ColorScheme scheme,
    Widget? trailingExtra,
  }) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(
        NanoDrawerLayout.indicatorInset + NanoDrawerLayout.rowInset,
        10,
        NanoDrawerLayout.indicatorInset + 6,
        10,
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: scheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (trailingExtra != null) ...[
            trailingExtra,
            const SizedBox(width: 4),
          ],
          Icon(
            expanded ? CupertinoIcons.chevron_up : CupertinoIcons.chevron_down,
            size: 15,
            color: scheme.onSurfaceVariant,
          ),
        ],
      ),
    ),
  );

  /// Bloque vertical desplegable con estado en vivo del módulo Chat y switch TTS.
  Widget _buildModuleInfoSection(
    ColorScheme scheme,
    ChatState state,
    ApiProviderKind? initialProvider,
    String engineLabel,
  ) {
    final voiceEnabled = ref.watch(
      settingsProvider.select((s) => s.voiceEnabled),
    );
    final hasCloud =
        initialProvider != null && initialProvider != ApiProviderKind.local;
    final motorTxt = hasCloud
        ? 'API externa'
        : (state.engineOnline ? 'En línea' : 'Local');
    final sessionTxt = state.attachments.isEmpty
        ? '${state.messages.length} msg'
        : '${state.messages.length} msg · ${state.attachments.length} adj.';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _accordionRow(
          icon: CupertinoIcons.sparkles,
          title: 'Estado del Chat',
          subtitle: '$engineLabel · $motorTxt · $sessionTxt',
          expanded: _infoExpanded,
          onTap: () => setState(() => _infoExpanded = !_infoExpanded),
          scheme: scheme,
        ),
        if (_infoExpanded)
          Padding(
            padding: const EdgeInsets.fromLTRB(44, 0, 16, 10),
            child: Column(
              children: [
                _infoRow('Modelo', engineLabel, scheme),
                _infoRow('Motor', motorTxt, scheme),
                _infoRow('Sesión', sessionTxt, scheme),
                _infoRow(
                  'Audio TTS',
                  voiceEnabled ? 'Activado' : 'Silenciado',
                  scheme,
                  last: true,
                ),
                const SizedBox(height: 4),
                SwitchListTile.adaptive(
                  dense: true,
                  visualDensity: const VisualDensity(vertical: -2),
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Lectura por voz (TTS)',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
                  ),
                  value: voiceEnabled,
                  onChanged: (next) =>
                      ref.read(settingsProvider.notifier).setVoiceEnabled(next),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _infoRow(
    String label,
    String value,
    ColorScheme scheme, {
    bool last = false,
  }) => Padding(
    padding: EdgeInsets.only(bottom: last ? 0 : 6),
    child: Row(
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: scheme.onSurface,
            ),
          ),
        ),
      ],
    ),
  );
}
