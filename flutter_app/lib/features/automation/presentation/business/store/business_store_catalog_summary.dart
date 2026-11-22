// business_store_catalog_summary.dart
//
// QUÉ HACE:
// Muestra el resumen numérico del catálogo activo (total de productos o coincidencias filtradas).
//
// CÓMO FUNCIONA:
// - Recibe `count` e `isFiltered` desde `BusinessStoreContent` y renderiza una etiqueta discreta
//   con tokens tipográficos y de espaciado del tema (`NanoThemeExtension` / `NanoSpacing`).
//
// POR QUÉ:
// Mantiene la cabecera del catálogo limpia y profesional, sin bloques promocionales ni tarjetas
// desplegables que compitan visualmente con las fichas de productos.

import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';

/// Resumen numérico discreto del inventario o de los resultados filtrados.
class BusinessStoreCatalogSummary extends StatelessWidget {
  const BusinessStoreCatalogSummary({
    super.key,
    required this.count,
    required this.isFiltered,
  });

  final int count;
  final bool isFiltered;

  /// Diferencia el inventario completo de los resultados de una búsqueda o filtro.
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final countLabel = '$count ${count == 1 ? 'producto' : 'productos'}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        NanoSpacing.lg,
        NanoSpacing.xs,
        NanoSpacing.lg,
        NanoSpacing.sm,
      ),
      child: Text(
        isFiltered
            ? '$countLabel en los resultados'
            : '$countLabel en catálogo',
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: colors.onSurfaceVariant,
        ),
      ),
    );
  }
}
