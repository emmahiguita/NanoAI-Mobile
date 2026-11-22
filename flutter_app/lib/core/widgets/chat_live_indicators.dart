// chat_live_indicators.dart — Indicadores animados del flujo de mensajes del Chat.
// QUÉ HACE: Provee entrada suave de mensajes, cursor de escritura y puntos de pensamiento.
// CÓMO FUNCIONA: Sincroniza tickers con MediaQuery.disableAnimationsOf y TickerMode para no
//                consumir CPU/batería fuera de pantalla ni en modo movimiento reducido.
// POR QUÉ: Extraído de live_animations.dart para mantener archivos < 200 líneas y corregir
//          tickers activos sin pausa en accesibilidad.
import 'package:flutter/material.dart';

import '../theme/design_tokens.dart';
import '../theme/nano_motion.dart';

/// Entrada fade + desplazamiento sutil de un mensaje nuevo del chat.
///
/// Usar con `key: ValueKey(message.id)` en el padre. Cuando [animate] es `false`
/// (por ejemplo, al convertir un `StreamingBubble` ya visible en `MessageBubble`)
/// se omite el fade para evitar parpadeo sobre texto recién leído.
class AnimatedMessageEntry extends StatelessWidget {
  const AnimatedMessageEntry({
    super.key,
    required this.child,
    required this.isUser,
    this.animate = true,
  });

  final Widget child;
  final bool isUser;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (!animate || reduceMotion) return child;

    final startDy = isUser ? 8.0 : 6.0;
    return RepaintBoundary(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.0, end: 1.0),
        duration: NanoMotionDurations.standard,
        curve: NanoMotionCurves.standardDecel,
        builder: (context, value, content) => Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, startDy * (1.0 - value)),
            child: content,
          ),
        ),
        child: child,
      ),
    );
  }
}

/// Cursor respirando al final del texto durante la generación en streaming.
///
/// Detiene su `AnimationController` cuando el sistema solicita movimiento reducido
/// o la vista queda fuera de pantalla (`TickerMode.of(context) == false`).
class StreamingCursor extends StatefulWidget {
  const StreamingCursor({super.key});

  @override
  State<StreamingCursor> createState() => _StreamingCursorState();
}

class _StreamingCursorState extends State<StreamingCursor>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 680),
    );
    _opacity = CurvedAnimation(parent: _controller, curve: Curves.easeInOut);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    final shouldRun = !_reduceMotion && TickerMode.of(context);
    if (shouldRun && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!shouldRun && _controller.isAnimating) {
      _controller.stop();
      _controller.value = 1.0;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_reduceMotion) return const _CursorShape();
    return RepaintBoundary(
      child: FadeTransition(opacity: _opacity, child: const _CursorShape()),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}

class _CursorShape extends StatelessWidget {
  const _CursorShape();

  @override
  Widget build(BuildContext context) {
    final cursor = Theme.of(
      context,
    ).extension<NanoThemeExtension>()!.colors.success;

    return Container(
      width: 3,
      height: 17,
      margin: const EdgeInsets.only(left: 3),
      decoration: BoxDecoration(
        color: cursor,
        borderRadius: BorderRadius.circular(3),
        boxShadow: [
          BoxShadow(color: cursor.withValues(alpha: 0.55), blurRadius: 7),
        ],
      ),
    );
  }
}

/// Indicador de "pensando" con tres puntos en onda mientras llegan tokens.
///
/// Pausa el ticker automáticamente con movimiento reducido o vista inactiva.
class ThinkingIndicator extends StatefulWidget {
  const ThinkingIndicator({super.key});

  @override
  State<ThinkingIndicator> createState() => _ThinkingIndicatorState();
}

class _ThinkingIndicatorState extends State<ThinkingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1050),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    final shouldRun = !_reduceMotion && TickerMode.of(context);
    if (shouldRun && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!shouldRun && _controller.isAnimating) {
      _controller.stop();
      _controller.value = 0.0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<NanoThemeExtension>()!.colors;

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(3, (index) {
              final phase = (_controller.value - index * 0.16) % 1.0;
              final wave = _reduceMotion
                  ? 0.5
                  : (1 - (phase * 2 - 1).abs()).clamp(0.0, 1.0);

              return Container(
                width: 7,
                height: 7,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                transform: Matrix4.translationValues(0, -3 * wave, 0),
                decoration: BoxDecoration(
                  color: Color.lerp(
                    colors.onSurface.withValues(alpha: 0.32),
                    colors.success,
                    wave,
                  ),
                  shape: BoxShape.circle,
                ),
              );
            }),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}
