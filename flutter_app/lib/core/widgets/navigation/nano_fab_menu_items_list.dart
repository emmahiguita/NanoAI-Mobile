library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../router/app_router.dart';
import '../../../features/chat/nano_everywhere/nano_floating_wrapper.dart';
import '../../../features/automation/presentation/business/business_library_section_tabs.dart';
import 'nano_fab_menu_item.dart';

/// Columna de 3 opciones canónicas del Nano FAB: Mensajería, Tienda y Biblioteca.
class NanoFabMenuItemsList extends StatelessWidget {
  const NanoFabMenuItemsList({
    super.key,
    required this.onOpenNavigation,
    required this.onCloseMenu,
    required this.onOpenSection,
  });

  final VoidCallback onOpenNavigation;
  final VoidCallback onCloseMenu;
  final ValueChanged<BusinessLibrarySection> onOpenSection;

  /// Cierra el menú del FAB y navega hacia la ruta indicada con confirmación háptica.
  void _pushRoute(String route) {
    onCloseMenu();
    HapticFeedback.selectionClick();
    AppRouter.router.push(route);
  }

  /// Presenta los siete accesos de la referencia con desplazamiento si hace falta.
  @override
  Widget build(BuildContext context) {
    final destinations = <(IconData, String, VoidCallback)>[
      (
        CupertinoIcons.square_grid_2x2,
        'Navegación',
        () {
          HapticFeedback.selectionClick();
          onOpenNavigation();
        },
      ),
      (
        CupertinoIcons.chat_bubble_2,
        'Mensajería',
        () => _pushRoute('/automation/messages'),
      ),
      (
        Icons.auto_awesome_rounded,
        'Búho Flotante',
        () {
          onCloseMenu();
          HapticFeedback.selectionClick();
          NanoFloatingWrapper.expand();
        },
      ),
      (
        CupertinoIcons.bell,
        'Promociones Nano',
        () => _pushRoute('/promotions'),
      ),
      (CupertinoIcons.briefcase, 'Nano Negocio', () => _pushRoute('/business')),
      (
        CupertinoIcons.bag,
        'Tienda',
        () => onOpenSection(BusinessLibrarySection.store),
      ),
      (
        CupertinoIcons.folder,
        'Biblioteca',
        () => onOpenSection(BusinessLibrarySection.documents),
      ),
    ];
    return SizedBox(
      width: 214,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.56,
        ),
        child: ListView.builder(
          primary: false,
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          itemCount: destinations.length,
          itemBuilder: (_, index) {
            final (icon, label, onTap) = destinations[index];
            return NanoFabMenuItem(icon: icon, label: label, onTap: onTap);
          },
        ),
      ),
    );
  }
}
