import 'package:flutter/material.dart';

/// Zoom local a la conversación. Observa el pellizco sin tomar el gesto de scroll.
class MessagingChatZoom extends StatefulWidget {
  const MessagingChatZoom({super.key, required this.child});

  final Widget child;

  @override
  State<MessagingChatZoom> createState() => _MessagingChatZoomState();
}

class _MessagingChatZoomState extends State<MessagingChatZoom> {
  final _zoom = ValueNotifier<double>(1);
  final _touches = <int, Offset>{};
  double? _startDistance;
  double _startZoom = 1;

  /// Solo dos punteros definen la referencia. Soltar uno termina ese pellizco.
  void _resetGesture() {
    _startDistance = _touches.length == 2 ? _distance : null;
    _startZoom = _zoom.value;
  }

  double get _distance =>
      (_touches.values.first - _touches.values.last).distance;

  /// Cambia el tamaño del texto, sin transformar el lienzo ni sus áreas táctiles.
  void _move(PointerMoveEvent event) {
    if (!_touches.containsKey(event.pointer)) return;
    _touches[event.pointer] = event.position;
    final start = _startDistance;
    if (start == null || start < 12) return;
    final next = (_startZoom * _distance / start).clamp(0.5, 5.0);
    if ((next - _zoom.value).abs() >= 0.015) _zoom.value = next;
  }

  void _release(PointerEvent event) {
    _touches.remove(event.pointer);
    _resetGesture();
  }

  @override
  void dispose() {
    _zoom.dispose();
    super.dispose();
  }

  /// Deja que los gestos normales lleguen a la lista, los adjuntos y el editor.
  @override
  Widget build(BuildContext context) => _ChatZoomScope(
    notifier: _zoom,
    child: Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) {
        _touches[event.pointer] = event.position;
        _resetGesture();
      },
      onPointerMove: _move,
      onPointerUp: _release,
      onPointerCancel: _release,
      child: widget.child,
    ),
  );
}

class _ChatZoomScope extends InheritedNotifier<ValueNotifier<double>> {
  const _ChatZoomScope({required super.notifier, required super.child});

  static ValueNotifier<double>? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ChatZoomScope>()?.notifier;
}

/// Escala únicamente el contenido que opta por zoom, con la escala del sistema.
class MessagingChatZoomText extends StatelessWidget {
  const MessagingChatZoomText({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final zoom = _ChatZoomScope.of(context)?.value ?? 1.0;
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: _ChatTextScaler(MediaQuery.textScalerOf(context), zoom),
      ),
      child: child,
    );
  }
}

class _ChatTextScaler extends TextScaler {
  const _ChatTextScaler(this.system, this.zoom);

  final TextScaler system;
  final double zoom;

  @override
  double scale(double fontSize) => system.scale(fontSize) * zoom;

  @override
  double get textScaleFactor => scale(14) / 14;
}

/// Acceso explícito al zoom para usarlo con un dedo o tecnología de asistencia.
class MessagingChatZoomButton extends StatelessWidget {
  const MessagingChatZoomButton({super.key});

  @override
  Widget build(BuildContext context) {
    final zoom = _ChatZoomScope.of(context);
    if (zoom == null) return const SizedBox.shrink();
    return PopupMenuButton<double>(
      tooltip: 'Zoom del chat · ${(zoom.value * 100).round()} %',
      icon: const Icon(Icons.zoom_in_rounded, size: 21),
      initialValue: zoom.value,
      onSelected: (value) => zoom.value = value,
      itemBuilder: (_) => [
        for (final scale in [0.5, 0.75, 1.0, 1.25, 1.5, 2.0, 3.0, 4.0, 5.0])
          PopupMenuItem(
            value: scale,
            child: Text('${(scale * 100).round()} %'),
          ),
      ],
    );
  }
}
