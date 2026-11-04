// nano_multimedia_dispatcher.dart
//
// QUÉ HACE:
// Define el contrato de despacho para procesar y enviar un [NanoMultimediaDraft].
//
// CÓMO FUNCIONA:
// - Provee la interfaz abstracta [NanoMultimediaDispatcher].
// - Provee un adaptador de callback funcional [FunctionalMultimediaDispatcher] para fácil integración.
//
// POR QUÉ:
// Aplica el Principio de Segregación de Interfaces (ISP) y de Inversión de Dependencias (DIP):
// El compositor no necesita saber si el destino es WhatsApp, el chat del asistente local,
// una notificación remota o una automatización MCP (< 70 líneas).

import 'nano_multimedia_draft.dart';

/// Contrato para cualquier servicio que sepa enviar o consumir un borrador multimedia.
abstract interface class NanoMultimediaDispatcher {
  /// Ejecuta el envío o despacho del borrador multimedia.
  /// Retorna `true` si el despacho fue aceptado o iniciado exitosamente.
  Future<bool> dispatch(NanoMultimediaDraft draft);
}

/// Adaptador conveniente que transforma una función asíncrona en un despachador válido.
class FunctionalMultimediaDispatcher implements NanoMultimediaDispatcher {
  /// Recibe la función que procesará el borrador.
  const FunctionalMultimediaDispatcher(this._handler);

  final Future<bool> Function(NanoMultimediaDraft draft) _handler;

  @override
  Future<bool> dispatch(NanoMultimediaDraft draft) => _handler(draft);
}
