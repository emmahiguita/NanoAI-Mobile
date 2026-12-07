part of 'nano_floating_wrapper.dart';

/// Capa de montaje interna del asistente flotante con garantía cero "No Overlay".
///
/// QUÉ HACE:
/// Superpone [NanoFloatingAssistant] sobre el contenido de la pantalla activa
/// compartiendo la misma sesión y borrador que la superficie externa Android.
///
/// CÓMO FUNCIONA:
/// Envuelve el asistente en `Material(type: MaterialType.transparency)`,
/// `Overlay.wrap` (crea un `OverlayState` local reactivo sin perder estado al
/// reconstruir ramas de `StatefulShellRoute`) y `SliderTheme` sin globos flotantes.
///
/// POR QUÉ EXISTE:
/// Erradica por completo el cuadro rojo con letras amarillas `"No Overlay widget found"`
/// al mostrar tooltips, menús, selección de texto o controles deslizantes.
extension _NanoFloatingWrapperView on _NanoFloatingWrapperState {
  /// Construye la pila flotante protegida con contexto Material y Overlay garantizados.
  Widget buildView(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return Stack(
      children: [
        Positioned.fill(child: widget.child),
        Positioned.fill(
          child: Material(
            type: MaterialType.transparency,
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                showValueIndicator: ShowValueIndicator.never,
              ),
              child: Overlay.wrap(
                child: NanoFloatingAssistant(
                  inputController: sharedInput,
                  controller: controller,
                  audioLevel: widget.audioLevel,
                  showCollapsedOrb: widget.showCollapsedOrb,
                  onVoice: widget.onVoice ?? voice.toggle,
                  voice: voice,
                  onSpeak: voice.read,
                  onStopVoice: voice.stop,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
