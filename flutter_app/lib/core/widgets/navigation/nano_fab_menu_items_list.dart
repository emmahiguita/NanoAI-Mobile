// nano_fab_menu_items_list.dart — Columna escalonada de los 5 accesos del Nano FAB.
// QUÉ HACE: Presenta los 5 destinos del menú del búho con entrada escalonada desde abajo.
// CÓMO FUNCIONA: Preasigna y libera sus 5 CurvedAnimation en el ciclo de vida del State,
// usando SingleChildScrollView + Column (evita el recálculo intrínseco de shrinkWrap).
// POR QUÉ EXISTE: Elimina fugas de CurvedAnimation por cuadro que trababan la apertura del FAB.
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import '../../router/app_router.dart';
import '../../router/nano_route_policy.dart';
import '../../theme/nano_motion.dart';
import '../../../features/chat/nano_everywhere/nano_floating_wrapper.dart';
import '../../../features/automation/presentation/business/business_library_section_tabs.dart';
import 'nano_fab_menu_item.dart';

/// Columna de 5 accesos contextuales del Nano FAB con entrada escalonada sin fugas.
/// Precalcula una [CurvedAnimation] por fila y la libera en [dispose], omitiendo
/// el escalonado bajo movimiento reducido y permitiendo scroll vertical seguro.
class NanoFabMenuItemsList extends StatefulWidget {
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

  @override
  State<NanoFabMenuItemsList> createState() => _NanoFabMenuItemsListState();
}

class _NanoFabMenuItemsListState extends State<NanoFabMenuItemsList> {
  static const int _itemCount = 5;
  final List<CurvedAnimation> _itemCurves = [];
  final List<Animation<Offset>> _itemSlides = [];

  @override
  void initState() {
    super.initState();
    _rebuildAnimations();
  }

  /// Recrea las curvas solo si cambia la referencia del controlador padre.
  @override
  void didUpdateWidget(covariant NanoFabMenuItemsList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.progress != widget.progress) {
      _disposeAnimations();
      _rebuildAnimations();
    }
  }

  /// Libera las 5 curvas escalonadas para evitar listeners huérfanos en el controlador.
  @override
  void dispose() {
    _disposeAnimations();
    super.dispose();
  }

  void _disposeAnimations() {
    for (final curve in _itemCurves) {
      curve.dispose();
    }
    _itemCurves.clear();
    _itemSlides.clear();
  }

  /// Precalcula intervalos suaves de abajo hacia arriba sin overshoot para `FadeTransition`.
  void _rebuildAnimations() {
    final parent = widget.progress;
    if (parent == null) return;
    for (var i = 0; i < _itemCount; i++) {
      final reverseOrder = (_itemCount - 1 - i).clamp(0, _itemCount - 1);
      final start = (reverseOrder * 0.06).clamp(0.0, 0.30);
      final end = (start + 0.65).clamp(start + 0.1, 1.0);
      final curve = CurvedAnimation(
        parent: parent,
        curve: Interval(start, end, curve: Curves.easeOutCubic),
        reverseCurve: Interval(start, end, curve: Curves.easeInCubic),
      );
      _itemCurves.add(curve);
      _itemSlides.add(
        Tween<Offset>(
          begin: const Offset(0.0, 0.10),
          end: Offset.zero,
        ).animate(curve),
      );
    }
  }

  /// Cierra el menú del FAB y navega hacia [route] sin apilar duplicados.
  void _pushRoute(String route) {
    widget.onCloseMenu();
    HapticFeedback.selectionClick();
    NanoRoutePolicy.pushIfNotCurrent(AppRouter.router, route);
  }

  /// Aplica fade + slide precalculados sin duplicar ScaleTransition sobre el contenedor.
  Widget _wrapStaggered(int index, bool reduced, Widget child) {
    if (reduced || index >= _itemCurves.length) return child;
    return FadeTransition(
      opacity: _itemCurves[index],
      child: SlideTransition(position: _itemSlides[index], child: child),
    );
  }

  /// Presenta los 5 accesos únicos del búho flotando sin duplicar Inicio ni Menú Lateral.
  @override
  Widget build(BuildContext context) {
    final reduced = NanoMotion.reduceMotion(context);
    final destinations = <(IconData, String, VoidCallback)>[
      (
        CupertinoIcons.square_grid_2x2,
        'Navegación',
        () {
          HapticFeedback.selectionClick();
          widget.onOpenNavigation();
        },
      ),
      (
        CupertinoIcons.circle_grid_hex,
        'Búho Flotante',
        () {
          widget.onCloseMenu();
          HapticFeedback.selectionClick();
          NanoFloatingWrapper.expand();
        },
      ),
      (
        CupertinoIcons.briefcase,
        'Nano Negocio',
        () => _pushRoute('/business'),
      ),
      (
        CupertinoIcons.bag,
        'Tienda',
        () => widget.onOpenSection(BusinessLibrarySection.store),
      ),
      (
        CupertinoIcons.tag,
        'Promociones Nano',
        () => _pushRoute('/promotions'),
      ),
    ];

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: 260,
        maxHeight: MediaQuery.sizeOf(context).height * 0.62,
      ),
      child: SingleChildScrollView(
        primary: false,
        physics: const BouncingScrollPhysics(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < destinations.length; i++)
              _wrapStaggered(
                i,
                reduced,
                NanoFabMenuItem(
                  icon: destinations[i].$1,
                  label: destinations[i].$2,
                  onTap: destinations[i].$3,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
