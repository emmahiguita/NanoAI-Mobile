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
  final _library = NanoLibraryNavigation();

  /// Cierra el menú y deja la navegación en el enrutador ya usado por el shell.
  void _pushRoute(String route) {
    widget.onCloseMenu();
    AppRouter.router.push(route);
  }

  /// Carga los datos comerciales antes de abrir tienda o documentos reales.
  /// Si se cierra el menú durante la carga, descarta el resultado de presentación.
  Future<void> _openLibrary(BusinessLibrarySection section) => _library.open(
    ownerContext: context,
    ref: ref,
    closeMenu: widget.onCloseMenu,
    section: section,
  );

  /// Selecciona también rutas secundarias y conserva un único destino activo.
  bool _isOn(String path) =>
      widget.location == path || widget.location.startsWith('$path/');

  /// Construye destinos filtrables con secciones visibles solo al explorar.
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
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
        'Promociones y Avisos',
        CupertinoIcons.bell,
        () => _pushRoute('/promotions'),
        _isOn('/promotions'),
      ),
      (
        'Tienda',
        CupertinoIcons.bag,
        () => _openLibrary(BusinessLibrarySection.store),
        false,
      ),
      (
        'Biblioteca',
        CupertinoIcons.book,
        () => _openLibrary(BusinessLibrarySection.documents),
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
        'Escritorio Linux',
        CupertinoIcons.device_laptop,
        () => _pushRoute('/desktop'),
        _isOn('/desktop'),
      ),
      (
        'Configuración',
        CupertinoIcons.gear,
        () => widget.onDestinationSelected(NanoDestination.settings),
        widget.selected == NanoDestination.settings,
      ),
      (
        'Ayuda y soporte',
        CupertinoIcons.question_circle,
        () => _pushRoute('/account/support'),
        _isOn('/account/support'),
      ),
    ];
    final visible = entries.where(
      (entry) => entry.$1.toLowerCase().contains(_query),
    );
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
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Sin destinos para esta búsqueda.',
                style: TextStyle(color: colors.onSurfaceVariant),
              ),
            ),
          const SizedBox(height: 16),
          NanoDrawerProfile(onTap: () => _pushRoute('/account')),
        ],
      ),
    );
  }
}
