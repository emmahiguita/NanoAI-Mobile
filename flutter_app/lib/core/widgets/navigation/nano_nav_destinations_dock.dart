// Los destinos y el FAB comparten una sola cápsula sin compartir gestos.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'nano_destination.dart';
import 'nano_dock_tab_strip.dart';
import 'nano_fab_button.dart';
import 'nano_nav_destination_item.dart';
import 'nano_owl_living_controller.dart';

/// Fila de destinos principales (Inicio, Modelos, Terminal) y FAB independiente dentro del dock.
///
/// 1. Qué hace: Alinea los 3 destinos en una pista táctil continua (`NanoDockTabStrip`)
///    y coloca el FAB de Nano AI a la derecha sin compartir gestos de arrastre.
/// 2. Para qué sirve: Mantiene la navegación principal estable con objetivo táctil accesible
///    (>= 48 dp efectivos con el padding de la cápsula) y sin distorsión vertical.
/// 3. Cómo funciona: Sincroniza el índice seleccionado con `nanoOwlLivingProvider` y delega
///    el cambio de destino al router propietario mediante [onSelect].
/// 4. Entradas y salidas: Recibe [selected], [brightness], [compact] y emite [onSelect].
/// 5. Dependencias: [NanoDockTabStrip], [NanoNavDestinationItem], [NanoFabButton], [nanoOwlLivingProvider].
/// 6. Estado modificado: Notifica la pestaña activa al bus visual del búho; no almacena estado propio.
/// 7. Errores controlados: Tolera `selected == null` devolviendo índice `-1` sin excepción.
/// 8. Responsabilidad arquitectónica: Capa Core/Presentation (fila de destinos del dock Liquid Glass).
class NanoNavDestinationsDock extends ConsumerWidget {
  /// Altura ergonómica de la fila del dock (52 + 4 dp de padding vertical = 56 dp efectivos).
  static const double rowHeight = 52;

  /// Altura de cada celda táctil de destino para evitar aplastamiento tipográfico.
  static const double tabHeight = 46;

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

  void _selectDestination(WidgetRef ref, NanoDestination dest) {
    final index = NanoDestination.bottomBarDestinations.indexOf(dest);
    if (index >= 0) {
      ref.read(nanoOwlLivingProvider.notifier).reportTabSelected(index);
    }
    onSelect(dest);
  }

  /// Conserva las medidas de la cápsula sin alturas rígidas que recorten texto o distorsionen el FAB.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const destinations = NanoDestination.bottomBarDestinations;
    final living = ref.read(nanoOwlLivingProvider.notifier);
    // Ajusta suavemente la altura mínima ante escalado tipográfico de accesibilidad (sin recorte).
    final textScale = MediaQuery.textScalerOf(context)
        .clamp(minScaleFactor: 0.85, maxScaleFactor: 1.15)
        .scale(10.5) /
        10.5;
    final adaptiveTabHeight = tabHeight * (textScale > 1.0 ? textScale : 1.0);
    final adaptiveRowHeight = rowHeight + (adaptiveTabHeight - tabHeight);

    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: adaptiveRowHeight),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: NanoDockTabStrip(
              selectedIndex: selected == null ? -1 : destinations.indexOf(selected!),
              count: destinations.length,
              height: adaptiveTabHeight,
              brightness: brightness,
              onDragProgress: (p) => living.reportTabStripDrag(-0.85 + p * 0.65),
              onDragFinished: living.endTabStripDrag,
              onSelect: (index) => _selectDestination(ref, destinations[index]),
              child: Row(
                children: [
                  for (final destination in destinations)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: adaptiveTabHeight),
                          child: NanoNavDestinationItem(
                            destination: destination,
                            isSelected: selected == destination,
                            brightness: brightness,
                            compact: compact,
                            onSelect: (d) => _selectDestination(ref, d),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 4),
          Padding(
            padding: const EdgeInsets.only(right: 2),
            child: ConstrainedBox(
              // Garantiza objetivo táctil accesible >= 48 dp sin agrandar ni deformar el orbe visual.
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              child: Center(
                child: NanoFabButton(
                  size: compact ? 42.0 : 44.0,
                  brightness: brightness,
                  selectedTabIndex: selected == null ? -1 : destinations.indexOf(selected!),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
