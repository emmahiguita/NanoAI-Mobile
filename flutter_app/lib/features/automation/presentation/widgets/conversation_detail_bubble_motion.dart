import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/nano_motion.dart';

/// [ConversationBubbleMotion] — Animación 'Soft Spring Reveal' de llegada para burbujas de chat.
// QUÉ HACE: Aplica una transición elástica amortiguada (280ms) con elevación +10px y opacidad 0->1.
// CÓMO FUNCIONA: Mantiene un registro de eventos vistos para animar ÚNICAMENTE mensajes nuevos y no en scroll.
// POR QUÉ: Otorga una sensación nativa fluida de 120 FPS sin consumo extra de CPU/GPU al desplazarse.
class ConversationBubbleMotion extends StatefulWidget {
  final Widget child;
  final String eventId;
  final bool isInbound;
  final bool enableMotion;

  const ConversationBubbleMotion({
    super.key,
    required this.child,
    required this.eventId,
    required this.isInbound,
    this.enableMotion = true,
  });

  static final Set<String> _animatedEventIds = <String>{};

  /// Limpia los eventos animados cuando se cambia de conversación.
  static void clearCache() => _animatedEventIds.clear();

  @override
  State<ConversationBubbleMotion> createState() =>
      _ConversationBubbleMotionState();
}

class _ConversationBubbleMotionState extends State<ConversationBubbleMotion>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;
  late final Animation<double> _scale;
  late final bool _shouldAnimate;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );

    final curved = CurvedAnimation(
      parent: _controller,
      curve: NanoMotionCurves.glassSpring,
    );

    _opacity = Tween<double>(begin: 0.0, end: 1.0).animate(curved);
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.035),
      end: Offset.zero,
    ).animate(curved);
    _scale = Tween<double>(begin: 0.985, end: 1.0).animate(curved);

    final isAlreadySeen = widget.eventId.isNotEmpty &&
        ConversationBubbleMotion._animatedEventIds.contains(widget.eventId);

    _shouldAnimate = widget.enableMotion && !isAlreadySeen;

    if (_shouldAnimate) {
      if (widget.eventId.isNotEmpty) {
        ConversationBubbleMotion._animatedEventIds.add(widget.eventId);
      }
      _controller.forward();
    } else {
      _controller.value = 1.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (NanoMotion.reduceMotion(context) || !_shouldAnimate) {
      return widget.child;
    }

    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(
        position: _slide,
        child: ScaleTransition(
          scale: _scale,
          alignment: widget.isInbound
              ? Alignment.bottomLeft
              : Alignment.bottomRight,
          child: widget.child,
        ),
      ),
    );
  }
}
