import 'package:flutter/material.dart';

/// Centro de control profesional en español para gestionar Antigravity CLI (`agy`).
/// Permite ajustar el tamaño de vista (también disponible pellizcando con dos dedos),
/// cambiar de modelo de IA, iniciar o continuar conversaciones y administrar
/// cuentas de Google (iniciar sesión, cambiar de cuenta o cerrar sesión).
class AgyControlSheet extends StatelessWidget {
  final bool hasActiveSession;
  final double currentFontSize;
  final ValueChanged<double> onChangeFontSize;
  final ValueChanged<String> onRunCommand;
  final ValueChanged<List<int>> onSendPtyBytes;

  const AgyControlSheet({
    super.key,
    required this.hasActiveSession,
    required this.currentFontSize,
    required this.onChangeFontSize,
    required this.onRunCommand,
    required this.onSendPtyBytes,
  });

  static Future<void> show(
    BuildContext context, {
    required bool hasActiveSession,
    required double currentFontSize,
    required ValueChanged<double> onChangeFontSize,
    required ValueChanged<String> onRunCommand,
    required ValueChanged<List<int>> onSendPtyBytes,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => AgyControlSheet(
        hasActiveSession: hasActiveSession,
        currentFontSize: currentFontSize,
        onChangeFontSize: onChangeFontSize,
        onRunCommand: onRunCommand,
        onSendPtyBytes: onSendPtyBytes,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.smart_toy_rounded, color: scheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Centro de Control Antigravity CLI',
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    hasActiveSession ? 'Sesión activa' : 'Sin sesión',
                    style: textTheme.labelSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Pellizca con dos dedos sobre la consola para reducir o ampliar la vista.',
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final (label, size) in const [
                  ('Vista amplia (8.5sp)', 8.5),
                  ('Estándar (11.5sp)', 11.5),
                  ('Texto grande (14sp)', 14.0),
                ])
                  ActionChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(label),
                    onPressed: () => _run(context, () => onChangeFontSize(size)),
                  ),
              ],
            ),
            const Divider(height: 16),
            _item(
              context,
              Icons.play_circle_fill_rounded,
              'Iniciar Antigravity en Español',
              'Abre el agente interactivo configurado en español.',
              () => onRunCommand('agy'),
            ),
            _item(
              context,
              Icons.history_rounded,
              'Continuar última conversación',
              'Retoma el último hilo guardado (agy --continue).',
              () => onRunCommand('agy -c'),
            ),
            _item(
              context,
              Icons.check_circle_outline_rounded,
              'Aceptar bienvenida / Continuar',
              'Avanza en la pantalla de términos o botón [Done].',
              () => onSendPtyBytes(const [27, 91, 66, 27, 91, 67, 13]),
            ),
            _item(
              context,
              Icons.add_comment_outlined,
              'Nueva conversación limpia (/clear)',
              'Reinicia el contexto actual sin cerrar la sesión.',
              () => onSendPtyBytes('/clear\r'.codeUnits),
            ),
            _item(
              context,
              Icons.tune_rounded,
              'Cambiar modelo de IA (/model)',
              'Elige entre Gemini 3.8 Flash, Claude 4.6 o GPT-OSS.',
              () => onSendPtyBytes('/model\r'.codeUnits),
            ),
            const Divider(height: 16),
            _item(
              context,
              Icons.login_rounded,
              'Iniciar sesión con Google (/login)',
              'Abre el selector OAuth dentro del agente activo.',
              () => onSendPtyBytes('/login\r'.codeUnits),
            ),
            _item(
              context,
              Icons.switch_account_rounded,
              'Cambiar a otra cuenta de Google',
              'Cierra la cuenta actual e inicia sesión con otra.',
              () => onRunCommand('agy cambiar-cuenta'),
            ),
            _item(
              context,
              Icons.logout_rounded,
              'Cerrar sesión actual (/logout)',
              'Elimina las credenciales guardadas en el dispositivo.',
              () => onRunCommand('agy cerrar-sesion'),
              destructive: true,
            ),
          ],
        ),
      ),
    );
  }

  Widget _item(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
    VoidCallback action, {
    bool destructive = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final color = destructive ? scheme.error : scheme.onSurface;
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: Icon(icon, color: destructive ? scheme.error : scheme.primary),
      title: Text(
        title,
        style: TextStyle(color: color, fontWeight: FontWeight.w600),
      ),
      subtitle: Text(subtitle),
      onTap: () => _run(context, action),
    );
  }

  void _run(BuildContext context, VoidCallback action) {
    Navigator.pop(context);
    action();
  }
}
