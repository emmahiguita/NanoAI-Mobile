// nano_fab_menu_items_list.dart — Columna escalonada de los 7 accesos del Nano FAB.
// QUÉ HACE: Presenta los 7 destinos del menú del búho con entrada escalonada desde abajo.
// CÓMO FUNCIONA: Preasigna y libera sus 7 CurvedAnimation en el ciclo de vida del State,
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

/// Columna de 7 accesos contextuales del Nano FAB con entrada escalonada sin fugas.
///
/// 1. Qué hace: Construye las 7 filas monocromas del menú FAB en el orden aprobado.
/// 2. Para qué sirve: Da acceso inmediato a Navegación, Mensajería, Búho Flotante,
///    Promociones, Negocio, Tienda y Biblioteca sobre el dock.
/// 3. Cómo funciona: Precalcula una [CurvedAnimation] por fila al montar o cambiar
///    [progress] y las libera todas en [dispose], evitando crear objetos por frame.
/// 4. Entradas y salidas: Recibe [progress] y callbacks de cierre, drawer y secciones.
/// 5. Dependencias: [AppRouter], [NanoFloatingWrapper], [NanoFabMenuItem], [NanoMotion].
/// 6. Estado modificado: Solo el listado interno de curvas de animación por ítem.
/// 7. Errores controlados: Omite el escalonado bajo movimiento reducido y permite scroll
///    vertical cuando la altura disponible se reduce (teclado, horizontal o texto grande).
/// 8. Responsabilidad arquitectónica: Core/Presentation (lista de destinos del FAB).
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
  static const int _itemCount = 4;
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

  /// Libera las 7 curvas escalonadas para evitar listeners huérfanos en el controlador.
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

  /// Presenta los 5 accesos exclusivos del búho (sin duplicar los ítems de Inicio).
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
        CupertinoIcons.sparkles,
        'Nano Charm · Ciclo Vivo',
        () => _pushRoute('/charm'),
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
        CupertinoIcons.chat_bubble_2,
        'Mensajería',
        () => _pushRoute('/automation/messages'),
      ),
    ];

    return SizedBox(
      width: 214,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.56,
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
      ),
    );
  }
}
