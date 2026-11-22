part of 'nano_floating_wrapper.dart';

/// Presentación interna: usa el mismo editor/controlador que la ventana externa.
extension _NanoFloatingWrapperView on _NanoFloatingWrapperState {
  /// Deja al módulo alojar el acceso al asistente sin crear otra sesión.
  Widget buildView(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return Stack(
      children: [
        Positioned.fill(child: widget.child),
        Positioned.fill(
          child: Material(
            type: MaterialType.transparency,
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
      ],
    );
  }
}
