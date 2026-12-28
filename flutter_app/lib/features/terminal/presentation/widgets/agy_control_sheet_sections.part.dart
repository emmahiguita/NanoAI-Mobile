// agy_control_sheet_sections.part.dart — Estado del PTY, cuenta Google, zoom y controles CLI.
// QUÉ HACE: Renderiza estado vivo del PTY/cuenta, escala tipográfica (8.5sp, 11.5sp, 14sp) y acciones de `agy`.
part of 'agy_control_sheet.dart';

extension _AgyControlSections on AgyControlSheet {
  /// Estado del proceso PTY, cuenta de Google y selector de escala tipográfica.
  Widget _buildStatusAndZoomCard(
    BuildContext context,
    ColorScheme scheme,
    bool isDark,
  ) {
    final statusColor = isCliActive
        ? const Color(0xFF10B981)
        : const Color(0xFFD97706);
    final selectedFg = NanoPaletteBrightness.foreground(scheme.primary);
    final email =
        AgyBridgeServer.instance.accountEmail ??
        AgySessionHelper.readActiveAccountEmail('');
    final hasEmail = email != null && email.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: statusColor,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isCliActive
                      ? 'PTY activo · ${AgyBridgeServer.instance.activeModel}'
                      : 'Listo para iniciar · ${AgyBridgeServer.instance.activeModel}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: statusColor,
                  ),
                ),
              ),
              Text(
                '${currentFontSize.toStringAsFixed(1)}sp',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
          child: Text(
            hasEmail
                ? 'Cuenta Google vinculada: $email'
                : 'Sin cuenta de Google activa (inicia en Perfil o Navegador)',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: hasEmail ? scheme.primary : scheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final (label, size) in const [
              ('8.5sp\nAmplio', 8.5),
              ('11.5sp\nEstándar', 11.5),
              ('14sp\nGrande', 14.0),
            ])
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => _run(context, () => onChangeFontSize(size)),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      decoration: BoxDecoration(
                        color: (currentFontSize - size).abs() < 0.2
                            ? scheme.primary
                            : scheme.surfaceContainerHighest.withValues(
                                alpha: isDark ? 0.45 : 0.65,
                              ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 11,
                          height: 1.25,
                          fontWeight: (currentFontSize - size).abs() < 0.2
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: (currentFontSize - size).abs() < 0.2
                              ? selectedFg
                              : scheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Divider(
          height: 1,
          color: scheme.outlineVariant.withValues(alpha: isDark ? 0.18 : 0.25),
        ),
      ],
    );
  }

  /// Opciones de ejecución rápida y control de ciclo de vida de Antigravity CLI.
  Widget _buildAgentControlSection(
    BuildContext context,
    ColorScheme scheme,
    bool isDark,
  ) {
    return _buildGroup(
      title: 'ANTIGRAVITY CLI',
      icon: CupertinoIcons.sparkles,
      scheme: scheme,
      isDark: isDark,
      children: [
        AgyActionItem(
          icon: CupertinoIcons.play_circle,
          title: isCliActive
              ? 'Volver al CLI activo'
              : 'Iniciar Antigravity CLI',
          subtitle: isCliActive
              ? 'Enfoca la sesión existente; no crea procesos duplicados.'
              : 'Abre un PTY real conectado al Nano Runtime.',
          onTap: () => _run(context, () => onRunCommand('agy')),
        ),
        AgyActionItem(
          icon: CupertinoIcons.question_circle,
          title: 'Comandos disponibles (/help)',
          subtitle: 'Muestra únicamente las funciones implementadas.',
          onTap: () => _run(
            context,
            () => isCliActive
                ? onSendPtyBytes('/help\r'.codeUnits)
                : onRunCommand('agy --help'),
          ),
        ),
        AgyActionItem(
          icon: CupertinoIcons.doc_text_search,
          title: 'Generar plan técnico (/plan)',
          subtitle: 'Desglosa una arquitectura o tarea paso a paso en español.',
          onTap: () => _run(
            context,
            () => isCliActive
                ? onSendPtyBytes('/plan\r'.codeUnits)
                : onRunCommand('agy -p "/plan Nano Mobile"'),
          ),
        ),
        AgyActionItem(
          icon: CupertinoIcons.trash,
          title: 'Limpiar vista del terminal (/clear)',
          subtitle: 'Limpia la pantalla sin simular memoria o historial.',
          onTap: () => _run(
            context,
            () => isCliActive
                ? onSendPtyBytes('/clear\r'.codeUnits)
                : onRunCommand('clear'),
          ),
        ),
      ],
    );
  }
}
