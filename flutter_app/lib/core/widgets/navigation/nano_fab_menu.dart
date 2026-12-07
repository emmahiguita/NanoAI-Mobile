// nano_fab_menu.dart — Contenedor animado del menú flotante contextual del Nano FAB.
// QUÉ HACE: Ancla y anima los 7 accesos del búho sobre el dock sin bloquear la interfaz.
// CÓMO FUNCIONA: Usa un único AnimationController + CurvedAnimation liberados en dispose()
// y aísla la capa con RepaintBoundary para compositar en GPU sin tirones ni doble escala.
// POR QUÉ EXISTE: Separa el ciclo de vida de la transición del listado de destinos (SRP).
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
///
/// 1. Qué hace: Presenta y retira suavemente los 7 accesos del búho sobre el dock.
/// 2. Para qué sirve: Ofrece navegación secundaria sin añadir pestañas ni tarjetas pesadas.
/// 3. Cómo funciona: Mantiene el widget montado mientras [isOpen] cambia para ejecutar
///    la animación inversa completa con física Material 3 Expressive (`glassSpring`).
/// 4. Entradas y salidas: Recibe [brightness], [isOpen] y [bottomGap]; despacha rutas y drawer.
/// 5. Dependencias: [nanoNavModeProvider], [NanoFabMenuItemsList], [NanoLibraryNavigation].
/// 6. Estado modificado: Controla su propio [AnimationController] y cierra el menú en el provider.
/// 7. Errores controlados: Libera [_curve] y [_controller] en [dispose] y respeta movimiento reducido.
/// 8. Responsabilidad arquitectónica: Core/Presentation (orquestador visual del menú FAB).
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
  late final CurvedAnimation _curve;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: NanoMotionDurations.emphasized,
      reverseDuration: NanoMotionDurations.quick,
    );
    _curve = CurvedAnimation(
      parent: _controller,
      curve: NanoMotionCurves.glassSpring,
      reverseCurve: NanoMotionCurves.standardAccel,
    );
    _scaleAnimation = Tween<double>(begin: 0.92, end: 1.0).animate(_curve);
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(_curve);
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0.0, 0.05),
      end: Offset.zero,
    ).animate(_curve);
    if (widget.isOpen) _controller.forward();
  }

  /// Sincroniza el estado de apertura/cierre respetando movimiento reducido.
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

  /// Aplica el estado final inmediato si el usuario activa movimiento reducido.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (NanoMotion.reduceMotion(context)) {
      _controller.value = widget.isOpen ? 1.0 : 0.0;
    }
  }

  /// Libera explícitamente la curva y el controlador para evitar fugas de memoria.
  @override
  void dispose() {
    _curve.dispose();
    _controller.dispose();
    super.dispose();
  }

  /// Notifica el cierre al proveedor; el padre mantiene [isOpen] para animar la salida.
  void _closeMenu() {
    if (!widget.isOpen) return;
    ref.read(nanoNavModeProvider.notifier).closeFabMenu();
  }

  /// Cierra el menú antes de abrir la sección de Negocio sin bloquear la transición.
  void _openSection(BusinessLibrarySection section) {
    if (!widget.isOpen) return;
    HapticFeedback.selectionClick();
    NanoLibraryNavigation.open(
      router: AppRouter.router,
      closeMenu: _closeMenu,
      section: section,
    );
  }

  /// Ancla los accesos en su propia capa GPU y los retira al completar el cierre.
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        if (!widget.isOpen && _controller.isDismissed) {
          return const SizedBox.shrink();
        }
        return IgnorePointer(ignoring: !widget.isOpen, child: child);
      },
      child: RepaintBoundary(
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
      ),
    );
  }
}
