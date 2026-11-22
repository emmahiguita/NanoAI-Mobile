// nano_thinking_orb.dart — Widget autónomo de Thinking Orbs.
// QUÉ HACE: Muestra el indicador punteado de razonamiento de IA para estados de carga y procesamiento.
// CÓMO FUNCIONA: AnimationController cíclico, gestión de ciclo de vida en segundo plano y accesibilidad semántica.
// POR QUÉ: Reemplaza spinners mecánicos por el componente característico de AI Agent de Libraries.dev (< 110 líneas).
library;

import 'package:flutter/material.dart';
import 'nano_thinking_orb_painter.dart';
import 'nano_thinking_orb_theme.dart';

class NanoThinkingOrb extends StatefulWidget {
  final NanoOrbState state;
  final double size;
  final String? semanticLabel;

  const NanoThinkingOrb({
    super.key,
    this.state = NanoOrbState.thinking,
    this.size = 28.0,
    this.semanticLabel,
  });

  @override
  State<NanoThinkingOrb> createState() => _NanoThinkingOrbState();
}

class _NanoThinkingOrbState extends State<NanoThinkingOrb>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _controller;
  bool _isForeground = true;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    WidgetsBinding.instance.addObserver(this);
  }

  /// Sincroniza el Ticker con el ajuste de accesibilidad del sistema para evitar
  /// consumo continuo de CPU/batería cuando "Reducir movimiento" está activo.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _syncTicker();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isForeground = state == AppLifecycleState.resumed;
    _syncTicker();
  }

  /// Único punto de control del AnimationController: arranca solo en primer plano
  /// y con animaciones habilitadas; en cualquier otro estado detiene el Ticker.
  void _syncTicker() {
    final shouldRun = _isForeground && !_reduceMotion;
    if (shouldRun) {
      if (!_controller.isAnimating) _controller.repeat();
    } else if (_controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final theme = NanoOrbTheme.forState(widget.state);

    return Semantics(
      label: widget.semanticLabel ?? 'AI Agent ${widget.state.name}',
      child: RepaintBoundary(
        child: SizedBox(
          width: widget.size,
          height: widget.size,
          child: disableAnim
              ? CustomPaint(
                  painter: NanoThinkingOrbPainter(animationValue: 0.5, theme: theme),
                )
              : AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) => CustomPaint(
                    painter: NanoThinkingOrbPainter(
                      animationValue: _controller.value,
                      theme: theme,
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}
