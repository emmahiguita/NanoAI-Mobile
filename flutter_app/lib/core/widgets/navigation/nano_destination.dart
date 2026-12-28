// nano_destination.dart — Destinos principales de navegación de Nano AI.
// QUÉ HACE: Modela las secciones de la app manteniendo Clean Architecture.
// CÓMO FUNCIONA: Asocia etiqueta, icono vectorial NanoGlyph y ruta de navegación.
// POR QUÉ: Desacopla la lógica de navegación de los componentes visuales (< 45 líneas).
library;

import 'nano_glyph.dart';

/// Destinos principales de navegación de Nano AI.
enum NanoDestination {
  automation('Inicio', NanoGlyphType.home, '/dashboard'),
  models('Modelos', NanoGlyphType.models, '/models'),
  terminal('Terminal', NanoGlyphType.terminal, '/terminal'),
  settings('Ajustes', NanoGlyphType.settings, '/settings'),
  browser('Navegador', NanoGlyphType.browser, '/browser'),
  chat('Chat IA', NanoGlyphType.chat, '/chat');

  const NanoDestination(this.label, this.glyph, this.route);

  final String label;
  final NanoGlyphType glyph;
  final String route;

  /// Destinos canónicos exclusivos de la barra inferior (Inicio, Navegador, Chat IA).
  /// Modelos y Terminal viven en Espacio de trabajo y Drawer sin duplicarse.
  static const List<NanoDestination> bottomBarDestinations = [
    automation,
    browser,
    chat,
  ];

  static NanoDestination fromIndex(int index) {
    if (index >= 0 && index < values.length) {
      return values[index];
    }
    return values.first;
  }

  /// Devuelve `null` para ramas externas al dock principal (como `/browser`).
  static NanoDestination? maybeFromIndex(int index) =>
      index >= 0 && index < values.length ? values[index] : null;
}
