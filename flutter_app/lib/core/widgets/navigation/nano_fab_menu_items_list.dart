library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../router/app_router.dart';
import '../../theme/nano_motion.dart';
import '../../../features/chat/nano_everywhere/nano_floating_wrapper.dart';
import '../../../features/automation/presentation/business/business_library_section_tabs.dart';
import 'nano_fab_menu_item.dart';

/// Columna de 7 accesos contextuales del Nano FAB con entrada escalonada desde el búho.
class NanoFabMenuItemsList extends StatelessWidget {
  const NanoFabMenuItemsList({
    super.key,
    required this.onOpenNavigation,
    required this.onCloseMenu,
    required this.onOpenSection,
    this.progress,
  });

  final VoidCallback onOpenNavigation;
  final VoidCallback onCloseMenu;
  final ValueChanged<BusinessLibrarySection> onOpenSection;
  final Animation<double>? progress;

  /// Cierra el menú del FAB y navega hacia la ruta indicada con confirmación háptica.
  void _pushRoute(String route) {
    onCloseMenu();
    HapticFeedback.selectionClick();
    AppRouter.router.push(route);
  }

  /// Envuelve cada fila en un intervalo escalonado de abajo hacia arriba para que
  /// el menú brote desde el botón del búho sin perder la virtualización de la lista.
  Widget _buildStaggeredItem({
    required int index,
    required int total,
    required Widget child,
  }) {
    final parent = progress;
    if (parent == null) return child;
    final reverseOrder = (total - 1 - index).clamp(0, total - 1);
    final start = (reverseOrder * 0.055).clamp(0.0, 0.45);
    final end = (start + 0.55).clamp(start + 0.1, 1.0);
    final anim = CurvedAnimation(
      parent: parent,
      curve: Interval(start, end, curve: NanoMotionCurves.glassSpring),
      reverseCurve: Interval(start, end, curve: NanoMotionCurves.standardAccel),
    );
    return FadeTransition(
      opacity: anim,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0.0, 0.24),
          end: Offset.zero,
        ).animate(anim),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.90, end: 1.0).animate(anim),
          alignment: Alignment.centerRight,
          child: child,
        ),
      ),
    );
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
            return _buildStaggeredItem(
              index: index,
              total: destinations.length,
              child: NanoFabMenuItem(icon: icon, label: label, onTap: onTap),
            );
          },
        ),
      ),
    );
  }
}
