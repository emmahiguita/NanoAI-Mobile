import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../domain/nano_execution_event.dart';

/// Bus desacoplado de eventos de ejecución para Nano Mobile.
///
/// Permite que cualquier componente del backend o del motor (ej. AgentLoop,
/// NanoFlowExecutor, PTY Terminal, MCP Mobile Agent) publique actualizaciones
/// de estado sin tener acoplamiento con la interfaz de usuario ni con bibliotecas gráficas.
class NanoExecutionBus {
  NanoExecutionBus._();

  static final NanoExecutionBus instance = NanoExecutionBus._();

  final _controller = StreamController<NanoExecutionEvent>.broadcast();

  /// Stream reactivo de eventos de ejecución.
  Stream<NanoExecutionEvent> get stream => _controller.stream;

  /// Publica un nuevo evento en el bus para ser consumido por observadores UI.
  void publish(NanoExecutionEvent event) {
    if (!_controller.isClosed) {
      _controller.add(event);
    }
  }

  /// Limpia y cierra el controlador (usado en tests o cierre de la app).
  void dispose() {
    _controller.close();
  }
}

/// Proveedor de Riverpod que expone la instancia única del bus.
final nanoExecutionBusProvider = Provider<NanoExecutionBus>((ref) {
  return NanoExecutionBus.instance;
});
