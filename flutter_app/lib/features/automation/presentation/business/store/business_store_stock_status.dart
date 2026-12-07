import 'package:flutter/material.dart';
import '../../../../../core/theme/design_tokens.dart';
import '../../../engine/business/business_product.dart';

/// Presenta solo disponibilidad verificable del producto guardado. Un stock
/// desconocido no se convierte en «Disponible» y una unidad usa singular.
class BusinessStoreStockStatus extends StatelessWidget {
  const BusinessStoreStockStatus({super.key, required this.product});
  final BusinessProduct product;

  /// Calcula la etiqueta de disponibilidad diferenciando inventario físico,
  /// licencias de código fuente y cupos de ingeniería de software.
  static String label(BusinessProduct product) {
    if (!product.isAvailable) return 'Pausado';
    final stock = product.stock;
    if (stock == null) {
      return product.treatsAsService
          ? 'Servicio disponible'
          : 'Consultar disponibilidad';
    }
    if (stock <= 0) {
      return product.treatsAsService ? 'Sin cupos' : 'Agotado';
    }
    if (product.treatsAsService) {
      final isSourceCode = (product.category ?? '').toLowerCase().contains('código');
      if (isSourceCode) {
        return stock == 1 ? '1 licencia disponible' : '$stock licencias disponibles';
      }
      return stock == 1 ? '1 cupo disponible' : '$stock cupos disponibles';
    }
    return stock == 1 ? '1 unidad disponible' : '$stock unidades disponibles';
  }

  @override
  Widget build(BuildContext context) {
    final nanoColors = NanoThemeExtension.of(context).colors;
    final paused = !product.isAvailable;
    final exhausted =
        product.isAvailable && product.stock != null && product.stock! <= 0;
    final unknownStock =
        product.isAvailable && product.stock == null && !product.treatsAsService;

    final Color fg = exhausted
        ? nanoColors.error
        : (paused || unknownStock)
            ? nanoColors.onSurfaceVariant
            : nanoColors.success;

    return Semantics(
      label: label(product),
      child: Text(
        label(product),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontFamily: 'Inter',
          color: fg,
          fontSize: 12,
          height: 1.25,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
