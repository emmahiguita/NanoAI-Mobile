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
        final double panelWidth =
            (isLandscape
                    ? (w * 0.84).clamp(320.0, 640.0)
                    : (w - 24).clamp(0.0, 368.0))
                .toDouble();
        final keyboardInset =
            View.of(context).viewInsets.bottom / media.devicePixelRatio;
        // NanoDockViewport ya descuenta el teclado de box.maxHeight; evita doble resta.
        final viewportAlreadyInset =
            keyboardInset > 0 && (window.height - h) >= (keyboardInset * 0.5);
        final safeTop = expanded
            ? media.padding.top + (isLandscape ? 8.0 : 10.0)
            : media.padding.top + (isLandscape ? 16.0 : kToolbarHeight + 48.0);
        final dockConsumed = NanoShellBarScope.isConsumed(context);
        final safeBottom = expanded
            ? (keyboardInset > 0
                  ? (viewportAlreadyInset ? 8.0 : keyboardInset + 8.0)
                  : (dockConsumed ? 16.0 : media.padding.bottom + 16.0))
            : (dockConsumed ? 16.0 : media.padding.bottom + 16.0);
        final double maxPanelHeight = (h - safeTop - safeBottom)
            .clamp(isLandscape ? 150.0 : 160.0, isLandscape ? 320.0 : 420.0)
            .toDouble();

        final maxOrbX = (w - orbSize - 12).clamp(0.0, w).toDouble();
        final maxOrbY = (h - orbSize - 12).clamp(0.0, h).toDouble();
        final minY = safeTop.clamp(0.0, maxOrbY);
        final effectiveMaxOrbY = (h - orbSize - safeBottom).clamp(minY, maxOrbY);

        // Antes del primer arrastre del usuario, ancla el orbe al borde derecho seguro
        // para que nunca flote en medio de tarjetas ni sobre el dock inferior.
        final orbX = _hasUserPositioned
            ? position.dx.clamp(maxOrbX < 12 ? maxOrbX : 12.0, maxOrbX).toDouble()
            : maxOrbX;
        final orbY = _hasUserPositioned
            ? position.dy.clamp(minY, effectiveMaxOrbY).toDouble()
            : (effectiveMaxOrbY - 12.0).clamp(minY, effectiveMaxOrbY).toDouble();
        final panelX = ((w - panelWidth) / 2)
            .clamp(12.0, (w - panelWidth - 12).clamp(12.0, w))
            .toDouble();
        final panelTop = (media.padding.top + (isLandscape ? 8.0 : 10.0))
            .clamp(0.0, h)
            .toDouble();

        final orbFade = reduce ? Duration.zero : const Duration(milliseconds: 140);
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
                      if (View.of(context).viewInsets.bottom > 0) {
                        FocusManager.instance.primaryFocus?.unfocus();
                      } else {
                        _collapsePanel();
                      }
                    },
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            // Orbe independiente: conserva su posición exacta y se atenúa al abrir el panel
            // sin estirar el panel desde 76 dp (evita overflows transitorios en filas).
            AnimatedPositioned(
              duration: reduce || _dragging || _snapAnimation != null
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              left: orbX,
              top: orbY,
              width: orbSize,
              height: orbSize,
              child: IgnorePointer(
                ignoring: expanded,
                child: AnimatedOpacity(
                  duration: orbFade,
                  opacity: expanded ? 0.0 : _opacity,
                  child: AnimatedScale(
                    scale: expanded ? 0.85 : 1.0,
                    duration: orbFade,
                    curve: Curves.easeOutCubic,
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
                          if (!_hasUserPositioned) position = Offset(orbX, orbY);
                          _hasUserPositioned = true;
                          _dragging = true;
                        });
                      },
                      onPanCancel: () => setState(() => _dragging = false),
                      onPanUpdate: (d) => setState(() {
                        position = Offset(
                          (position.dx + d.delta.dx).clamp(0.0, maxOrbX),
                          (position.dy + d.delta.dy).clamp(minY, effectiveMaxOrbY),
                        );
                      }),
                      onPanEnd: (_) => _handlePanEnd(
                        w, maxOrbX, maxOrbY, orbSize, minY, effectiveMaxOrbY,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // Panel siempre a su ancho final y altura autoajustable (sin caja muerta inferior).
            Positioned(
              left: panelX,
              top: panelTop,
              width: panelWidth,
              child: NanoAssistantPanelTransition(
                expanded: expanded,
                maxHeight: maxPanelHeight,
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
