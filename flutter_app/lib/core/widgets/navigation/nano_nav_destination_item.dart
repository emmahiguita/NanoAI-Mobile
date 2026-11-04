// nano_nav_destination_item.dart — Destino individual del dock inferior sin distorsión de altura.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'nano_destination.dart';
import 'nano_destination_icon.dart';

/// Ítem individual de destino dentro de la cápsula de navegación inferior Liquid Glass.
///
/// 1. Qué hace: Renderiza el icono vectorial y la etiqueta de una pestaña de navegación
///    con altura fija (`44 px`) y alineación centrada.
/// 2. Para qué sirve: Permite cambiar de sección principal con feedback háptico y evita
///    que el salto de línea o escalado desproporcionado distorsione la altura del dock.
/// 3. Cómo funciona: Restringe la etiqueta a una sola línea (`maxLines: 1`) con truncado
///    limpio (`TextOverflow.ellipsis`) y aplica un `TextScaler.clamped` de seguridad.
/// 4. Entradas y salidas: Recibe [destination], [isSelected], [brightness] y llama a [onSelect].
/// 5. Dependencias: [NanoDestinationIcon], [HapticFeedback] y `Theme.of(context).colorScheme`.
/// 6. Estado modificado: Ninguno (StatelessWidget puro).
/// 7. Errores controlados: Previene desbordamientos verticales y saltos de línea asimétricos.
/// 8. Responsabilidad arquitectónica: Capa Core/Presentation (celda táctil del dock).
class NanoNavDestinationItem extends StatelessWidget {
  const NanoNavDestinationItem({
    super.key,
    required this.destination,
    required this.isSelected,
    required this.brightness,
    required this.onSelect,
    this.compact = false,
  });

  final NanoDestination destination;
  final bool isSelected;
  final Brightness brightness;
  final ValueChanged<NanoDestination> onSelect;
  final bool compact;

  /// Ejecuta el clic háptico de selección y notifica el destino elegido si no estaba activo.
  void _activate() {
    if (isSelected) return;
    HapticFeedback.selectionClick();
    onSelect(destination);
  }

  /// Construye la celda accesible con altura uniforme de 44dp y tipografía sin distorsión.
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = brightness == Brightness.dark;
    final label = destination == NanoDestination.automation
        ? 'Inicio'
        : destination.label;

    final iconColor = isSelected
        ? scheme.primary
        : scheme.onSurfaceVariant.withValues(alpha: isDark ? 0.78 : 0.68);

    final textColor = isSelected
        ? (isDark ? scheme.onSurface : scheme.primary)
        : scheme.onSurfaceVariant.withValues(alpha: isDark ? 0.78 : 0.68);

    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      excludeSemantics: true,
      onTap: _activate,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: _activate,
          child: SizedBox(
            height: 44.0,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  NanoDestinationIcon(
                    destination: destination,
                    size: 19,
                    color: iconColor,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    textScaler: MediaQuery.textScalerOf(
                      context,
                    ).clamp(minScaleFactor: 0.85, maxScaleFactor: 1.10),
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 10.5,
                      height: 1.05,
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                      color: textColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
