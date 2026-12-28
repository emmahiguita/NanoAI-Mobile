import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../features/dashboard/presentation/screens/dashboard_screen.dart';
import '../../features/chat/presentation/screens/chat_screen.dart';
import '../../features/models/presentation/screens/models_screen.dart';
import '../../features/terminal/presentation/screens/terminal_hub_screen.dart';
import '../../features/terminal/presentation/screens/terminal_screen.dart';
import '../../features/settings/presentation/screens/settings_screen.dart';
import '../../features/desktop/presentation/screens/desktop_launch_screen.dart';
import '../../features/desktop/presentation/screens/vnc_screen.dart';
import '../../features/desktop/presentation/screens/desktop_audit_screen.dart';
import '../../features/automation/presentation/screens/automation_messages_screen.dart';
import '../../features/automation/presentation/multimedia_composer/multimedia_composer.dart';
import '../../features/automation/presentation/screens/whatsapp_onboarding_screen.dart';
import '../../features/automation/presentation/whatsapp_web/whatsapp_web_screen.dart';
import '../../features/automation/presentation/screens/mcp_skills_hub_screen.dart';
import '../../features/automation/presentation/bot_studio/bot_studio_screen.dart';
import '../../features/automation/presentation/business/nano_business_screen.dart';
import '../../features/automation/presentation/business/nano_store_route_page.dart';
import '../../features/automation/presentation/business/business_library_section_tabs.dart';
import '../../features/automation/presentation/promotions/nano_promotions_hub_screen.dart';
import '../../features/automation/presentation/document_studio/document_studio_screen.dart';
import '../../features/video_studio/presentation/video_studio_screen.dart';
import '../../features/browser/presentation/screens/browser_screen.dart';
import '../../features/database/presentation/screens/database_studio_screen.dart';
import '../../features/home/presentation/charm/nano_charm_screen.dart';
import 'app_account_routes.dart';
import 'app_router_pages.dart';
import 'nano_route_error_screen.dart';
import 'nano_route_policy.dart';
import 'scaffold_shell.dart';
import '../widgets/nano_glass_window_tracker.dart' show NanoModalRouteObserver;

part 'app_router_module_routes.part.dart';

class AppRouter {
  static GoRouter? _router;
  static GoRouter get router => _router ??= _build('/session-gate');

  static final GlobalKey<NavigatorState> rootNavigatorKey =
      GlobalKey<NavigatorState>(debugLabel: 'rootNav');

  /// Claves de Navigator por branch (orden: dashboard, models,
  /// terminal, settings). Permiten que ScaffoldShell resuelva el back real:
  /// dentro de una pestaña, el gesto atrás debe hacer pop del stack interno
  /// del branch (p.ej. /terminal/shell → /terminal) ANTES de saltar a Inicio.
  static final List<GlobalKey<NavigatorState>> branchKeys = List.generate(
    5,
    (i) => GlobalKey<NavigatorState>(debugLabel: 'branchNav_$i'),
  );

  /// Inicializa el router una sola vez validando [initialRoute] contra la allowlist real.
  static void init(String? initialRoute) {
    if (_router != null) return;
    if (initialRoute == null ||
        initialRoute.trim().isEmpty ||
        initialRoute.trim() == '/') {
      _router = _build('/session-gate');
      return;
    }
    _router = _build(
      NanoRoutePolicy.sanitizeExternalRoute(
        initialRoute,
        fallback: '/session-gate',
      ),
    );
  }

  static GoRouter _build(String initialLocation) => GoRouter(
    navigatorKey: rootNavigatorKey,
    observers: [NanoModalRouteObserver()],
    initialLocation: initialLocation,
    errorPageBuilder: (_, state) => NoTransitionPage<void>(
      key: state.pageKey,
      child: NanoRouteErrorScreen(attemptedLocation: state.uri.toString()),
    ),
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => ScaffoldShell(shell: shell),
        branches: [
          StatefulShellBranch(
            navigatorKey: branchKeys[0],
            routes: [
              GoRoute(
                path: '/dashboard',
                pageBuilder: (_, __) =>
                    const NoTransitionPage(child: DashboardScreen()),
              ),
              GoRoute(
                path: '/automation',
                redirect: (_, __) => '/dashboard',
                pageBuilder: (_, __) =>
                    const NoTransitionPage(child: DashboardScreen()),
              ),
              GoRoute(
                path: '/store',
                pageBuilder: (_, state) {
                  // Ruta comercial dentro del shell para conservar el dock inferior.
                  final sec = state.uri.queryParameters['section'];
                  final initial = sec == 'documents'
                      ? BusinessLibrarySection.documents
                      : BusinessLibrarySection.store;
                  return NoTransitionPage(
                    key: state.pageKey,
                    child: NanoStoreRoutePage(initialSection: initial),
                  );
                },
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: branchKeys[1],
            routes: [
              GoRoute(
                path: '/models',
                pageBuilder: (_, __) =>
                    const NoTransitionPage(child: ModelsScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: branchKeys[2],
            routes: [
              GoRoute(
                path: '/terminal',
                pageBuilder: (_, __) =>
                    const NoTransitionPage(child: TerminalHubScreen()),
              ),
              GoRoute(
                path: '/terminal/shell',
                pageBuilder: (_, state) {
                  // En iOS ejecuta el intérprete Dart-POSIX en sandbox (IosShellInterpreter).
                  // Comando inyectado por la UI: /terminal/shell?cmd=kali%20shell
                  final cmd = state.uri.queryParameters['cmd'];
                  return nanoRoutePage(
                    state,
                    TerminalTabScreen(initialCommand: cmd),
                  );
                },
              ),
              GoRoute(
                path: '/database',
                pageBuilder: (_, state) =>
                    nanoRoutePage(state, const DatabaseStudioScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: branchKeys[3],
            routes: [
              GoRoute(
                path: '/settings',
                pageBuilder: (_, __) =>
                    const NoTransitionPage(child: SettingsScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: branchKeys[4],
            routes: [
              GoRoute(
                path: '/browser',
                pageBuilder: (context, state) {
                  final url = state.uri.queryParameters['url'];
                  return NoTransitionPage(
                    child: BrowserScreen(initialUrl: url),
                  );
                },
              ),
            ],
          ),
        ],
      ),
      ..._nanoStandaloneRoutes(),
      ...nanoAccountRoutes(),
    ],
  );
}
