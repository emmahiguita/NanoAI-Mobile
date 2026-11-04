part of 'nano_floating_assistant.dart';

/// Define las políticas de inactividad, visibilidad y acoplamiento magnético del Búho flotante.
///
/// 1. Qué hace: Gestiona la atenuación tras inactividad y calcula el snap magnético hacia los bordes.
/// 2. Para qué sirve: Mantiene el asistente accesible sin obstruir el contenido central ni las barras del sistema.
/// 3. Cómo funciona: Limita las coordenadas verticales evitando solapamientos con el AppBar y el dock.
/// 4. Entradas y salidas: Recibe dimensiones del viewport y límites calculados; anima `position`.
/// 5. Dependencias: `dart:async` ([Timer]), [CurvedAnimation], `Curves.easeOutBack`.
/// 6. Estado modificado: `_opacity`, `_dragging`, `_snapDestination`, `_snapAnimation`.
/// 7. Errores controlados: Detiene animaciones huérfanas al desmontar o deshabilitar movimiento.
/// 8. Responsabilidad arquitectónica: Capa Presentation/Everywhere (política de movimiento del Búho).
extension _NanoFloatingAssistantPolicy on _NanoFloatingAssistantState {
  /// Atenúa sutilmente el Búho flotante tras 4 segundos sin interacción si está en reposo.
  void _startIdleTimer() {
    _idleTimer?.cancel();
    if (motionEnabled && !expanded && isVisible) {
      _idleTimer = Timer(const Duration(seconds: 4), () {
        if (mounted && !expanded && !_dragging) {
          setState(() => _opacity = 0.70);
        }
      });
    }
  }

  /// Restaura la opacidad máxima al tocar o mover el asistente y reinicia el temporizador.
  void _wakeUp() {
    _idleTimer?.cancel();
    if (_opacity != 1.0) {
      setState(() => _opacity = 1.0);
    }
    _startIdleTimer();
  }

  /// Realiza el acoplamiento magnético hacia el borde lateral más cercano.
  /// Protege el AppBar superior y el dock inferior restringiendo el eje Y a la zona segura.
  void _handlePanEnd(
    double screenWidth,
    double maxX,
    double maxY,
    double orbSize, [
    double minY = 120.0,
    double? effectiveMaxY,
  ]) {
    setState(() => _dragging = false);
    _wakeUp();

    final safeMaxY = effectiveMaxY ?? maxY;
    final centerX = position.dx + orbSize / 2;
    final minX = maxX < 12 ? maxX : 12.0;
    final clampedMinY = minY.clamp(0.0, safeMaxY);
    final targetX = centerX < screenWidth / 2 ? minX : maxX;
    final targetY = position.dy.clamp(clampedMinY, safeMaxY).toDouble();
    _snapDestination = Offset(targetX, targetY);
    if (!motionEnabled) {
      setState(_settleSnap);
      return;
    }

    _snapAnimation = Tween<Offset>(begin: position, end: _snapDestination)
        .animate(
          CurvedAnimation(parent: _snapController, curve: Curves.easeOutBack),
        );
    _snapController.forward(from: 0.0);
  }

  /// Detiene el controlador de animación de snap magnético de forma limpia.
  void _settleSnap() {
    _snapController.stop();
    if (_snapAnimation != null && _snapDestination != null) {
      position = _snapDestination!;
    }
    _snapAnimation = null;
  }
}
