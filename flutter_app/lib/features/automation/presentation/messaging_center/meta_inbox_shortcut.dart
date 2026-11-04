// meta_inbox_shortcut.dart
//
// QUÉ HACE:
// Chip Material 3 compacto para acceder a la gestión de líneas Meta Cloud.
//
// PARA QUÉ SIRVE:
// Reemplaza la tarjeta alta de ListTile por un ActionChip compacto M3 para
// optimizar el espacio vertical del hub de mensajería sin perder funcionalidad.
//
// CÓMO FUNCIONA:
// - Despliega un ActionChip con icono de nube, etiqueta "Meta Cloud" e indicador de navegación.
// - Al pulsar, abre la pantalla canónica MetaBusinessLinesScreen.
// - Incorpora tooltip explicativo accesible.
//
// DEPENDENCIAS:
// - MetaBusinessLinesScreen para la gestión de líneas empresariales de WhatsApp.

import 'package:flutter/material.dart';
import '../business/meta_business_lines_screen.dart';

/// Chip compacto Material 3 para la navegación a las líneas oficiales de Meta Cloud.
class MetaInboxShortcut extends StatelessWidget {
  const MetaInboxShortcut({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ActionChip(
      avatar: Icon(
        Icons.cloud_outlined,
        size: 15,
        color: colors.primary,
      ),
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Meta Cloud',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 3),
          Icon(
            Icons.chevron_right_rounded,
            size: 14,
            color: colors.onSurfaceVariant.withValues(alpha: 0.7),
          ),
        ],
      ),
      tooltip: 'Gestionar líneas y conexión oficial de WhatsApp en Meta Cloud',
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      side: BorderSide(
        color: isDark ? Colors.white12 : const Color(0xFFCBD5E1),
      ),
      backgroundColor: isDark
          ? Colors.white.withValues(alpha: 0.04)
          : Colors.white.withValues(alpha: 0.6),
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const MetaBusinessLinesScreen(),
        ),
      ),
    );
  }
}
