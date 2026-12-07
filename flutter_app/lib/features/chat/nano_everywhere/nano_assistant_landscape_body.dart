import 'package:flutter/material.dart';

/// Cuerpo adaptativo de 2 columnas para modo horizontal (Landscape) en Material 3 Expressive.
///
/// QUÉ HACE:
/// Organiza el panel del asistente en teléfonos rotados horizontalmente (altura reducida
/// de 340–420dp y gran anchura de 720–920dp) usando dos columnas compactas y balanceadas.
///
/// CÓMO FUNCIONA:
/// - Columna izquierda (44% del ancho): aloja cabecera compacta, selector de modo,
///   controles de voz y el compositor siempre visible sin requerir scroll vertical largo.
/// - Columna derecha (56% del ancho): despliega estado en vivo, transcripción, respuestas
///   formateadas y chips expresivos con opciones para responder con un toque.
///
/// POR QUÉ EXISTE:
/// Evita que en modo horizontal una sola columna apilada oculte las respuestas o el campo
/// de escritura detrás del borde inferior, cumpliendo el estándar Landscape de Nano (< 150 líneas).
class NanoAssistantLandscapeBody extends StatelessWidget {
  const NanoAssistantLandscapeBody({
    super.key,
    required this.header,
    required this.toolSelector,
    required this.toolDescription,
    required this.composerSection,
    required this.rightFeedChildren,
  });

  /// Cabecera superior compacta con minimizar, historial y cerrar.
  final Widget header;

  /// Barra de herramientas / modos (Chat, Auto, WhatsApp, Pantalla, Media).
  final Widget toolSelector;

  /// Descripción breve de la herramienta seleccionada.
  final String toolDescription;

  /// Controles de voz, adjunto preparado y caja de escritura siempre accesible.
  final Widget composerSection;

  /// Contenido de salida (estado, transcripción, respuestas, chips de opciones y permisos).
  final List<Widget> rightFeedChildren;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasRightContent = rightFeedChildren.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Columna izquierda compacta: navegación del asistente + entrada inmediata.
          Expanded(
            flex: hasRightContent ? 45 : 100,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  header,
                  const SizedBox(height: 6),
                  toolSelector,
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 4, 4, 6),
                    child: Text(
                      toolDescription,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        height: 1.25,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  composerSection,
                ],
              ),
            ),
          ),
          // Columna derecha: respuestas legibles y opciones rápidas de contestación.
          if (hasRightContent) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: VerticalDivider(
                width: 1,
                thickness: 0.8,
                color: scheme.outlineVariant.withValues(alpha: 0.45),
              ),
            ),
            Expanded(
              flex: 55,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: rightFeedChildren,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
