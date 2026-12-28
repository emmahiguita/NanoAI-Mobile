// nano_route_policy.dart — Fuente única de verdad (SSOT) para políticas de rutas.
//
// QUÉ HACE:
// Centraliza la clasificación de rutas (autenticación, ramas del shell, pantallas que ocultan
// navegación global, destino principal activo), la validación de rutas externas (allowlist)
// y la navegación idempotente sin apilamientos duplicados.
//
// CÓMO FUNCIONA:
// Expone funciones puras sobre rutas normalizadas (`Uri.tryParse`), consumidas por
// `AppRouter`, `NanoUniversalDrawerOverlay`, `NanoDrawerContentInset` y `NanoSearchDispatcher`.
//
// POR QUÉ EXISTE:
// Elimina cuatro listas duplicadas de rutas que se desincronizaban (provocando selecciones
// zombi en `/automation/*`, solapamiento sobre `/desktop/vnc` y rutas externas sin validar).
library;

import 'package:go_router/go_router.dart';

import '../widgets/navigation/nano_destination.dart';

/// Política centralizada de rutas, visibilidad de chrome y sanitización de intents externos.
class NanoRoutePolicy {
  const NanoRoutePolicy._();

  static const Set<String> _allowedExactPaths = {
    '/dashboard',
    '/automation',
    '/store',
    '/models',
    '/terminal',
    '/terminal/shell',
    '/database',
    '/settings',
    '/browser',
    '/chat',
    '/charm',
    '/desktop',
    '/desktop/audit',
    '/desktop/vnc',
    '/automation/messages',
    '/automation/whatsapp-onboarding',
    '/automation/bot-studio',
    '/automation/skills-mcp',
    '/whatsapp-web',
    '/document-studio',
    '/promotions',
    '/business',
    '/session-gate',
    '/auth/login',
    '/auth/register',
    '/auth/forgot-password',
    '/auth/verify-email',
    '/account',
    '/account/subscription',
    '/account/devices',
    '/account/support',
  };

  /// Obtiene la ruta activa superior del router, incluso cuando se abrió con `push`.
  ///
  /// Evita depender de `GoRouterState.of(context)` en overlays montados fuera del `Router`.
  static String activePath(GoRouter router) {
    final config = router.routerDelegate.currentConfiguration;
    return config.lastOrNull?.matchedLocation ?? config.uri.path;
  }

  /// Indica si [path] pertenece al flujo de sesión o autenticación (sin dock ni drawer).
  static bool isAuthRoute(String path) => const [
    '/session-gate',
    '/auth/',
    '/login',
    '/register',
    '/forgot-password',
    '/verify-email',
  ].any(path.startsWith);

  /// Indica si [path] ya se aloja dentro de `ScaffoldShell` (posee su propio dock).
  static bool isInsideScaffoldShell(String path) {
    if (path == '/dashboard' || path == '/automation' || path == '/store') {
      return true;
    }
    return const [
      '/models',
      '/terminal',
      '/database',
      '/settings',
      '/browser',
    ].any(path.startsWith);
  }

  /// Indica si el overlay global (drawer/dock standalone) debe ocultarse por completo.
  ///
  /// Incluye flujos de autenticación y `/desktop/vnc` (que usa su propio dock VNC).
  static bool hidesGlobalNavigationOverlay(String path) =>
      isAuthRoute(path) ||
      path == '/desktop/vnc' ||
      path.startsWith('/desktop/vnc/');

  /// Rutas autónomas con barra de entrada inferior propia donde se oculta el dock global
  /// inferior, conservando el acceso al Drawer desde el botón del FAB en cabecera.
  static bool hidesStandaloneDock(String path) => path.startsWith('/chat');

  /// Resuelve el destino principal activo para resaltado en Dock y Drawer.
  ///
  /// Usa coincidencia exacta para `/dashboard` y `/automation` evitando que subpantallas
  /// independientes como `/automation/messages` o `/automation/skills-mcp` marquen «Inicio».
  static NanoDestination? resolvePrimaryDestination(String path) =>
      switch (path) {
        '/dashboard' || '/automation' => NanoDestination.automation,
        final loc when loc.startsWith('/models') => NanoDestination.models,
        final loc
            when loc.startsWith('/terminal') || loc.startsWith('/database') =>
          NanoDestination.terminal,
        final loc when loc.startsWith('/settings') => NanoDestination.settings,
        final loc when loc.startsWith('/browser') => NanoDestination.browser,
        final loc when loc.startsWith('/chat') => NanoDestination.chat,
        _ => null,
      };

  /// Rutas bloqueadas para intents externos (evita ejecución de comandos/URLs arbitrarios).
  static const Set<String> _externalBlockedPaths = {
    '/terminal/shell',
    '/desktop/vnc',
    '/browser',
  };

  /// Valida una ruta recibida desde un `Intent` nativo o deep link contra la allowlist real.
  ///
  /// Excluye rutas de ejecución directa (`/terminal/shell`, `/desktop/vnc`, `/browser`) y
  /// devuelve [fallback] si el valor es vacío, malformado o no pertenece a la allowlist.
  static String sanitizeExternalRoute(
    String? raw, {
    String fallback = '/dashboard',
  }) {
    final trimmed = raw?.trim();
    if (trimmed == null || trimmed.isEmpty) return fallback;
    final uri = Uri.tryParse(trimmed);
    if (uri == null || uri.hasScheme || uri.host.isNotEmpty) return fallback;
    final normalizedPath = uri.path.startsWith('/') ? uri.path : '/${uri.path}';
    if (_externalBlockedPaths.contains(normalizedPath) ||
        !_allowedExactPaths.contains(normalizedPath)) {
      return fallback;
    }
    return uri.hasQuery ? '$normalizedPath?${uri.query}' : normalizedPath;
  }

  /// Empuja [route] solo si el usuario no se encuentra ya en ese mismo destino.
  ///
  /// Previene pilas duplicadas al tocar repetidamente un acceso desde el Drawer o el FAB.
  static void pushIfNotCurrent(GoRouter router, String route) {
    final targetPath = Uri.tryParse(route)?.path ?? route;
    if (activePath(router) == targetPath) return;
    router.push(route);
  }
}
