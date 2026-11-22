import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../../features/automation/presentation/business/business_library_section_tabs.dart';

/// Coordina una apertura comercial desde drawer o FAB sin depender de su animación.
class NanoLibraryNavigation {
  /// Abre de inmediato y conserva la ruta de origen para volver desde Tienda.
  static void open({
    required GoRouter router,
    required BusinessLibrarySection section,
    VoidCallback? closeMenu,
  }) {
    closeMenu?.call();
    final location = '/store?section=${section.name}';
    if (router.routerDelegate.currentConfiguration.lastOrNull?.matchedLocation ==
        '/store') {
      router.replace<void>(location);
      return;
    }
    unawaited(router.push<void>(location));
  }
}
