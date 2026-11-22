// QUÉ: contrato público del contenedor de navegación.
// CÓMO: mantiene las opciones existentes y delega estado en la misma biblioteca.
// POR QUÉ: separa configuración de ciclo de vida sin duplicar controladores.
part of 'nano_navigation_panel.dart';

class NanoFloatingNavigationFrame extends ConsumerStatefulWidget {
  const NanoFloatingNavigationFrame({
    super.key,
    required this.child,
    required this.selectedIndex,
    required this.onDestinationSelected,
    this.slotId,
    this.onSearch,
    this.onVoice,
    this.searchHint = NanoUniversalInputConfig.defaultHint,
    this.fullBleed = false,
    this.transparentDock = false,
    this.protectTop = false,
    this.reserveDockSpace = false,
    this.writingVisible = true,
    this.initialDockMode = NanoNavDockMode.bottom,
    this.allowSideDock = true,
  });

  /// Abre el editor existente desde un menú descendiente. No crea otro campo
  /// ni cambia de módulo: mantiene controlador, borrador y callbacks del scope.
  static bool openInput(BuildContext context) {
    final state = context
        .findAncestorStateOfType<_NanoFloatingNavigationFrameState>();
    if (state == null || !state.widget.writingVisible) return false;
    state._showNavigation(directSearch: true);
    return true;
  }

  final Widget child;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final String? slotId;
  final ValueChanged<String>? onSearch;
  final VoidCallback? onVoice;
  final String searchHint;
  final NanoNavDockMode initialDockMode;
  final bool allowSideDock, fullBleed;
  final bool transparentDock, protectTop;

  /// Reserva altura física cuando el contenido posee controles fijos propios.
  final bool reserveDockSpace;

  /// Las pantallas con editor propio conservan los destinos del dock.
  final bool writingVisible;
  @override
  ConsumerState<NanoFloatingNavigationFrame> createState() =>
      _NanoFloatingNavigationFrameState();
}
