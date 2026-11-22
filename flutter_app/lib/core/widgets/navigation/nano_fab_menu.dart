library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../router/app_router.dart';
import '../../theme/nano_motion.dart';
import '../../../features/automation/presentation/business/business_library_section_tabs.dart';
import 'nano_fab_menu_items_list.dart';
import 'nano_nav_mode_provider.dart';
import 'nano_library_navigation.dart';

/// Menú expandible vertical flotante al aire sobre el Nano FAB, sin tarjeta envolvente.
/// Se mantiene montado cuando el padre controla [isOpen] para animar cualquier cierre
/// (toque en el búho, barrera, botón Atrás o selección de destino).
class NanoFabMenu extends ConsumerStatefulWidget {
  const NanoFabMenu({
    super.key,
    required this.brightness,
    this.isOpen = true,
    this.bottomGap = 8.0,
  });

  final Brightness brightness;
  final bool isOpen;
  final double bottomGap;

  @override
  ConsumerState<NanoFabMenu> createState() => _NanoFabMenuState();
}

class _NanoFabMenuState extends ConsumerState<NanoFabMenu>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: NanoMotionDurations.hero,
      reverseDuration: NanoMotionDurations.standard,
    );
    final curve = CurvedAnimation(
      parent: _controller,
      curve: NanoMotionCurves.glassSpring,
      reverseCurve: NanoMotionCurves.standardAccel,
    );
    _scaleAnimation = Tween<double>(begin: 0.88, end: 1.0).animate(curve);
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(curve);
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0.0, 0.08),
      end: Offset.zero,
    ).animate(curve);
    if (widget.isOpen) _controller.forward();
  }

  @override
  void didUpdateWidget(covariant NanoFabMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isOpen == oldWidget.isOpen) return;
    if (NanoMotion.reduceMotion(context)) {
      _controller.value = widget.isOpen ? 1.0 : 0.0;
      return;
    }
    if (widget.isOpen) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Notifica el cierre al proveedor; el padre controla el estado [isOpen] para revertir.
  void _closeMenu() {
    if (!widget.isOpen) return;
    ref.read(nanoNavModeProvider.notifier).closeFabMenu();
  }

  /// Cierra el menú antes de abrir la ruta sin esperar la carga de datos.
  void _openSection(BusinessLibrarySection section) {
    if (!widget.isOpen) return;
    HapticFeedback.selectionClick();
    NanoLibraryNavigation.open(
      router: AppRouter.router,
      closeMenu: _closeMenu,
      section: section,
    );
  }

  /// El movimiento reducido aplica directamente el estado final de apertura o cierre.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (NanoMotion.reduceMotion(context)) {
      _controller.value = widget.isOpen ? 1.0 : 0.0;
    }
  }

  /// Ancla los accesos sobre el búho y los retira del árbol visual al terminar el cierre.
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        if (!widget.isOpen && _controller.isDismissed) {
          return const SizedBox.shrink();
        }
        return IgnorePointer(
          ignoring: !widget.isOpen,
          child: child,
        );
      },
      child: Padding(
        padding: EdgeInsets.only(bottom: widget.bottomGap),
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: SlideTransition(
            position: _slideAnimation,
            child: ScaleTransition(
              scale: _scaleAnimation,
              alignment: Alignment.bottomRight,
              child: Material(
                type: MaterialType.transparency,
                child: NanoFabMenuItemsList(
                  progress: _controller,
                  onCloseMenu: _closeMenu,
                  onOpenSection: _openSection,
                  onOpenNavigation: () =>
                      ref.read(nanoNavModeProvider.notifier).openDrawer(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
