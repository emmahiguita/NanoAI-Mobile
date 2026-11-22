// nano_nav_destination_item.dart — Destino individual del dock con física elástica estilo WhatsApp iOS 2026.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/nano_motion.dart';
import 'nano_destination.dart';
import 'nano_destination_icon.dart';
import 'nano_dock_palette.dart';

/// Ítem individual de destino con microinteracciones y respuesta táctil estilo WhatsApp iOS 2026.
///
/// 1. Qué hace: Renderiza el icono vectorial y la etiqueta con física de rebote elástico (spring),
///    alternancia de glifos outline/fill, micro-pop en selección y feedback háptico auténtico.
/// 2. Para qué sirve: Emula la experiencia de la barra de navegación de WhatsApp en iOS 2026:
///    sin ondas de tinta Material (InkWell), con compresión háptica al toque y rebote suave.
/// 3. Cómo funciona: [GestureDetector] detecta pulsaciones (`onTapDown`, `onTapUp`) modulando
///    un [AnimatedScale] con las curvas de presión y cristal de Nano.
/// 4. Entradas y salidas: Recibe [destination], [isSelected], [brightness], [compact] y emite [onSelect].
/// 5. Dependencias: [NanoDestinationIcon], [HapticFeedback] y `Theme.of(context).colorScheme`.
/// 6. Estado modificado: Controla internamente el estado `_pressed` para el resorte táctil.
/// 7. Errores controlados: Respeta `MediaQuery.disableAnimationsOf` y bloquea desbordamientos tipográficos.
/// 8. Responsabilidad arquitectónica: Capa Core/Presentation (celda táctil interactiva del dock).
class NanoNavDestinationItem extends StatefulWidget {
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

  @override
  State<NanoNavDestinationItem> createState() => _NanoNavDestinationItemState();
}

class _NanoNavDestinationItemState extends State<NanoNavDestinationItem> {
  bool _pressed = false;

  /// Ejecuta el feedback háptico y la acción correspondiente (selección o re-selección estilo iOS).
  void _handleTap() {
    if (widget.isSelected) {
      HapticFeedback.lightImpact();
    } else {
      HapticFeedback.selectionClick();
    }
    widget.onSelect(widget.destination);
  }

  /// Construye la celda táctil con resorte iOS, glifos adaptativos y semántica accesible.
  @override
  Widget build(BuildContext context) {
    final isDark = widget.brightness == Brightness.dark;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    final label = widget.destination == NanoDestination.automation
        ? 'Inicio'
        : widget.destination.label;

    final iconColor = widget.isSelected
        ? (isDark
              ? NanoDockPalette.darkForeground
              : NanoDockPalette.lightForeground)
        : (isDark
              ? NanoDockPalette.darkSecondary
              : NanoDockPalette.lightSecondary);
    final textColor = iconColor;

    return Semantics(
      button: true,
      selected: widget.isSelected,
      label: label,
      excludeSemantics: true,
      onTap: _handleTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: _handleTap,
        child: AnimatedScale(
          scale: !disableAnimations && _pressed
              ? NanoPressResponse.scaleDown
              : 1.0,
          duration: disableAnimations
              ? Duration.zero
              : NanoMotionDurations.press,
          curve: NanoMotionCurves.press,
          child: SizedBox(
            height: 36.0,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedScale(
                    scale: !disableAnimations && widget.isSelected ? 1.05 : 1.0,
                    duration: disableAnimations
                        ? Duration.zero
                        : NanoMotionDurations.hero,
                    curve: NanoMotionCurves.glassSpring,
                    child: NanoDestinationIcon(
                      destination: widget.destination,
                      isSelected: widget.isSelected,
                      size: 18,
                      color: iconColor,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    textScaler: MediaQuery.textScalerOf(
                      context,
                    ).clamp(minScaleFactor: 0.85, maxScaleFactor: 1.08),
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 9.5,
                      height: 1.0,
                      fontWeight: widget.isSelected
                          ? FontWeight.w600
                          : FontWeight.w500,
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
