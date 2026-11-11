// nano_nav_destinations_dock.dart — Fila interior Liquid Glass con 3 destinos y Nano FAB.
library;

import 'package:flutter/material.dart';
import 'nano_destination.dart';
import 'nano_fab_button.dart';
import 'nano_nav_destination_item.dart';

/// Fila de destinos principales de la cápsula de navegación inferior y botón Nano FAB.
///
/// 1. Qué hace: Distribuye proporcionalmente los tres destinos principales (Inicio,
///    Modelos, Terminal) junto con el botón circular [NanoFabButton] a la derecha.
/// 2. Para qué sirve: Mantiene una altura simétrica, uniforme y sin distorsión dentro de la cápsula
///    de cristal flotante sin añadir bordes oscuros ni divisores rígidos.
/// 3. Cómo funciona: Fija la altura del dock a `52 dp`, conteniendo píldoras activas de `44 dp`
///    con radio de estadio (`999`) coloreadas dinámicamente con `colorScheme.primary`.
/// 4. Entradas y salidas: Recibe [selected], [brightness], [compact] y emite [onSelect].
/// 5. Dependencias: [NanoDestination], [NanoNavDestinationItem] y [NanoFabButton].
/// 6. Estado modificado: Ninguno (StatelessWidget declarativo).
/// 7. Errores controlados: Respeta `MediaQuery.disableAnimationsOf` en el cambio de pestaña.
/// 8. Responsabilidad arquitectónica: Capa Core/Presentation (distribución interna del dock).
class NanoNavDestinationsDock extends StatelessWidget {
  static const double rowHeight = 52;

  const NanoNavDestinationsDock({
    super.key,
    this.selected,
    required this.brightness,
    required this.onSelect,
    this.compact = false,
  });

  final NanoDestination? selected;
  final Brightness brightness;
  final ValueChanged<NanoDestination> onSelect;
  final bool compact;

  /// Construye la fila horizontal con altura bloqueada a 52dp para prevenir distorsión.
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = brightness == Brightness.dark;
    const destinations = NanoDestination.bottomBarDestinations;

    final activePillColor = isDark
        ? scheme.primary.withValues(alpha: 0.20)
        : scheme.primary.withValues(alpha: 0.13);

    return SizedBox(
      height: rowHeight,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          for (final destination in destinations)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: AnimatedContainer(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  height: 44.0,
                  decoration: BoxDecoration(
                    color: selected == destination
                        ? activePillColor
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Center(
                    child: NanoNavDestinationItem(
                      destination: destination,
                      isSelected: selected == destination,
                      brightness: brightness,
                      compact: compact,
                      onSelect: onSelect,
                    ),
                  ),
                ),
              ),
            ),
          const SizedBox(width: 4),
          Padding(
            padding: const EdgeInsets.only(left: 2, right: 2),
            child: NanoFabButton(
              size: compact ? 40.0 : 44.0,
              brightness: brightness,
            ),
          ),
        ],
      ),
    );
  }
}
