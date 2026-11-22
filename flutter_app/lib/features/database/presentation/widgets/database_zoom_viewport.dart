// database_zoom_viewport.dart
//
// QUÉ HACE:
// Provee zoom continuo con dos dedos (pellizcar para ampliar o reducir vista)
// para el Estudio de Base de Datos en Terminal, replicando el zoom libre del
// navegador de NanoAI.
//
// CÓMO FUNCIONA:
// - Escucha punteros táctiles con Listener translúcido sin bloquear el scroll
//   de tablas, pestañas ni gráficas con un dedo.
// - Con 2 dedos en pantalla, calcula la distancia relativa en tiempo real y
//   ajusta la escala entre 25% (0.25) y 300% (3.0).
// - Adapta el lienzo lógico (W / scale, H / scale) dentro de FittedBox para que
//   al reducir el zoom quepan más columnas, filas y tarjetas en pantalla.

library;

import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'database_zoom_controller.dart';

/// Lienzo interactivo que aplica zoom con dos dedos al área de datos.
class DatabaseZoomViewport extends StatefulWidget {
  final DatabaseZoomController controller;
  final NanoColors colors;
  final Widget child;

  const DatabaseZoomViewport({
    super.key,
    required this.controller,
    required this.colors,
    required this.child,
  });

  @override
  State<DatabaseZoomViewport> createState() => _DatabaseZoomViewportState();
}

class _DatabaseZoomViewportState extends State<DatabaseZoomViewport> {
  final Map<int, Offset> _touches = <int, Offset>{};
  double? _startDistance;
  double _startZoom = DatabaseZoomController.normal;
  bool _badgeVisible = false;
  Timer? _badgeTimer;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_showBadge);
  }

  @override
  void didUpdateWidget(covariant DatabaseZoomViewport oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller.removeListener(_showBadge);
      widget.controller.addListener(_showBadge);
    }
  }

  @override
  void dispose() {
    _badgeTimer?.cancel();
    widget.controller.removeListener(_showBadge);
    super.dispose();
  }

  void _showBadge() {
    if (!mounted) return;
    setState(() => _badgeVisible = true);
    _badgeTimer?.cancel();
    _badgeTimer = Timer(const Duration(milliseconds: 1100), () {
      if (mounted) setState(() => _badgeVisible = false);
    });
  }

  double get _distance =>
      (_touches.values.first - _touches.values.last).distance;

  void _syncPinch() {
    _startDistance = _touches.length == 2 && _distance >= 12.0 ? _distance : null;
    _startZoom = widget.controller.value;
  }

  void _onMove(PointerMoveEvent event) {
    if (!_touches.containsKey(event.pointer)) return;
    _touches[event.pointer] = event.position;
    final start = _startDistance;
    if (_touches.length == 2 && start != null && start >= 12.0) {
      widget.controller.setZoom(_startZoom * (_distance / start));
    }
  }

  void _onEnd(PointerEvent event) {
    _touches.remove(event.pointer);
    _syncPinch();
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (e) {
      _touches[e.pointer] = e.position;
      _syncPinch();
    },
    onPointerMove: _onMove,
    onPointerUp: _onEnd,
    onPointerCancel: _onEnd,
    child: ValueListenableBuilder<double>(
      valueListenable: widget.controller,
      builder: (context, zoom, _) => Stack(
        fit: StackFit.expand,
        children: [
          _buildScaled(zoom),
          if (_badgeVisible)
            Positioned(
              top: 10,
              right: 12,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: widget.colors.surface.withValues(alpha: 0.94),
                    border: Border.all(
                      color: widget.colors.outlineVariant.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    child: Text(
                      'ZOOM ${(zoom * 100).round()}%',
                      style: TextStyle(
                        fontFamily: 'JetBrainsMono',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: widget.colors.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );

  Widget _buildScaled(double zoom) {
    if ((zoom - 1.0).abs() < 0.01) return widget.child;
    return LayoutBuilder(
      builder: (context, c) {
        if (!c.maxWidth.isFinite || !c.maxHeight.isFinite || c.maxWidth <= 0) {
          return widget.child;
        }
        final logicalW = math.max(c.maxWidth / zoom, math.min(c.maxWidth, 340.0));
        final logicalH = math.max(c.maxHeight / zoom, math.min(c.maxHeight, 240.0));
        final paintedW = logicalW * zoom;
        final box = SizedBox(
          width: paintedW,
          height: logicalH * zoom,
          child: FittedBox(
            fit: BoxFit.fill,
            alignment: Alignment.topLeft,
            child: SizedBox(width: logicalW, height: logicalH, child: widget.child),
          ),
        );
        return paintedW > c.maxWidth + 1.0
            ? SingleChildScrollView(scrollDirection: Axis.horizontal, child: box)
            : box;
      },
    );
  }
}
