// nano_siata_card_header.dart — Cabecera adaptativa para ventanas y tarjetas de mapa.
// QUÉ HACE: Renderiza título, subtítulo y acciones de cabecera usando ColorScheme activo.
// POR QUÉ: Desacopla el encabezado de la superficie WebView para mantener archivos < 199 líneas.
library;

import 'package:flutter/material.dart';

/// Cabecera sobria y adaptativa para tarjetas y ventanas del visor cartográfico.
class NanoSiataCardHeader extends StatelessWidget {
  const NanoSiataCardHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.isDark,
    required this.actions,
  });

  final String title;
  final String subtitle;
  final bool isDark;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 6, 4),
      child: Row(
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.78),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (subtitle.isNotEmpty)
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant),
                  ),
              ],
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}
