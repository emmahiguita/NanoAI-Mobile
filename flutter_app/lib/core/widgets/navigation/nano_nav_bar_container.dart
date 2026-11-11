import 'dart:ui';
import 'package:flutter/material.dart';
import '../../theme/design_tokens.dart';

/// Contenedor estructural de la barra de navegación inferior estilo iOS Liquid Glass.
///
/// 1. Qué hace: Envuelve los destinos del dock o el panel de búsqueda en una cápsula de
///    cristal líquido auténticamente translúcida, flotante y sin ningún borde ni sombra oscura.
/// 2. Para qué sirve: Permite que el contenido que pasa por debajo de la barra de navegación
///    se desenfoque ópticamente a través de la cápsula sin marcos, líneas ni cajas opacas.
/// 3. Cómo funciona: Aplica [ClipRRect] con el [radius] indicado (`999` para cápsula pura) y
///    [BackdropFilter] gaussiano (`sigma: 28`) con un tinte de superficie de baja opacidad
///    (`0.42` en modo oscuro y `0.58` en modo claro), omitiendo `Border` y `BoxShadow`.
/// 4. Entradas y salidas: Recibe [child], [radius], [compact] y [transparent].
/// 5. Dependencias: `dart:ui` [ImageFilter] y [NanoThemeExtension].
/// 6. Estado modificado: Ninguno (StatelessWidget puro).
/// 7. Errores controlados: Si el usuario desactiva efectos de cristal en ajustes, usa una
///    superficie limpia sin desenfoque para preservar rendimiento.
/// 8. Responsabilidad arquitectónica: Capa Core/Presentation (lente Liquid Glass del dock).
class NanoNavBarContainer extends StatelessWidget {
  static const double verticalPadding = 4;

  const NanoNavBarContainer({
    super.key,
    required this.child,
    this.brightness,
    this.isFocused = false,
    this.isListening = false,
    this.isProcessing = false,
    this.compact = false,
    this.transparent = false,
    this.showHandle = false,
    this.radius = 999,
  });

  final Widget child;
  final Brightness? brightness;
  final bool isFocused,
      isListening,
      isProcessing,
      compact,
      transparent,
      showHandle;
  final double radius;

  /// Construye la cápsula de cristal líquido flotante sin bordes, sin halos y sin sombras oscuras.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final ext = NanoThemeExtension.maybeOf(context);
    final isDark = (brightness ?? theme.brightness) == Brightness.dark;
    final glassEnabled = ext?.glassEnabled ?? true;
    final borderRadius = BorderRadius.circular(radius);

    // Tinte translúcido iOS Liquid Glass puro sin bloqueo opaco ni líneas perimetrales
    final glassColor = isDark
        ? scheme.surface.withValues(alpha: transparent ? 0.38 : 0.46)
        : Colors.white.withValues(alpha: transparent ? 0.52 : 0.62);

    Widget content = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        color: glassEnabled ? glassColor : scheme.surface,
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 6 : 8,
          vertical: verticalPadding,
        ),
        child: Material(type: MaterialType.transparency, child: child),
      ),
    );

    if (glassEnabled) {
      content = BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
        child: content,
      );
    }

    return Semantics(
      container: true,
      label: 'Barra de navegación Nano',
      child: ClipRRect(borderRadius: borderRadius, child: content),
    );
  }
}
