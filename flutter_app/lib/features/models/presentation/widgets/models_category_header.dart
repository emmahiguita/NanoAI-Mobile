// models_category_header.dart — Barra de cabecera para subpantalla de categoría funcional.
// QUÉ HACE: Muestra el título de la categoría seleccionada, recuento de modelos y botón de retorno.
// CÓMO FUNCIONA: Fila estilizada con botón hacia 'Todos' y chip informativo de modelos disponibles.
// POR QUÉ: Permite navegación jerárquica limpia sin duplicar catálogos en Explorar (< 100 líneas).
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../../core/theme/design_tokens.dart';

/// Cabecera visual cuando el usuario navega dentro de una categoría funcional específica.
class ModelsCategoryHeader extends StatelessWidget {
  /// Título de la categoría activa (ej. 'Multimodales', 'AI Chat').
  final String title;

  /// Cantidad total de modelos presentes bajo esta función.
  final int count;

  /// Callback invocado para regresar al catálogo principal de Explorar.
  final VoidCallback onBack;

  const ModelsCategoryHeader({
    super.key,
    required this.title,
    required this.count,
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    final dividerThickness = 1.0 / (pixelRatio > 0 ? pixelRatio : 1.0);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Row(
            children: [
              InkWell(
                onTap: onBack,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        CupertinoIcons.chevron_left,
                        size: 14,
                        color: colors.onSurface,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Explorar',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 1,
                height: 16,
                color: colors.outlineVariant.withValues(alpha: 0.35),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurface,
                  ),
                ),
              ),
              Text(
                '$count ${count == 1 ? 'modelo' : 'modelos'}',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        Divider(
          height: dividerThickness,
          thickness: dividerThickness,
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.06),
        ),
      ],
    );
  }
}
