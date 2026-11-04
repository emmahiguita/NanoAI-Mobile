library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../features/automation/presentation/business/business_library_section_tabs.dart';
import 'nano_fab_menu_items_list.dart';
import 'nano_nav_mode_provider.dart';
import 'nano_library_navigation.dart';

/// Menú expandible vertical flotante al aire sobre el Nano FAB, sin tarjeta envolvente.
class NanoFabMenu extends ConsumerStatefulWidget {
  const NanoFabMenu({super.key, required this.brightness});
  final Brightness brightness;

  @override
  ConsumerState<NanoFabMenu> createState() => _NanoFabMenuState();
}

class _NanoFabMenuState extends ConsumerState<NanoFabMenu>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;
  final _library = NanoLibraryNavigation();
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    final curve = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _scaleAnimation = Tween<double>(begin: 0.85, end: 1.0).animate(curve);
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(curve);
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0.0, 0.08),
      end: Offset.zero,
    ).animate(curve);
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Revierte la animación de entrada y notifica al proveedor global el cierre del menú FAB.
  void _closeMenu() {
    if (_closing) return;
    _closing = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      ref.read(nanoNavModeProvider.notifier).closeFabMenu();
      return;
    }
    _controller.reverse().then((_) {
      if (mounted) ref.read(nanoNavModeProvider.notifier).closeFabMenu();
    });
  }

  /// Espera la carga antes de cerrar: la ventana ya no depende de un menú desmontado.
  void _openSection(BusinessLibrarySection section) {
    HapticFeedback.selectionClick();
    _library.open(
      ownerContext: context,
      ref: ref,
      closeMenu: _closeMenu,
      section: section,
    );
  }

  /// El movimiento reducido aplica directamente el estado final de apertura.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) _controller.value = 1;
  }

  /// Ancla los accesos sobre el buho y conserva la animacion del dock.
  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideAnimation,
        child: ScaleTransition(
          scale: _scaleAnimation,
          alignment: Alignment.bottomRight,
          child: Material(
            type: MaterialType.transparency,
            child: NanoFabMenuItemsList(
              onCloseMenu: _closeMenu,
              onOpenSection: _openSection,
              onOpenNavigation: () =>
                  ref.read(nanoNavModeProvider.notifier).openDrawer(),
            ),
          ),
        ),
      ),
    );
  }
}
