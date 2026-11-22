// agy_control_dev_sections.part.dart — Cuenta de Google, Multi-CLI y estado real del Nano Runtime.
//
// QUÉ HACE:
// Expone el estado del bridge, la cuenta de Google vinculada y el lanzamiento
// directo de `agy`, `opencode` y `codex`.
part of 'agy_control_sheet.dart';

extension _AgyControlDevSections on AgyControlSheet {
  /// Estado, cuenta de Google y ecosistema Multi-CLI conectados al bridge 127.0.0.1:7788.
  Widget _buildModelsSection(
    BuildContext context,
    ColorScheme scheme,
    bool isDark,
  ) {
    final email = AgySessionHelper.readActiveAccountEmail('');
    final hasEmail = email != null && email.isNotEmpty;
    return _buildGroup(
      title: 'CUENTA GOOGLE · NANO RUNTIME & MULTI-CLI',
      icon: CupertinoIcons.circle_grid_hex,
      scheme: scheme,
      isDark: isDark,
      children: [
        AgyActionItem(
          icon: CupertinoIcons.person_crop_circle_badge_checkmark,
          title: hasEmail
              ? 'Cuenta Google: $email (/cuenta)'
              : 'Verificar cuenta Google (/cuenta)',
          subtitle: hasEmail
              ? 'Sesión sincronizada con ~/.gemini/antigravity-cli/antigravity-oauth-token.'
              : 'Consulta el estado de autenticación de Google en el CLI.',
          onTap: () => _run(
            context,
            () => isCliActive
                ? onSendPtyBytes('/cuenta\r'.codeUnits)
                : onRunCommand('agy cuenta'),
          ),
        ),
        AgyActionItem(
          icon: CupertinoIcons.check_mark_circled,
          title: 'Verificar conexión real (/status)',
          subtitle: 'Comprueba el bridge 127.0.0.1:7788, la cuenta y el motor activo.',
          onTap: () => _run(
            context,
            () => isCliActive
                ? onSendPtyBytes('/status\r'.codeUnits)
                : onRunCommand('agy status'),
          ),
        ),
        AgyActionItem(
          icon: CupertinoIcons.circle_grid_hex,
          title: 'Modelos disponibles (/models)',
          subtitle: 'Lista el modelo neuronal en RAM y el asistente agéntico.',
          onTap: () => _run(
            context,
            () => isCliActive
                ? onSendPtyBytes('/models\r'.codeUnits)
                : onRunCommand('agy models'),
          ),
        ),
        AgyActionItem(
          icon: CupertinoIcons.chevron_left_slash_chevron_right,
          title: 'Abrir Open Code CLI (opencode)',
          subtitle: 'Agente open-source conectado al bridge Nano en español.',
          onTap: () => _run(context, () => onRunCommand('opencode')),
        ),
        AgyActionItem(
          icon: CupertinoIcons.command,
          title: 'Abrir Codex CLI (codex)',
          subtitle: 'Asistente de código en español sobre el motor activo.',
          onTap: () => _run(context, () => onRunCommand('codex')),
        ),
        if (hasEmail)
          AgyActionItem(
            icon: CupertinoIcons.square_arrow_right,
            title: 'Limpiar sesión CLI (agy logout)',
            subtitle: 'Borra el token OAuth local del CLI para cambiar de correo.',
            destructive: true,
            onTap: () => _run(context, () => onRunCommand('agy logout')),
          ),
      ],
    );
  }
}
