import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../theme/nano_motion.dart';
import 'nano_drawer_drop_button.dart';
import 'nano_drawer_header_scope.dart';
import 'nano_drawer_layout.dart';
import 'nano_nav_mode_provider.dart';

/// Coloca el control del Drawer en la propia cabecera de una pantalla.
class NanoDrawerHeader extends ConsumerStatefulWidget {
  const NanoDrawerHeader({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<NanoDrawerHeader> createState() => _NanoDrawerHeaderState();
}

class _NanoDrawerHeaderState extends ConsumerState<NanoDrawerHeader> {
  NanoDrawerHeaderRegistry? _registry;
  bool _inlineEnabled = true;
  bool _drawerVisible = false;

  /// Los navegadores deshabilitan TickerMode para páginas y ramas ocultas.
  /// Una hoja modal transparente mantiene la cabecera de fondo en su sitio.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = NanoDrawerHeaderScope.maybeOf(context);
    if (_registry != scope?.registry) _registry?.setVisible(this, false);
    _registry = scope?.registry;
    _inlineEnabled = scope?.inlineEnabled ?? true;
    _drawerVisible = scope?.drawerVisible ?? false;
    _registry?.setVisible(this, TickerMode.of(context));
  }

  /// Retira el acceso de la página saliente incluso si sigue montado el shell.
  @override
  void dispose() {
    _registry?.setVisible(this, false);
    super.dispose();
  }

  /// Conserva el ancho del título durante la apertura y el cierre del panel.
  @override
  Widget build(BuildContext context) {
    final (enabled, opened, onRight) = ref.watch(
      nanoNavModeProvider.select(
        (state) =>
            (state.isDrawerMode, state.isDrawerOpen, state.drawerOnRight),
      ),
    );
    final reservesSlot = _inlineEnabled && (enabled || _drawerVisible);
    final showButton = enabled && !opened && !_drawerVisible;
    final notifier = ref.read(nanoNavModeProvider.notifier);
    final slot = reservesSlot
        ? _DrawerHeaderButtonSlot(
            visible: showButton,
            child: NanoDrawerDropButton(
              onOpen: notifier.openDrawer,
              onRestoreBar: notifier.convertToBottomBar,
              onSideChange: (right) => notifier.setDrawerSide(onRight: right),
            ),
          )
        : const SizedBox.shrink();
    return Row(
      children: [
        !onRight ? slot : const SizedBox.shrink(),
        Expanded(child: widget.child),
        onRight ? slot : const SizedBox.shrink(),
      ],
    );
  }
}

/// Revela el acceso cuando termina de salir el panel, manteniendo su huella.
class _DrawerHeaderButtonSlot extends StatelessWidget {
  const _DrawerHeaderButtonSlot({required this.visible, required this.child});

  final bool visible;
  final Widget child;

  /// El botón oculto libera foco, gestos y semántica de inmediato.
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: NanoDrawerLayout.buttonSize,
    child: AnimatedOpacity(
      opacity: visible ? 1 : 0,
      duration: NanoMotion.adapt(context, NanoMotionDurations.quick),
      curve: NanoMotionCurves.standardDecel,
      child: IgnorePointer(
        ignoring: !visible,
        child: ExcludeFocus(
          excluding: !visible,
          child: ExcludeSemantics(
            excluding: !visible,
            child: TickerMode(enabled: visible, child: child),
          ),
        ),
      ),
    ),
  );
}
