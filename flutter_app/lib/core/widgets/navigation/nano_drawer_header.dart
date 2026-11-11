import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'nano_drawer_drop_button.dart';
import 'nano_drawer_header_scope.dart';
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

  /// Los navegadores deshabilitan TickerMode para páginas y ramas ocultas.
  /// Una hoja modal transparente mantiene la cabecera de fondo en su sitio.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = NanoDrawerHeaderScope.maybeOf(context);
    if (_registry != scope?.registry) _registry?.setVisible(this, false);
    _registry = scope?.registry;
    _inlineEnabled = scope?.inlineEnabled ?? true;
    _registry?.setVisible(this, TickerMode.of(context));
  }

  /// Retira el acceso de la página saliente incluso si sigue montado el shell.
  @override
  void dispose() {
    _registry?.setVisible(this, false);
    super.dispose();
  }

  /// Conserva el árbol de la cabecera al alternar el menú o cambiarlo de lado.
  @override
  Widget build(BuildContext context) {
    final (enabled, opened, onRight) = ref.watch(
      nanoNavModeProvider.select(
        (state) =>
            (state.isDrawerMode, state.isDrawerOpen, state.drawerOnRight),
      ),
    );
    final showButton = _inlineEnabled && enabled && !opened;
    final notifier = ref.read(nanoNavModeProvider.notifier);
    final button = NanoDrawerDropButton(
      onOpen: notifier.openDrawer,
      onRestoreBar: notifier.convertToBottomBar,
      onSideChange: (right) => notifier.setDrawerSide(onRight: right),
    );
    return Row(
      children: [
        showButton && !onRight ? button : const SizedBox.shrink(),
        Expanded(child: widget.child),
        showButton && onRight ? button : const SizedBox.shrink(),
      ],
    );
  }
}
