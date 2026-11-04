// messaging_connection_controls.dart
//
// QUÉ HACE:
// Contenedor compacto de conexiones secundarias (WhatsApp Web y Meta Cloud)
// implementado con chips Material 3 y divisor visual semántico.
//
// PARA QUÉ SIRVE:
// Reemplaza el ExpansionTile y las tarjetas altas que desplazaban los chats
// hacia abajo, ofreciendo una presentación limpia y de mínima altura.
//
// CÓMO FUNCIONA:
// - Incorpora un Divider sutil Material 3 para delimitar filtros de conexiones.
// - Alinea los chips con los filtros y permite que pasen a otra fila.
//
// DEPENDENCIAS:
// - WhatsAppWebFeedSwitch (InputChip interactivo).
// - MetaInboxShortcut (ActionChip para gestión de líneas Cloud).

import 'package:flutter/material.dart';
import 'meta_inbox_shortcut.dart';
import 'whatsapp_web_feed_switch.dart';

/// Contenedor de conexiones externas con divisor y chips compactos Material 3.
class MessagingConnectionControls extends StatelessWidget {
  const MessagingConnectionControls({super.key});

  /// Separa las conexiones con un divisor compacto y alinea sus accesos al inicio.
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dividerColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.08);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Divider(height: 1, thickness: 0.8, color: dividerColor),
        ),
        const Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [WhatsAppWebFeedSwitch(), MetaInboxShortcut()],
        ),
      ],
    );
  }
}
