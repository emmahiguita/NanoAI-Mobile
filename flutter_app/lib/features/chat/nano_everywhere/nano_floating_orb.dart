// nano_floating_orb.dart — Botón Búho flotante estático y liviano sin animaciones en bucle.
// QUÉ HACE: Renderiza la esfera interactiva de Búho AI con cristal limpio e imagen estática.
// CÓMO FUNCIONA: Captura gestos (tap, pan, long-press) con respuesta háptica sin turntable 3D ni halo rotatorio.
// POR QUÉ: Elimina 3 AnimationControllers y 2 Timers continuos del asistente flotante.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/widgets/glass_surface.dart';
import '../../../core/widgets/nano_owl_state.dart';
import 'nano_ai_models.dart';
import 'nano_animation_policy.dart';

class NanoFloatingOrb extends StatefulWidget {
  const NanoFloatingOrb({
    super.key,
    required this.activity,
    required this.onTap,
    required this.onDismiss,
    required this.onPanStart,
    required this.onPanUpdate,
    required this.onPanEnd,
    required this.onPanCancel,
    this.size = 76,
  });

  final NanoActivity activity;
  final VoidCallback onTap;
  final VoidCallback onDismiss;
  final GestureDragStartCallback onPanStart;
  final GestureDragUpdateCallback onPanUpdate;
  final GestureDragEndCallback onPanEnd;
  final GestureDragCancelCallback onPanCancel;
  final double size;

  @override
  State<NanoFloatingOrb> createState() => _NanoFloatingOrbState();
}

class _NanoFloatingOrbState extends State<NanoFloatingOrb>
    with NanoAnimationPolicy {
  bool _isPressed = false;

  String _staticAsset() => switch (widget.activity) {
    NanoActivity.listening => NanoOwlFrames.listening,
    NanoActivity.thinking ||
    NanoActivity.debating ||
    NanoActivity.comparing ||
    NanoActivity.acting => NanoOwlFrames.thinking,
    NanoActivity.success => NanoOwlFrames.success,
    NanoActivity.error => NanoOwlFrames.error,
    _ => NanoOwlFrames.idle,
  };

  /// Conserva respuesta táctil y gestos con superficie cristalina estática (0 % GPU en reposo).
  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final owlSize = s - 22;
    final cachePx = (owlSize * MediaQuery.devicePixelRatioOf(context))
        .round()
        .clamp(64, 256);
    return Semantics(
      label: 'Asistente Búho AI',
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _isPressed = true),
        onTapUp: (_) => setState(() => _isPressed = false),
        onTapCancel: () => setState(() => _isPressed = false),
        onTap: () {
          HapticFeedback.mediumImpact();
          widget.onTap();
        },
        onLongPress: () {
          HapticFeedback.heavyImpact();
          widget.onDismiss();
        },
        onPanStart: (details) {
          setState(() => _isPressed = true);
          widget.onPanStart(details);
        },
        onPanCancel: () {
          setState(() => _isPressed = false);
          widget.onPanCancel();
        },
        onPanUpdate: widget.onPanUpdate,
        onPanEnd: (details) {
          setState(() => _isPressed = false);
          widget.onPanEnd(details);
        },
        child: AnimatedScale(
          scale: _isPressed ? 0.94 : 1.0,
          duration: motionEnabled
              ? const Duration(milliseconds: 120)
              : Duration.zero,
          curve: Curves.easeOutCubic,
          child: GlassSurface(
            width: s,
            height: s,
            radius: s / 2,
            blur: 0,
            opacity: 0.90,
            interactive: false,
            padding: EdgeInsets.zero,
            depth: 0.6,
            borderWidth: 1.0,
            child: Center(
              child: Image.asset(
                _staticAsset(),
                width: owlSize,
                height: owlSize,
                fit: BoxFit.contain,
                gaplessPlayback: true,
                filterQuality: FilterQuality.medium,
                cacheWidth: cachePx,
                excludeFromSemantics: true,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
