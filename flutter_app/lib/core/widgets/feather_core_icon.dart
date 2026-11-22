import 'package:flutter/material.dart';

import 'navigation/nano_glyph.dart';
import 'feather_core_tile.dart';
part 'feather_core_symbol.dart';
part 'feather_core_mapping.part.dart';

/// Iconografía vectorial unificada de Nano sin fondos ni cajas decorativas por defecto.
/// Cada significado resuelve a un único glifo limpio (FeatherCoreSymbol o NanoGlyph).
enum FeatherCoreType {
  whatsappBusiness,
  notifications,
  settings,
  devTools,
  chat,
  terminal,
  linux,
  automation,
  files,
  models,
  system,
  vision,
  network,
  security,
  battery,
  assistant,
  documents,
  mic,
  voice,
  audioSplit,
  calendar,
  home,
  search,
  code,
  analytics,
  cloud,
  camera,
  businessCatalog,
  payments,
  delivery,
  hours,
  location,
  rules,
  personalAgent,
}

class FeatherCoreIcon extends StatelessWidget {
  const FeatherCoreIcon({
    super.key,
    required this.type,
    this.size = 28,
    this.accentColor,
    this.glow = false,
    this.framed = false,
  }) : icon = null,
       customChild = null;

  const FeatherCoreIcon.custom({
    super.key,
    required this.icon,
    this.size = 28,
    this.accentColor,
    this.glow = false,
    this.framed = false,
  }) : type = null,
       customChild = null;

  const FeatherCoreIcon.builder({
    super.key,
    required this.customChild,
    this.size = 28,
    this.accentColor,
    this.glow = false,
    this.framed = false,
  }) : type = null,
       icon = null;

  final FeatherCoreType? type;
  final IconData? icon;
  final Widget? customChild;
  final double size;
  final Color? accentColor;
  final bool glow;
  final bool framed;

  /// Renderiza el glifo vectorial limpio sin contenedores ni fondos por defecto.
  @override
  Widget build(BuildContext context) {
    final accent = accentColor ?? Theme.of(context).colorScheme.onSurface;
    if (customChild != null) {
      return _tile(context, customChild!, accent);
    }
    if (icon != null) {
      return _tile(
        context,
        Icon(icon, color: accent, size: framed ? size * .52 : size * .72),
        accent,
      );
    }
    if (FeatherCoreSymbol.supports(type!)) {
      return _tile(
        context,
        FeatherCoreSymbol(
          type: type!,
          size: framed ? size * .58 : size * .72,
          color: accent,
        ),
        accent,
      );
    }
    return _tile(
      context,
      NanoGlyph(
        type: _glyphFor(type!),
        size: size * (framed ? .58 : .72),
        color: accent,
        strokeWidth: size < 32 ? 1.6 : 1.75,
      ),
      accent,
    );
  }

  Widget _tile(BuildContext context, Widget child, Color accent) => framed
      ? FeatherCoreTile(size: size, accent: accent, glow: glow, child: child)
      : SizedBox.square(
          dimension: size,
          child: Center(child: child),
        );
}
