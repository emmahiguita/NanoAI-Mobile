part of 'nano_floating_assistant.dart';

/// Capa visual del Búho flotante: renderizado geométrico, transiciones y límites seguros.
///
/// QUÉ HACE: Posiciona [NanoFloatingOrb] y [NanoAssistantPanel] en la zona segura.
/// CÓMO FUNCIONA: Respeta `NanoShellBarScope`, `kToolbarHeight` y bordes del viewport,
/// anclando el orbe al borde derecho hasta que el usuario lo arrastre manualmente.
/// POR QUÉ EXISTE: Evita solapamientos con el AppBar, el dock inferior y el menú del FAB.
extension _NanoFloatingAssistantView on _NanoFloatingAssistantState {
  /// Respeta el acceso integrado, los modales y el teclado conservando el editor.
  Widget buildView(BuildContext context) {
    if (!isVisible || (!expanded && !widget.showCollapsedOrb)) {
      return const SizedBox.shrink();
    }

    // El viewport puede consumir los insets: la vista mantiene el teclado real.
    MediaQuery.of(context);
    final keyboardVisible = View.of(context).viewInsets.bottom > 0;
    return ValueListenableBuilder<int>(
      valueListenable: NanoGlassWindowTracker.activeModalsCount,
      builder: (context, modals, child) {
        final hidden = modals > 0 || (keyboardVisible && !expanded);
        return Offstage(
          offstage: hidden,
          child: TickerMode(enabled: !hidden, child: child!),
        );
      },
      child: _buildAssistantLayout(context),
    );
  }

  /// Construye la geometría interactiva protegiendo las zonas del AppBar y del dock inferior.
  Widget _buildAssistantLayout(BuildContext context) {
    final media = MediaQuery.of(context);
    final window = media.size;
    final reduce = !motionEnabled;

    return LayoutBuilder(
      builder: (_, box) {
        final w = box.maxWidth.isFinite ? box.maxWidth : window.width;
        final h = box.maxHeight.isFinite ? box.maxHeight : window.height;
        final isLandscape = w > h;
        final orbSize = isLandscape ? 58.0 : 76.0;
        // En horizontal amplía el ancho útil para alojar el diseño profesional de 2 columnas.
        final double width = expanded
            ? (isLandscape
                      ? (w * 0.88).clamp(320.0, 720.0)
                      : (w - 24).clamp(0.0, 396.0))
                  .toDouble()
            : orbSize;
        final keyboardInset =
            View.of(context).viewInsets.bottom / media.devicePixelRatio;
        // NanoDockViewport ya descuenta el teclado de box.maxHeight; evita doble resta.
        final viewportAlreadyInset =
            keyboardInset > 0 && (window.height - h) >= (keyboardInset * 0.5);
        final safeTop = expanded
            ? media.padding.top + (isLandscape ? 8.0 : 12.0)
            : media.padding.top + (isLandscape ? 16.0 : kToolbarHeight + 48.0);
        final dockConsumed = NanoShellBarScope.isConsumed(context);
        final safeBottom = expanded
            ? (keyboardInset > 0
                  ? (viewportAlreadyInset ? 8.0 : keyboardInset + 8.0)
                  : (dockConsumed ? 16.0 : media.padding.bottom + 16.0))
            : (dockConsumed ? 16.0 : media.padding.bottom + 16.0);
        final double height = expanded
            ? (h - safeTop - safeBottom)
                  .clamp(isLandscape ? 170.0 : 180.0, isLandscape ? 380.0 : 540.0)
                  .toDouble()
            : orbSize;

        final maxX = (w - width - 12).clamp(0.0, w).toDouble();
        final maxY = (h - height - 12).clamp(0.0, h).toDouble();
        final minY = safeTop.clamp(0.0, maxY);
        final effectiveMaxY = (h - height - safeBottom).clamp(minY, maxY);

        // Antes del primer arrastre del usuario, ancla el orbe al borde derecho seguro
        // para que nunca flote en medio de tarjetas ni sobre el dock inferior.
        final x = expanded
            ? ((w - width) / 2).clamp(12.0, maxX).toDouble()
            : (_hasUserPositioned
                  ? position.dx.clamp(maxX < 12 ? maxX : 12.0, maxX).toDouble()
                  : maxX);
        // Ancla superior fija al expandirse: evita que el campo de texto salte
        // al abrirse el teclado y provoque toques accidentales en el fondo.
        final y = expanded
            ? minY.toDouble()
            : (_hasUserPositioned
                  ? position.dy.clamp(minY, effectiveMaxY).toDouble()
                  : (effectiveMaxY - 12.0).clamp(minY, effectiveMaxY).toDouble());

        return Stack(
          children: [
            if (expanded)
              Positioned.fill(
                child: Semantics(
                  label: 'Cerrar asistente',
                  button: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      final hasKeyboard =
                          View.of(context).viewInsets.bottom > 0;
                      if (hasKeyboard) {
                        FocusManager.instance.primaryFocus?.unfocus();
                      } else {
                        _collapsePanel();
                      }
                    },
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            // Sin ValueKey(motionEnabled): evita desmontar el panel y perder la
            // selección de herramienta cuando un popover pausa TickerMode.
            AnimatedPositioned(
              duration: reduce || _dragging || _snapAnimation != null
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              left: x,
              top: y,
              width: width,
              height: height,
              child: AnimatedOpacity(
                duration: reduce
                    ? Duration.zero
                    : const Duration(milliseconds: 200),
                opacity: expanded ? 1.0 : _opacity,
                child: Nano3dFlipTransition(
                  expanded: expanded,
                  duration: const Duration(milliseconds: 220),
                  orbChild: Center(
                    child: SizedBox(
                      width: orbSize,
                      height: orbSize,
                      child: NanoFloatingOrb(
                        size: orbSize,
                        activity: widget.controller.activity,
                        onTap: () {
                          _wakeUp();
                          setState(() => expanded = true);
                        },
                        onDismiss: _dismissAssistant,
                        onPanStart: (_) {
                          _snapController.stop();
                          _wakeUp();
                          setState(() {
                            if (!_hasUserPositioned) position = Offset(x, y);
                            _hasUserPositioned = true;
                            _dragging = true;
                          });
                        },
                        onPanCancel: () => setState(() => _dragging = false),
                        onPanUpdate: (d) => setState(() {
                          position = Offset(
                            (position.dx + d.delta.dx).clamp(0.0, maxX),
                            (position.dy + d.delta.dy).clamp(
                              minY,
                              effectiveMaxY,
                            ),
                          );
                        }),
                        onPanEnd: (_) => _handlePanEnd(
                          w,
                          maxX,
                          maxY,
                          orbSize,
                          minY,
                          effectiveMaxY,
                        ),
                      ),
                    ),
                  ),
                  panelChild: NanoAssistantPanel(
                    onDismiss: _dismissAssistant,
                    controller: widget.controller,
                    input: input,
                    audioLevel: widget.audioLevel,
                    onVoice: widget.onVoice,
                    voice: widget.voice,
                    onSpeak: widget.onSpeak,
                    onCollapse: _collapsePanel,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// Contrae el panel al orbe compacto y restaura el estado de voz y reposo.
  void _collapsePanel() {
    widget.onStopVoice?.call();
    setState(() => expanded = false);
    _wakeUp();
  }
}
