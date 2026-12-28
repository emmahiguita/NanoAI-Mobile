// nano_library_navigation.dart
//
// QUÉ HACE:
// Coordina la apertura de Nano Tienda y Biblioteca (`/store?section=...`) desde
// cualquier pantalla de la app (Nano Negocios, drawer, FAB o Inicio).
//
// CÓMO FUNCIONA:
// Usa `router.replace` si ya estamos en `/store`, `router.push` solo cuando el origen
// pertenece a la misma rama de shell (`/dashboard`) y `router.go` desde rutas fuera de
// la rama (como `/business`, `/chat` o `/browser`) para evitar el bug de pantalla vacía
// de `go_router` al hacer `push` hacia una `StatefulShellBranch`.
//
// POR QUÉ EXISTE:
// Garantiza que abrir Tienda o Biblioteca desde cualquier módulo siempre renderice su contenido.

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../../features/automation/presentation/business/business_library_section_tabs.dart';

class NanoLibraryNavigation {
  /// Abre Tienda o Biblioteca sin provocar conflicto de ramas en `StatefulShellRoute`.
  static void open({
    required GoRouter router,
    required BusinessLibrarySection section,
    VoidCallback? closeMenu,
  }) {
    closeMenu?.call();
    final location = '/store?section=${section.name}';
    final current =
        router.routerDelegate.currentConfiguration.lastOrNull?.matchedLocation ??
        '';
    if (current == '/store') {
      router.replace<void>(location);
      return;
    }
    if (current == '/dashboard' || current == '/automation') {
      unawaited(router.push<void>(location));
      return;
    }
    router.go(location);
  }
}
