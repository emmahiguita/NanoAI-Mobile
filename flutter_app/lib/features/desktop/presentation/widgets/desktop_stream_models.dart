// desktop_stream_models.dart — Modelos de estado y tokens cromáticos del chrome VNC.
//
// QUÉ HACE: Define los enums de interacción del escritorio remoto Linux
//   (modo de puntero, ventana y ajuste de lienzo), la extensión de colores
//   [DesktopChromeExt] y el modelo inmutable [DesktopDockAction] para botones.
// CÓMO FUNCIONA: Centraliza tipos puros sin dependencias de estado mutable ni
//   widgets, para que controladores, barras y gestos compartan un contrato único.
// POR QUÉ EXISTE: Aplica el Principio de Responsabilidad Única (SRP - SOLID),
//   evita duplicación de props en el dock y elimina código muerto del archivo
//   principal `desktop_stream_chrome.dart`.

import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';

/// Modo de entrada táctil sobre el lienzo del escritorio remoto Linux.
/// - [touch]: toque directo mapeado a clic izquierdo en la coordenada pulsada.
/// - [pan]: desplazamiento libre del viewport cuando el escritorio tiene zoom.
/// - [trackpad]: movimiento relativo tipo ratón de portátil con cursor visible.
enum DesktopPointerMode { touch, pan, trackpad }

/// Estado de presentación de la ventana del escritorio remoto en móvil.
/// - [normal]: lienzo principal con barra superior visible.
/// - [expanded]: pantalla completa inmersiva con auto-ocultamiento de controles.
/// - [minimized]: ventana flotante Picture-in-Picture (PiP).
enum DesktopWindowMode { normal, expanded, minimized }

/// Estrategia de escalado del framebuffer Xvnc dentro de la pantalla móvil.
/// - [fit]: ajusta todo el escritorio manteniendo la relación de aspecto.
/// - [fill]: llena toda la pantalla recortando bordes excedentes.
/// - [native1to1]: muestra píxeles 1:1 reales sin reescalado.
enum DesktopFitMode { fit, fill, native1to1 }

/// Extensión cromática del chrome flotante sobre [NanoColors].
///
/// QUÉ HACE: Expone los colores semánticos del dock y overlay remoto.
/// CÓMO FUNCIONA: Deriva opacidad y acento desde la paleta activa de Nano.
/// POR QUÉ EXISTE: Mantiene coherencia visual con el tema activo sin duplicar
/// códigos hexadecimales dispersos en cada widget del escritorio.
extension DesktopChromeExt on NanoColors {
  /// Fondo translúcido base de las cápsulas flotantes sobre el escritorio Linux.
  Color get chromeSurface => const Color(0xFF0A0F1D).withValues(alpha: 0.78);

  /// Borde sutil con tinte del color de acento activo.
  Color get chromeBorder => accent.withValues(alpha: 0.28);

  /// Color principal para estados activos, selección y énfasis visual.
  Color get chromeActive => accent;
}

/// Modelo inmutable que describe una acción interactiva dentro del dock inferior.
///
/// QUÉ HACE: Encapsula icono, etiqueta, estado de selección y callback real.
/// CÓMO FUNCIONA: Permite construir los botones del dock de forma declarativa
///   iterando una lista en lugar de repetir bloques de widgets idénticos.
/// POR QUÉ EXISTE: Aplica DRY y el Principio Abierto/Cerrado (OCP - SOLID):
///   añadir o reordenar una acción no obliga a duplicar estructura visual.
@immutable
class DesktopDockAction {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const DesktopDockAction({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });
}
