import 'package:flutter/material.dart';

/// Delega animación lateral, scrim, foco y gestos al controlador Material de Flutter.
/// El proveedor conserva el modo; este widget coordina únicamente el panel visible.
class NanoMaterialDrawerHost extends StatefulWidget {
  const NanoMaterialDrawerHost({
    super.key,
    required this.open,
    required this.fromRight,
    required this.onChanged,
    required this.child,
  });
  final bool open, fromRight;
  final ValueChanged<bool> onChanged;
  final Widget child;
  @override
  State<NanoMaterialDrawerHost> createState() => _NanoMaterialDrawerHostState();
}

class _NanoMaterialDrawerHostState extends State<NanoMaterialDrawerHost> {
  final _key = GlobalKey<DrawerControllerState>();
  final _focus = FocusScopeNode(
    debugLabel: 'Nano drawer modal',
    traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
  );
  bool _nativeOpen = false;
  bool _scheduled = false;

  /// Espera al primer montaje del controlador antes de iniciar la apertura.
  @override
  void initState() {
    super.initState();
    _scheduleSync();
  }

  /// Un gesto nativo no se reinicia al sincronizar su mismo estado con Riverpod.
  @override
  void didUpdateWidget(covariant NanoMaterialDrawerHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.open != _nativeOpen) _scheduleSync();
  }

  /// Agrupa cambios rápidos y usa siempre el último destino de apertura solicitado.
  void _scheduleSync() {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted || widget.open == _nativeOpen) return;
      final controller = _key.currentState;
      if (controller == null) return;
      widget.open ? controller.open() : controller.close();
    });
  }

  /// Refleja la transición nativa sin convertir el drawer en barra inferior.
  void _changed(bool open) {
    _nativeOpen = open;
    if (open) {
      // Fuera de ModalRoute, el controlador nativo no toma el foco por sí solo.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.open) _focus.requestFocus();
      });
      WidgetsBinding.instance.ensureVisualUpdate();
    } else {
      _focus.unfocus();
    }
    if (open != widget.open) widget.onChanged(open);
  }

  /// Libera el ámbito de foco propio junto con los recursos del controlador hijo.
  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  /// Mantiene vivo el controlador durante la salida; Flutter libera sus recursos.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // El proveedor guarda lado físico; Material resuelve start/end según el idioma.
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return FocusScope(
      node: _focus,
      canRequestFocus: widget.open,
      child: DrawerController(
        key: _key,
        alignment: widget.fromRight != isRtl
            ? DrawerAlignment.end
            : DrawerAlignment.start,
        isDrawerOpen: MediaQuery.disableAnimationsOf(context) && widget.open,
        enableOpenDragGesture: false,
        drawerCallback: _changed,
        scrimColor: theme.colorScheme.scrim.withValues(
          alpha: theme.brightness == Brightness.dark ? 0.28 : 0.12,
        ),
        child: widget.child,
      ),
    );
  }
}
