import 'package:flutter/widgets.dart';

import '../../../core/theme/nano_breakpoint.dart';

/// AutomationLayout — ancho de contenido adaptativo para móvil, tablet y escritorio/web.
///
/// En móvil usa todo el ancho disponible; en tablet/escritorio acota la columna
/// principal a 1120dp para mantener proporciones legibles y evitar tarjetas estiradas.
abstract final class AutomationLayout {
  /// Teléfono rotado horizontalmente (pantalla ancha pero altura restringida).
  static bool isCompactLandscape(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return size.width > size.height && size.height < NanoBreakpoints.compactHeight;
  }

  /// Ancho máximo de contenido calculado según el ancho real disponible.
  static double contentMaxWidthFor(double availableWidth) {
    if (availableWidth >= 1440) return 1580;
    if (availableWidth >= NanoBreakpoints.expandedMax) return 1380;
    return double.infinity;
  }

  static double contentMaxWidth(BuildContext context) =>
      contentMaxWidthFor(MediaQuery.sizeOf(context).width);
}
