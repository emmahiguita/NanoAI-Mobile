import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nanoai/core/providers/app_providers.dart';
import 'package:nanoai/core/services/package_service.dart';
import 'package:nanoai/core/services/rootfs_manager.dart';
import 'package:nanoai/core/theme/design_tokens.dart';
import 'package:nanoai/core/widgets/nano_ambient_background.dart';
import 'package:nanoai/features/desktop/presentation/widgets/desktop_controls_overlay.dart';
import 'package:nanoai/features/desktop/presentation/widgets/desktop_pip_view.dart';
import 'package:nanoai/features/desktop/presentation/widgets/desktop_sheets.dart';
import 'package:nanoai/features/desktop/presentation/widgets/desktop_stream_chrome.dart';

import 'vnc/vnc_canvas_view.dart';
import 'vnc/vnc_connection_helper.dart';
import 'vnc/vnc_gesture_controller.dart';
import 'vnc/vnc_help_overlay.dart';
import 'vnc/vnc_keyboard_bar.dart';
import 'vnc/vnc_keyboard_controller.dart';
import 'vnc/vnc_session_controller.dart';
import 'vnc/vnc_status_views.dart';

/// Espacio de trabajo remoto Linux (RFB 3.8 / Xvnc) edge-to-edge para móvil.
class VncScreen extends ConsumerStatefulWidget {
  final int port;
  const VncScreen({super.key, this.port = 5901});

  @override
  ConsumerState<VncScreen> createState() => _VncScreenState();
}

class _VncScreenState extends ConsumerState<VncScreen> {
  final VncGestureController _gestures = VncGestureController();
  final VncKeyboardController _kb = VncKeyboardController();
  late final VncSessionController _session;

