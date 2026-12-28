// agy_control_dev_sections.part.dart — Cuenta de Google real, Multi-CLI y estado del Nano Runtime.
//
// QUÉ HACE:
// Expone el estado del bridge, inicio/cambio/cierre de cuenta Google real y el
// lanzamiento directo de `agy`, `opencode` y `codex`.
// CÓMO FUNCIONA:
// Se compila como `part` de `agy_control_sheet.dart` y despacha comandos reales
// al PTY o al registro de terminal sin simulaciones.
// POR QUÉ EXISTE:
// Permite gestionar cuentas reales de Google directamente desde el panel CLI (< 200 líneas).
part of 'agy_control_sheet.dart';

extension _AgyControlDevSections on AgyControlSheet {
  /// Estado, cuenta real de Google y ecosistema Multi-CLI conectados al bridge 127.0.0.1:7788.
  Widget _buildModelsSection(
    BuildContext context,
    ColorScheme scheme,
    bool isDark,
  ) {
    final email =
        AgyBridgeServer.instance.accountEmail ??
        AgySessionHelper.readActiveAccountEmail('');
    final hasEmail = email != null && email.isNotEmpty;
    return _buildGroup(
      title: 'CUENTA GOOGLE · NANO RUNTIME & MULTI-CLI',
      icon: CupertinoIcons.circle_grid_hex,
      scheme: scheme,
      isDark: isDark,
      children: [
        if (!hasEmail)
          AgyActionItem(
            icon: CupertinoIcons.person_badge_plus,
            title: 'Iniciar sesión con Google (agy login)',
            subtitle: 'Vincula tu cuenta real de Google con Antigravity CLI.',
            onTap: () => _run(
              context,
              () => isCliActive
                  ? onSendPtyBytes('/login\r'.codeUnits)
                  : onRunCommand('agy login'),
            ),
          )
        else
          AgyActionItem(
            icon: CupertinoIcons.arrow_2_circlepath,
            title: 'Cambiar cuenta de Google',
            subtitle: 'Activa: $email · Abre el selector oficial de cuentas.',
            onTap: () => _run(
              context,
              () => isCliActive
                  ? onSendPtyBytes('/cambiar-cuenta\r'.codeUnits)
                  : onRunCommand('agy cambiar-cuenta'),
            ),
          ),
        AgyActionItem(
          icon: CupertinoIcons.person_crop_circle_badge_checkmark,
          title: hasEmail
              ? 'Verificar cuenta Google (/cuenta)'
              : 'Estado de cuenta (/cuenta)',
          subtitle: hasEmail
              ? 'Sincronizada con ~/.gemini/antigravity-cli/antigravity-oauth-token.'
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
          title: 'Modelos y rutas Web AI (/models)',
          subtitle: 'Muestra el modelo real en Nano Runtime y cuentas @gemini / @chatgpt / @deepseek.',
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
            subtitle: 'Borra el token OAuth local del CLI y desconecta el bridge.',
            destructive: true,
            onTap: () => _run(
              context,
              () => isCliActive
                  ? onSendPtyBytes('/logout\r'.codeUnits)
                  : onRunCommand('agy logout'),
            ),
          ),
      ],
    );
  }
}
