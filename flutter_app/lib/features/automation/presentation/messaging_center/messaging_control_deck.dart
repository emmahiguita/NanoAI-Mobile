import 'package:flutter/material.dart';
import '../../../../core/widgets/glass_surface.dart';

/// Superficie compartida y compacta para filtros, conexiones y búsqueda del hub.
class MessagingControlDeck extends StatelessWidget {
  const MessagingControlDeck({super.key, required this.child});
  final Widget child;

  /// Reutiliza la óptica y las preferencias globales sin añadir marcos ni otro filtro.
  @override
  Widget build(BuildContext context) => GlassSurface(
    radius: 20,
    borderWidth: 0,
    interactive: false,
    intensity: 0.25,
    depth: 0,
    padding: const EdgeInsets.all(8),
    child: child,
  );
}