  bool _showKeyboard = false;
  bool _showHelp = false;
  DesktopWindowMode _windowMode = DesktopWindowMode.normal;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    _session = VncSessionController(
      port: widget.port,
      rootfs: RootfsManager.instance,
      pkg: const PackageService(),
      loadPassword: () async {
        await ref.read(settingsProvider.notifier).init();
        return ref.read(settingsProvider).vncPassword;
      },
      onFirstFrameSize: (w, h) => _gestures.cursorFb = Offset(w / 2, h / 2),
      onConnectedSuccess: _onSessionConnected,
    )..addListener(() { if (mounted) setState(() {}); });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(settingsProvider.notifier).setDesktopMobileMode(true);
    });
    _session.connect();
  }

  @override
  void dispose() {
    _session.dispose();
    _gestures.dispose();
    _kb.dispose();
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    super.dispose();
  }

  void _onSessionConnected() {
    _enterImmersive();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final mismatch = VncConnectionHelper.hasFramebufferMismatch(
        _session.client, MediaQuery.sizeOf(context), MediaQuery.devicePixelRatioOf(context),
      );
      if (mismatch) {
        _session.adaptToViewArea();
      } else {
        _session.adaptCount = 0;
        Future.delayed(const Duration(milliseconds: 1000), () {
          if (mounted && _session.connected) _kb.typeString(_session.client, 'nano-info\n');
        });
      }
    });
  }

  void _exitDesktop() {
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/desktop');
    }
  }

  void _enterImmersive() {
    if (mounted) SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }
  void _toggleOrientation() {
    final isLandscape = MediaQuery.orientationOf(context) == Orientation.landscape;
    SystemChrome.setPreferredOrientations(isLandscape
        ? [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]
        : [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    _enterImmersive();
    HapticFeedback.lightImpact();
  }

  void _toggleKeyboard() {
    setState(() => _showKeyboard = !_showKeyboard);
    if (_showKeyboard) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      _kb.focusNode.requestFocus();
    } else {
      _kb.focusNode.unfocus();
      _kb.clearBuffer();
      if (_session.connected) _enterImmersive();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = NanoThemeExtension.of(context).colors;
    final isLandscape = MediaQuery.orientationOf(context) == Orientation.landscape;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) { if (!didPop) _exitDesktop(); },
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            const Positioned.fill(child: NanoAmbientBackground()),
            Positioned.fill(
              child: LayoutBuilder(builder: (_, constraints) {
                final ws = Size(constraints.maxWidth, constraints.maxHeight);
                if (_windowMode == DesktopWindowMode.minimized) {
                  return Stack(children: [
                    VncMinimizedPlaceholder(colors: colors, onRestore: () => setState(() => _windowMode = DesktopWindowMode.normal)),
                    DesktopPipView(frame: _session.frame, screenSize: ws, colors: colors, onRestore: () => setState(() => _windowMode = DesktopWindowMode.normal), onClose: _exitDesktop),
                  ]);
                }
                return VncCanvasView(
                  colors: colors, widgetSize: ws, busy: _session.busy,
                  waitingFirstFrame: _session.initialized && _session.connState == VncConnState.connected && _session.frame == null,
                  connected: _session.connected, frame: _session.frame, status: _session.status, detail: _session.detail,
                  fbWidth: _session.fbWidth, fbHeight: _session.fbHeight,
                  fitScale: _gestures.fitScale(ws, _session.fbWidth, _session.fbHeight, _session.initialized),
                  zoom: _gestures.zoom, panFb: _gestures.panFb, cursorFb: _gestures.cursorFb,
                  windowMode: _windowMode, pointerMode: _gestures.pointerMode,
                  onRetry: _session.resetAndConnect,
                  onScaleStart: (d) => _gestures.onScaleStart(d, ws, _session.client, _session.fbWidth, _session.fbHeight, _session.initialized),
                  onScaleUpdate: (d) => _gestures.onScaleUpdate(d, ws, _session.client, _session.fbWidth, _session.fbHeight, _session.initialized, () => setState(() {})),
                  onScaleEnd: (_) => _gestures.onScaleEnd(_session.client),
                );
              }),
            ),
            if (_showKeyboard && _session.connected && _windowMode != DesktopWindowMode.minimized)
              Positioned(
                left: 0, right: 0, bottom: MediaQuery.of(context).viewInsets.bottom,
                child: VncKeyboardBar(
                  colors: colors, isLandscape: isLandscape, client: _session.client, kb: _kb,
                  onToggleCtrl: () { setState(() => _kb.ctrlSticky = !_kb.ctrlSticky); _session.client?.sendKeyEvent(0xFFE3, _kb.ctrlSticky); },
                  onToggleAlt: () { setState(() => _kb.altSticky = !_kb.altSticky); _session.client?.sendKeyEvent(0xFFE9, _kb.altSticky); },
                  onToggleShift: () { setState(() => _kb.shiftSticky = !_kb.shiftSticky); _session.client?.sendKeyEvent(0xFFE1, _kb.shiftSticky); },
                  onToggleSuper: () { setState(() => _kb.superSticky = !_kb.superSticky); _session.client?.sendKeyEvent(0xFFEB, _kb.superSticky); },
                  onHideKeyboard: _toggleKeyboard,
                ),
              ),
            if (_session.connected && _session.frame != null && _windowMode != DesktopWindowMode.minimized)
              Positioned.fill(child: _buildControlsOverlay(colors, isLandscape)),
            if (_showHelp) Positioned.fill(child: VncHelpOverlay(onDismiss: () => setState(() => _showHelp = false))),
          ],
        ),
      ),
    );
  }

  Widget _buildControlsOverlay(NanoColors colors, bool isLandscape) => DesktopControlsOverlay(
        colors: colors, status: _session.status, connected: _session.connected, busy: _session.busy,
        pointerMode: _gestures.pointerMode, windowMode: _windowMode, fitMode: _gestures.fitMode,
        keyboardVisible: _showKeyboard, zoom: _gestures.zoom, isLandscape: isLandscape,
        onBack: _exitDesktop, onHelp: () => setState(() => _showHelp = true), onRefresh: _session.resetAndConnect,
        onFullscreen: () { setState(() => _windowMode = _windowMode == DesktopWindowMode.expanded ? DesktopWindowMode.normal : DesktopWindowMode.expanded); _enterImmersive(); },
        onWindowModeToggle: () { setState(() => _windowMode = DesktopWindowMode.values[(_windowMode.index + 1) % DesktopWindowMode.values.length]); _enterImmersive(); },
        onAspectModeToggle: () { setState(() { _gestures.fitMode = DesktopFitMode.values[(_gestures.fitMode.index + 1) % DesktopFitMode.values.length]; _gestures.panFb = Offset.zero; }); HapticFeedback.lightImpact(); },
        onZoomIn: () => setState(() { _gestures.zoom = _gestures.zoom >= 3.5 ? 1.0 : (_gestures.zoom + 0.35).clamp(VncGestureController.minZoom, VncGestureController.maxZoom); if (_gestures.zoom == 1.0) _gestures.panFb = Offset.zero; }),
        onRotate: _toggleOrientation,
        onMinimize: () { setState(() => _windowMode = DesktopWindowMode.minimized); _enterImmersive(); },
        onTouch: () => setState(() => _gestures.pointerMode = DesktopPointerMode.touch),
        onPan: () => setState(() => _gestures.pointerMode = DesktopPointerMode.pan),
        onTrackpad: () => setState(() => _gestures.pointerMode = DesktopPointerMode.trackpad),
        onKeyboard: _toggleKeyboard,
        onCommands: () => DesktopSheets.showCommandsSheet(context: context, colors: colors, onExecuteCommand: (c) { _kb.typeString(_session.client, c); _kb.sendQuickKey(_session.client, 0xFF0D); }),
        onZoom: () => DesktopSheets.showZoomSheet(
          context: context, colors: colors, currentZoom: _gestures.zoom,
          onZoomChanged: (v) => setState(() { final nz = v.clamp(VncGestureController.minZoom, VncGestureController.maxZoom); _gestures.panFb = _gestures.clampPan(_gestures.panFb * (nz / _gestures.zoom), MediaQuery.sizeOf(context), _session.fbWidth, _session.fbHeight, _session.initialized); _gestures.zoom = nz; }),
          onResetZoom: () => setState(() { _gestures.zoom = 1.0; _gestures.panFb = Offset.zero; }),
        ),
        onApps: () => DesktopSheets.showAppsSheet(context: context, colors: colors, onLaunchApp: (a) => _session.pkg.launchApp(a), onOpenHelp: () => setState(() => _showHelp = true)),
        onMore: () => DesktopSheets.showMoreSheet(
          context: context, colors: colors, status: _session.status, connected: _session.connected, fbWidth: _session.fbWidth, fbHeight: _session.fbHeight,
          onFullscreen: () => setState(() => _windowMode = _windowMode == DesktopWindowMode.expanded ? DesktopWindowMode.normal : DesktopWindowMode.expanded),
          onRotate: _toggleOrientation, onMinimize: () => setState(() => _windowMode = DesktopWindowMode.minimized),
          onReconnect: _session.resetAndConnect, onDisconnect: () { _session.client?.disconnect(); _exitDesktop(); }, onOpenHelp: () => setState(() => _showHelp = true),
        ),
      );
}
