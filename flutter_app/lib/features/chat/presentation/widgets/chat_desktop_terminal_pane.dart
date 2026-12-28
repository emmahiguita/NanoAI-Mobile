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

/// Panel de Terminal integrada para el Chat (acoplado en PC o superpuesto en móvil).
class ChatDesktopTerminalPane extends StatelessWidget {
  const ChatDesktopTerminalPane({
    super.key,
    required this.onClose,
    this.initialCommand,
    this.isOverlayPane = false,
  });

  final VoidCallback onClose;
  final String? initialCommand;
  final bool isOverlayPane;

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final borderSide = BorderSide(
      color: colors.outlineVariant.withValues(alpha: 0.24),
      width: 0.85,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isOverlayPane
            ? colors.backgroundPrimary
            : colors.surfaceVariant.withValues(alpha: 0.22),
        border: isOverlayPane
            ? Border(top: borderSide)
            : Border(left: borderSide),
      ),
      // En móvil muestra ← en la única barra superior; en PC lateral muestra X a la derecha.
      child: TerminalTabScreen(
        initialCommand: initialCommand,
        embedded: true,
        onEmbeddedBack: isOverlayPane ? onClose : null,
        embeddedTrailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Base de datos SQLite',
              visualDensity: VisualDensity.compact,
              onPressed: () => context.push('/database'),
              icon: Icon(
                CupertinoIcons.table,
                size: 15.5,
                color: colors.onSurfaceVariant,
              ),
            ),
            if (!isOverlayPane)
              IconButton(
                tooltip: 'Cerrar terminal',
                visualDensity: VisualDensity.compact,
                onPressed: onClose,
                icon: Icon(
                  CupertinoIcons.xmark,
                  size: 14.5,
                  color: colors.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
