part of 'nano_floating_wrapper.dart';

/// Consume entradas del sistema una vez y liga su presentación al foreground.
///
/// QUÉ HACE: Recibe prompts o aperturas pendientes del canal nativo al volver a Nano.
/// CÓMO FUNCIONA: Descarta solicitudes tardías si la app dejó de estar en primer plano
/// y nunca reactiva el orbe flotante colapsado dentro de Nano (el dock ya tiene el FAB).
/// POR QUÉ EXISTE: Evita duplicar el botón del búho dentro de la app sin perder entradas.
extension _NanoFloatingWrapperEntry on _NanoFloatingWrapperState {
  bool get _canPresentEntry => !const {
    AppLifecycleState.inactive,
    AppLifecycleState.paused,
    AppLifecycleState.hidden,
    AppLifecycleState.detached,
  }.contains(WidgetsBinding.instance.lifecycleState);

  /// Las esperas de Android pueden terminar después de salir de la app. En ese
  /// caso conserva el texto oculto y descarta la solicitud tardía de apertura.
  Future<void> _takeEntry() async {
    final revision = _entryRevision;
    if (!mounted || !_canPresentEntry) return;
    try {
      final entry = await const NanoFloatingSystem().takePendingEntry();
      if (!mounted || entry == null) return;
      final prompt = entry['prompt']?.toString() ?? '';
      controller.selectMode(switch (entry['mode']) {
        'action' => NanoMode.action,
        'media' => NanoMode.media,
        _ => NanoMode.quick,
      });
      if (revision != _entryRevision || !_canPresentEntry) {
        controller.queuePrompt(prompt, reveal: false);
        return;
      }
      if (entry['open'] == true) {
        controller.expand(prompt);
      } else {
        controller.queuePrompt(prompt);
      }
    } on MissingPluginException {
      // La vista aislada de Flutter no tiene el servicio Android.
    } on PlatformException catch (error) {
      debugPrint('[owl] pending entry unavailable: ${error.code}');
    }
  }
}
