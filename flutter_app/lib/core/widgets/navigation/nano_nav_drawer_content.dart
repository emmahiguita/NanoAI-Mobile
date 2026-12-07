import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../features/automation/presentation/business/business_library_section_tabs.dart';
import '../../router/app_router.dart';
import '../../router/nano_route_policy.dart';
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

  /// Cierra el menú y evita apilar una copia si ya estamos en [route].
  void _pushRoute(String route) {
    widget.onCloseMenu();
    NanoRoutePolicy.pushIfNotCurrent(AppRouter.router, route);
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
    final onHome =
        widget.location == '/dashboard' || widget.location == '/automation';
    final onChat = _isOn('/chat');
    final onModels = widget.selected == NanoDestination.models;
    final onTerminal = widget.selected == NanoDestination.terminal;
    final onMessages = _isOn('/automation/messages');
    final onBusiness = _isOn('/business');
    final onStore = _isOn('/store');
    final onMcp = _isOn('/automation/skills-mcp');
    final onBrowser = _isOn('/browser');
    final onSettings = widget.selected == NanoDestination.settings;

    final entries = <(String, IconData, VoidCallback, bool)>[
      (
        'Inicio',
        onHome ? CupertinoIcons.house_fill : CupertinoIcons.house,
        () => widget.onDestinationSelected(NanoDestination.automation),
        onHome,
      ),
      (
        'Chat IA',
        onChat ? CupertinoIcons.chat_bubble_text_fill : CupertinoIcons.chat_bubble_text,
        () {
          widget.onCloseMenu();
          AppRouter.router.go('/chat');
        },
        onChat,
      ),
      (
        'Modelos',
        onModels ? CupertinoIcons.cube_box_fill : CupertinoIcons.cube_box,
        () => widget.onDestinationSelected(NanoDestination.models),
        onModels,
      ),
      (
        'Terminal',
        CupertinoIcons.chevron_left_slash_chevron_right,
        () => widget.onDestinationSelected(NanoDestination.terminal),
        onTerminal,
      ),
      (
        'Mensajería',
        onMessages ? CupertinoIcons.chat_bubble_2_fill : CupertinoIcons.chat_bubble_2,
        () => _pushRoute('/automation/messages'),
        onMessages,
      ),
      (
        'Nano Negocio',
        onBusiness ? CupertinoIcons.briefcase_fill : CupertinoIcons.briefcase,
        () => _pushRoute('/business'),
        onBusiness,
      ),
      (
        'Tienda y Biblioteca',
        onStore ? CupertinoIcons.bag_fill : CupertinoIcons.bag,
        () => _openLibrary(BusinessLibrarySection.store),
        onStore,
      ),
      (
        'Skills y MCP',
        onMcp ? CupertinoIcons.layers_fill : CupertinoIcons.layers,
        () => _pushRoute('/automation/skills-mcp'),
        onMcp,
      ),
      (
        'Navegador Web',
        onBrowser ? CupertinoIcons.compass_fill : CupertinoIcons.compass,
        () {
          widget.onCloseMenu();
          AppRouter.router.go('/browser');
        },
        onBrowser,
      ),
      (
        'Configuración',
        onSettings ? CupertinoIcons.gear_solid : CupertinoIcons.gear,
        () => widget.onDestinationSelected(NanoDestination.settings),
        onSettings,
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
