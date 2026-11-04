// models_category_header.dart — Barra de cabecera para subpantalla de categoría funcional.
// QUÉ HACE: Muestra el título de la categoría seleccionada, recuento de modelos y botón de retorno.
// CÓMO FUNCIONA: Fila estilizada con botón hacia 'Todos' y chip informativo de modelos disponibles.
// POR QUÉ: Permite navegación jerárquica limpia sin duplicar catálogos en Explorar (< 100 líneas).
library;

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

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: colors.outlineVariant.withValues(alpha: 0.6),
            width: 0.8,
          ),
        ),
        child: Row(
          children: [
            InkWell(
              onTap: onBack,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.arrow_back_ios_new_rounded,
                      size: 13,
                      color: colors.onSurface,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Explorar',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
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
              height: 18,
              color: colors.outlineVariant.withValues(alpha: 0.4),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: colors.onSurface,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: colors.onSurface.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '$count ${count == 1 ? 'modelo' : 'modelos'}',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
