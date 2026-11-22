// Los destinos y el FAB comparten una sola cápsula sin compartir gestos.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'nano_destination.dart';
import 'nano_dock_tab_strip.dart';
import 'nano_fab_button.dart';
import 'nano_nav_destination_item.dart';
import 'nano_owl_living_controller.dart';

/// Separa la fila de pestañas del FAB para que solo la selección siga el dedo
/// y transmite deslizamientos/selecciones al bus vivo de Nano.
class NanoNavDestinationsDock extends ConsumerWidget {
  static const double rowHeight = 42;
  static const double tabHeight = 36;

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

  /// Conserva las medidas de la cápsula y entrega la selección al router.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const destinations = NanoDestination.bottomBarDestinations;
    final living = ref.read(nanoOwlLivingProvider.notifier);
    return SizedBox(
      height: rowHeight,
      child: Row(
        children: [
          Expanded(
            child: NanoDockTabStrip(
              selectedIndex: selected == null ? -1 : destinations.indexOf(selected!),
              count: destinations.length,
              height: tabHeight,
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
                        child: SizedBox(
                          height: tabHeight,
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
            child: NanoFabButton(
              size: compact ? 38.0 : 40.0,
              brightness: brightness,
              selectedTabIndex: selected == null ? -1 : destinations.indexOf(selected!),
            ),
          ),
        ],
      ),
    );
  }
}
