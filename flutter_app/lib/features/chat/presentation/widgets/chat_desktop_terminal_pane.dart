// chat_desktop_terminal_pane.dart — Panel de Terminal integrada acoplable junto al Chat en escritorio PC (< 195 líneas).
// QUÉ HACE: Unifica Chat y Terminal en un solo espacio de trabajo PC sin pantallas vacías ni saltos de ruta.
// CÓMO FUNCIONA: Monta TerminalTabScreen con una cabecera compacta y accesos rápidos a Base de datos y cierre.
// POR QUÉ EXISTE: Elimina la separación artificial entre Chat y Terminal en pantallas anchas (>= 960 px).
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/features/terminal/presentation/screens/terminal_screen.dart';

/// Panel lateral de Terminal integrada para el espacio unificado Chat + Terminal en PC.
class ChatDesktopTerminalPane extends StatelessWidget {
  const ChatDesktopTerminalPane({
    super.key,
    required this.onClose,
    this.initialCommand,
  });

  final VoidCallback onClose;
  final String? initialCommand;

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceVariant.withValues(alpha: 0.22),
        border: Border(
          left: BorderSide(
            color: colors.outlineVariant.withValues(alpha: 0.24),
            width: 0.85,
          ),
        ),
      ),
      // Unifica la cabecera del panel en la barra de pestañas de TerminalTabScreen
      // para evitar dos barras apiladas y eliminar la flecha de retorno redundante.
      child: TerminalTabScreen(
        initialCommand: initialCommand,
        embedded: true,
        embeddedTrailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Base de datos SQLite',
              visualDensity: VisualDensity.compact,
              onPressed: () => context.push('/database'),
              icon: Icon(
                CupertinoIcons.table,
                size: 16,
                color: colors.onSurfaceVariant,
              ),
            ),
            IconButton(
              tooltip: 'Cerrar terminal',
              visualDensity: VisualDensity.compact,
              onPressed: onClose,
              icon: Icon(
                CupertinoIcons.xmark,
                size: 15,
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
