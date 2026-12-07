// desktop_pip_view.dart — Ventana flotante PiP arrastrable para el escritorio remoto Linux (VNC).
//
// QUÉ HACE:
// Presenta una miniatura interactiva en vivo del framebuffer Xvnc cuando el usuario minimiza la sesión
// remota, adhiriéndose magnéticamente a los bordes laterales y respetando el dock inferior.
//
// CÓMO FUNCIONA:
// Calcula límites dinámicos con `MediaQuery.paddingOf(context)` y delega la decoración visual a
// `desktop_pip_chrome.part.dart` para mantener cada archivo bajo 199 líneas (SRP).
//
// POR QUÉ EXISTE:
// Permite supervisar procesos gráficos Linux en ventana chiquita sin solapar controles de navegación.
library;

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nanoai/core/theme/design_tokens.dart';

part 'desktop_pip_chrome.part.dart';

/// Ventana interactiva Picture-in-Picture para el modo minimizado de Nano Desktop.
class DesktopPipView extends StatefulWidget {
  final ui.Image? frame;
  final Size screenSize;
  final VoidCallback onRestore;
  final VoidCallback onClose;
  final NanoColors colors;

  const DesktopPipView({
    super.key,
    required this.frame,
    required this.screenSize,
    required this.onRestore,
    required this.onClose,
    required this.colors,
  });

  @override
  State<DesktopPipView> createState() => _DesktopPipViewState();
}

class _DesktopPipViewState extends State<DesktopPipView> {
  static const double _pipWidth = 156.0;
  static const double _pipHeight = 102.0;

  late Offset _offset;
  bool _isDragging = false;

  @override
  void initState() {
    super.initState();
    _offset = Offset(
      (widget.screenSize.width - _pipWidth - 16).clamp(12.0, double.infinity),
      (widget.screenSize.height - _pipHeight - 112).clamp(48.0, double.infinity),
    );
  }

  @override
  void didUpdateWidget(DesktopPipView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.screenSize != oldWidget.screenSize) {
      final maxX = (widget.screenSize.width - _pipWidth - 12).clamp(12.0, double.infinity);
      final maxY = (widget.screenSize.height - _pipHeight - 96).clamp(48.0, double.infinity);
      _offset = Offset(_offset.dx.clamp(12.0, maxX), _offset.dy.clamp(48.0, maxY));
    }
  }

  void _snapToEdges(EdgeInsets padding) {
    final minY = (padding.top + 12.0).clamp(12.0, 120.0);
    final maxX = (widget.screenSize.width - _pipWidth - 12).clamp(12.0, double.infinity);
    final maxY = (widget.screenSize.height - _pipHeight - padding.bottom - 96).clamp(minY, double.infinity);
    final clampedX = _offset.dx.clamp(12.0, maxX);
    final targetX = clampedX < widget.screenSize.width / 2 ? 12.0 : maxX;
    final targetY = _offset.dy.clamp(minY, maxY);
    setState(() {
      _offset = Offset(targetX, targetY);
      _isDragging = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final minY = (padding.top + 12.0).clamp(12.0, 120.0);
    final maxX = (widget.screenSize.width - _pipWidth - 8).clamp(8.0, double.infinity);
    final maxY = (widget.screenSize.height - _pipHeight - padding.bottom - 92).clamp(minY, double.infinity);

    return AnimatedPositioned(
      duration: _isDragging ? Duration.zero : const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      left: _offset.dx.clamp(8.0, maxX),
      top: _offset.dy.clamp(minY, maxY),
      width: _pipWidth,
      height: _pipHeight,
      child: GestureDetector(
        onPanStart: (_) => setState(() => _isDragging = true),
        onPanUpdate: (details) => setState(() {
          _offset = Offset(
            (_offset.dx + details.delta.dx).clamp(8.0, maxX),
            (_offset.dy + details.delta.dy).clamp(minY, maxY),
          );
        }),
        onPanEnd: (_) => _snapToEdges(padding),
        onTap: () {
          HapticFeedback.selectionClick();
          widget.onRestore();
        },
        child: _DesktopPipCardChrome(
          frame: widget.frame,
          accent: widget.colors.accent,
          onClose: widget.onClose,
        ),
      ),
    );
  }
}
