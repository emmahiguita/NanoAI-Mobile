// nano_destination_icon.dart — Iconos vectoriales profesionales estilo iOS para la barra de navegación.
//
// QUÉ HACE:
// Renderiza el icono vectorial canónico para cada destino:
// Inicio (casa), Navegador (brújula), Chat IA (burbujas), Modelos (cubo 3D), Terminal y Ajustes.
//
// CÓMO FUNCIONA:
// Alterna dinámicamente entre glifos de contorno (inactivo) y sólidos/rellenos (activo)
// emulando exactamente la barra de navegación de WhatsApp en iOS 2026.
//
// POR QUÉ:
// Satisface la consistencia visual de iOS Liquid Glass y el reconocimiento óptico instantáneo.
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'nano_destination.dart';
import '../../theme/nano_icons.dart';

class NanoDestinationIcon extends StatelessWidget {
  const NanoDestinationIcon({
    super.key,
    required this.destination,
    this.isSelected = false,
    this.size = 22,
    this.color,
  });

  final NanoDestination destination;
  final bool isSelected;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    // Respeta la paleta monocromática provista por el dock o el tema activo;
    // evita colores saturados/neón fijos (#A855F7 / #EF4444) o blancos sin estado.
    final resolvedColor = color ?? Theme.of(context).colorScheme.onSurface;
    final iconData = switch (destination) {
      NanoDestination.automation =>
        isSelected ? NanoIcons.homeFilled : NanoIcons.home,
      NanoDestination.models =>
        isSelected ? NanoIcons.modelsFilled : NanoIcons.models,
      NanoDestination.terminal =>
        CupertinoIcons.chevron_left_slash_chevron_right,
      NanoDestination.settings =>
        isSelected ? CupertinoIcons.gear_alt_fill : CupertinoIcons.gear_alt,
      NanoDestination.browser =>
        isSelected ? CupertinoIcons.compass_fill : CupertinoIcons.compass,
      NanoDestination.chat =>
        isSelected ? CupertinoIcons.chat_bubble_2_fill : CupertinoIcons.chat_bubble_2,
    };

    return Icon(iconData, size: size, color: resolvedColor);
  }
}
