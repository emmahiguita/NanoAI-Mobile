import 'package:flutter/material.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/features/desktop/presentation/widgets/desktop_overlay_auto_hide.dart';
import 'package:nanoai/features/desktop/presentation/widgets/desktop_overlay_stack.dart';
import 'package:nanoai/features/desktop/presentation/widgets/desktop_stream_chrome.dart';

/// Superposición estética flotante para el escritorio remoto Nano Linux.
///
/// Soporta Vertical y Horizontal respetando muescas/safe areas y movimiento
/// reducido, unificando botón hamburguesa, barra en píldora y dock retráctil.
class DesktopControlsOverlay extends StatefulWidget {
  final NanoColors colors;
  final String status;
  final bool connected;
  final bool busy;
  final DesktopPointerMode pointerMode;
  final DesktopWindowMode windowMode;
  final DesktopFitMode fitMode;
  final bool keyboardVisible;
  final double zoom;
  final bool isLandscape;
  final VoidCallback onBack;
  final VoidCallback onHelp;
  final VoidCallback onRefresh;
  final VoidCallback? onFullscreen;
  final VoidCallback? onRotate;
  final VoidCallback? onMinimize;
  final VoidCallback? onWindowModeToggle;
  final VoidCallback? onAspectModeToggle;
  final VoidCallback? onZoomIn;
  final VoidCallback onTouch;
  final VoidCallback? onPan;
  final VoidCallback onTrackpad;
  final VoidCallback onKeyboard;
  final VoidCallback onZoom;
  final VoidCallback? onCommands;
  final VoidCallback onApps;
  final VoidCallback onMore;
  final ValueChanged<String>? onLaunchApp;

  const DesktopControlsOverlay({
    super.key,
    required this.colors,
    required this.status,
    required this.connected,
    required this.busy,
    required this.pointerMode,
    this.windowMode = DesktopWindowMode.normal,
    this.fitMode = DesktopFitMode.fit,
    required this.keyboardVisible,
    required this.zoom,
    required this.isLandscape,
    required this.onBack,
    required this.onHelp,
    required this.onRefresh,
    this.onFullscreen,
    this.onRotate,
    this.onMinimize,
    this.onWindowModeToggle,
    this.onAspectModeToggle,
    this.onZoomIn,
    required this.onTouch,
    this.onPan,
    required this.onTrackpad,
    required this.onKeyboard,
    required this.onZoom,
    this.onCommands,
    required this.onApps,
    required this.onMore,
    this.onLaunchApp,
  });

  @override
  State<DesktopControlsOverlay> createState() => _DesktopControlsOverlayState();
}

class _DesktopControlsOverlayState extends State<DesktopControlsOverlay> {
  final _autoHide = DesktopOverlayAutoHideController();

  bool get _isExpanded => widget.windowMode == DesktopWindowMode.expanded;

  @override
  void initState() {
    super.initState();
    _scheduleHide();
  }

  @override
  void didUpdateWidget(DesktopControlsOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.connected && !oldWidget.connected) _scheduleHide();
    if (widget.windowMode != oldWidget.windowMode) {
      if (_isExpanded) {
        _scheduleHide();
      } else {
        _autoHide.forceVisible();
      }
    }
  }

  @override
  void dispose() {
    _autoHide.dispose();
    super.dispose();
  }

  void _scheduleHide() => _autoHide.scheduleAutoHide(
    connected: widget.connected,
    isExpanded: _isExpanded,
    keyboardVisible: widget.keyboardVisible,
  );

  @override
  Widget build(BuildContext context) => DesktopOverlayStack(
    overlay: widget,
    autoHide: _autoHide,
    onScheduleHide: _scheduleHide,
  );
}
