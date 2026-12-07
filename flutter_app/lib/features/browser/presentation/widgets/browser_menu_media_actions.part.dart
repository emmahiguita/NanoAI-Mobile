// browser_menu_media_actions.part.dart — Acciones de captura de medios de la página activa.
//
// QUÉ HACE:
// Abre la hoja que detecta video, audio y fotos descargables de la pestaña vigente.
//
// CÓMO FUNCIONA:
// Reutiliza el controlador y las políticas de seguridad del despachador del menú; no recarga
// la página ni modifica su estado.
//
// POR QUÉ EXISTE:
// Mantiene `browser_menu_action_handler.dart` por debajo de 199 líneas (SRP).

part of 'browser_menu_action_handler.dart';

extension _BrowserMenuMediaActions on BrowserMenuActionHandler {
  /// Escanea el media visible y abre el selector de descarga verificado.
  Future<void> _capturePageMedia() async {
    final ctrl = controller;
    if (ctrl == null) {
      _showFeedback('Abre una página web para descargar su media');
      return;
    }
    await BrowserMediaCaptureSheet.show(
      context: context,
      controller: ctrl,
      tab: tab,
    );
  }
}
