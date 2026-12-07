import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../platform/nano_desktop_interaction_layer.dart';
import '../../../router/nano_route_policy.dart';
import '../../../theme/nano_breakpoint.dart';
import '../nano_destination.dart';
import 'nano_desktop_workspace_provider.dart';
import 'nano_desktop_split_workspace.dart';
import 'nano_desktop_nav_rail.dart';

/// Mantiene el rail de escritorio alrededor del Navigator, también en rutas raíz.
class NanoUniversalDesktopNavigation extends ConsumerWidget {
  const NanoUniversalDesktopNavigation({
    super.key,
    required this.router,
    required this.child,
  });

  final GoRouter router;
  final Widget child;

  /// Conserva el rail en cada destino desktop y usa el router canónico al navegar.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final desktop = NanoBreakpoints.usesDesktopNavigation(
      width: MediaQuery.sizeOf(context).width,
      isWeb: kIsWeb,
      platform: defaultTargetPlatform,
    );
    if (!desktop) return child;

    // Escucha routerDelegate (y no routeInformationProvider) para reflejar también `router.push(...)`.
    return ListenableBuilder(
      listenable: router.routerDelegate,
      builder: (context, _) {
        final location = NanoRoutePolicy.activePath(router);
        // Bloquea el rail y el split workspace en puertas de sesión/auth y VNC.
        if (NanoRoutePolicy.isAuthRoute(location) ||
            location == '/desktop/vnc' ||
            location.startsWith('/desktop/vnc/')) {
          return child;
        }
        final selected = NanoRoutePolicy.resolvePrimaryDestination(location);
        final primaryTool = _toolForLocation(location);
        return NanoDesktopNavigationScope(
          active: true,
          child: NanoDesktopKeyboardShortcuts(
            onGoHome: () => router.go('/dashboard'),
            onOpenChat: () => router.go('/chat'),
            onGoModels: () => router.go('/models'),
            onGoSettings: () => router.go('/settings'),
            onOpenBrowser: () => router.go('/browser'),
            onGoTerminal: () => router.go('/terminal'),
            onToggleSplitPane: () =>
                ref.read(nanoDesktopWorkspaceProvider.notifier).togglePane(),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                NanoDesktopNavRail(
                  selected: selected,
                  location: location,
                  router: router,
                  onSelectDestination: (index) {
                    router.go(NanoDestination.fromIndex(index).route);
                  },
                ),
                Expanded(
                  child: InheritedGoRouter(
                    goRouter: router,
                    child: NanoDesktopSplitWorkspace(
                      primary: child,
                      primaryTool: primaryTool,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Identifica la herramienta de la ruta principal para no montar otra WebView igual.
  static DesktopWorkspaceTool? _toolForLocation(String location) {
    if (location.startsWith('/automation/skills-mcp')) {
      return DesktopWorkspaceTool.skills;
    }
    if (location.startsWith('/document-studio')) {
      return DesktopWorkspaceTool.documents;
    }
    if (location.startsWith('/business')) return DesktopWorkspaceTool.business;
    if (location.startsWith('/database')) return DesktopWorkspaceTool.database;
    if (location.startsWith('/models')) return DesktopWorkspaceTool.models;
    if (location.startsWith('/settings')) return DesktopWorkspaceTool.settings;
    if (location == '/dashboard' || location == '/automation') {
      return DesktopWorkspaceTool.dashboard;
    }
    if (location == '/chat') return DesktopWorkspaceTool.chat;
    if (location.startsWith('/browser')) return DesktopWorkspaceTool.browser;
    if (location.startsWith('/whatsapp-web')) {
      return DesktopWorkspaceTool.whatsapp;
    }
    if (location == '/terminal' || location.startsWith('/terminal/')) {
      return DesktopWorkspaceTool.terminal;
    }
    return null;
  }
}

/// Evita que el shell monte un segundo rail dentro de este host global.
class NanoDesktopNavigationScope extends InheritedWidget {
  const NanoDesktopNavigationScope({
    super.key,
    required this.active,
    required super.child,
  });

  final bool active;

  /// Indica si un ancestro ya está mostrando la navegación universal.
  static bool isActive(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<NanoDesktopNavigationScope>()
          ?.active ??
      false;

  @override
  bool updateShouldNotify(NanoDesktopNavigationScope oldWidget) =>
      active != oldWidget.active;
}
