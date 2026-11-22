import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../features/automation/presentation/business/business_library_section_tabs.dart';
import '../../router/app_router.dart';
import 'nano_drawer_search_field.dart';
import 'nano_destination.dart';
import 'nano_drawer_menu_tile.dart';
import 'nano_drawer_profile.dart';
import 'nano_drawer_layout.dart';
import 'nano_library_navigation.dart';
import 'nano_search_dispatcher.dart';

/// Menú lateral con búsqueda local, rutas canónicas y perfil de la sesión real.
class NanoNavDrawerContent extends ConsumerStatefulWidget {
  const NanoNavDrawerContent({
    super.key,
    required this.selected,
    required this.location,
    required this.onDestinationSelected,
    required this.onCloseMenu,
  });

  /// Una ruta secundaria puede no corresponder a ningun destino principal.
  final NanoDestination? selected;
  final String location;
  final ValueChanged<NanoDestination> onDestinationSelected;
  final VoidCallback onCloseMenu;
  @override
  ConsumerState<NanoNavDrawerContent> createState() =>
      _NanoNavDrawerContentState();
}

class _NanoNavDrawerContentState extends ConsumerState<NanoNavDrawerContent> {
  String _query = '';

  /// Cierra el menú y deja la navegación en el enrutador ya usado por el shell.
  void _pushRoute(String route) {
    widget.onCloseMenu();
    AppRouter.router.push(route);
  }

  /// Cierra el drawer y abre el catálogo en el historial de navegación.
  void _openLibrary(BusinessLibrarySection section) => NanoLibraryNavigation.open(
    router: AppRouter.router,
    closeMenu: widget.onCloseMenu,
    section: section,
  );

  /// Selecciona también rutas secundarias y conserva un único destino activo.
  bool _isOn(String path) =>
      widget.location == path || widget.location.startsWith('$path/');

  /// Construye destinos filtrables con secciones visibles solo al explorar.
  @override
  Widget build(BuildContext context) {
    final entries = <(String, IconData, VoidCallback, bool)>[
      (
        'Inicio',
        CupertinoIcons.house_fill,
        () => widget.onDestinationSelected(NanoDestination.automation),
        widget.location == '/dashboard' || widget.location == '/automation',
      ),
      (
        'Modelos',
        CupertinoIcons.cube_box,
        () => widget.onDestinationSelected(NanoDestination.models),
        widget.selected == NanoDestination.models,
      ),
      (
        'Terminal',
        Icons.terminal_rounded,
        () => widget.onDestinationSelected(NanoDestination.terminal),
        widget.selected == NanoDestination.terminal,
      ),
      (
        'Mensajería',
        CupertinoIcons.chat_bubble,
        () => _pushRoute('/automation/messages'),
        _isOn('/automation/messages'),
      ),
      (
        'Nano Negocio',
        CupertinoIcons.briefcase,
        () => _pushRoute('/business'),
        _isOn('/business'),
      ),
      (
        'Tienda y Biblioteca',
        CupertinoIcons.bag,
        () => _openLibrary(BusinessLibrarySection.store),
        false,
      ),
      (
        'Skills y MCP',
        CupertinoIcons.layers,
        () => _pushRoute('/automation/skills-mcp'),
        _isOn('/automation/skills-mcp'),
      ),
      (
        'Navegador Web',
        CupertinoIcons.compass,
        () => _pushRoute('/browser'),
        _isOn('/browser'),
      ),
      (
        'Configuración',
        CupertinoIcons.gear,
        () => widget.onDestinationSelected(NanoDestination.settings),
        widget.selected == NanoDestination.settings,
      ),
    ];
    final visible = entries
        .where((entry) => entry.$1.toLowerCase().contains(_query))
        .toList(growable: false);

    void submitDrawerQuery(String raw) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) return;
      if (visible.length == 1) {
        visible.first.$3();
        return;
      }
      widget.onCloseMenu();
      NanoSearchDispatcher.dispatch(context, trimmed, ref: ref);
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        NanoDrawerLayout.indicatorInset,
        0,
        NanoDrawerLayout.indicatorInset,
        12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NanoDrawerSearchField(
            onChanged: (value) =>
                setState(() => _query = value.trim().toLowerCase()),
            onSubmitted: submitDrawerQuery,
          ),
          const SizedBox(height: 8),
          for (final entry in visible) ...[
            if (_query.isEmpty &&
                (entry.$1 == 'Mensajería' || entry.$1 == 'Configuración'))
              const Divider(
                indent: NanoDrawerLayout.rowInset,
                endIndent: NanoDrawerLayout.rowInset,
              ),
            NanoDrawerMenuTile(
              title: entry.$1,
              icon: entry.$2,
              onTap: entry.$3,
              selected: entry.$4,
            ),
          ],
          if (visible.isEmpty)
            NanoDrawerMenuTile(
              title: 'Buscar «$_query» en Nano',
              icon: CupertinoIcons.search,
              onTap: () => submitDrawerQuery(_query),
              selected: false,
            ),
          const SizedBox(height: 16),
          NanoDrawerProfile(onTap: () => _pushRoute('/account')),
        ],
      ),
    );
  }
}
