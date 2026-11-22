import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../theme/design_tokens.dart';
import '../providers/chat_provider.dart';
import '../router/app_router.dart';
import '../theme/nano_breakpoint.dart';
import '../widgets/navigation/nano_navigation_panel.dart';
import '../../features/home/buho_wallpaper.dart';
import '../../features/automation/engine/mcp/nano_phone_mcp_controller.dart';
import '../../features/browser/application/browser_surface_notifier.dart';
import '../../features/browser/application/browser_thermal_guard.dart';
import '../../features/chat/nano_everywhere/nano_floating_wrapper.dart';
import '../../features/chat/nano_everywhere/nano_providers.dart';

/// Conserva las ramas de navegación y da a cada pantalla el espacio de su dock.
class ScaffoldShell extends ConsumerWidget {
  const ScaffoldShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  /// Ajusta el espacio del dock a las pantallas de listas que necesitan un borde libre.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.read(nanoPhoneMcpControllerProvider);
    final currentIndex = shell.currentIndex;
    final branchCanPop =
        AppRouter.branchKeys[currentIndex].currentState?.canPop() ?? false;
    final shellColors = Theme.of(
      context,
    ).extension<NanoThemeExtension>()!.colors;
    final isDark = shellColors is NanoDarkColors;

    final route = GoRouterState.of(context);
    final location = route.matchedLocation;
    final isDashboardHome =
        location == '/dashboard' || location == '/automation';
    final isBrowser = location.startsWith('/browser');
    // La consola tiene un editor PTY propio y necesita que el dock reserve su altura real.
    final usesTerminalEditor = route.uri.path == '/terminal/shell';
    // Sincroniza el host del navegador: fullscreen en /browser, embebido en Inicio.
    final desiredHost = isBrowser
        ? BrowserSurfaceHost.fullscreen
        : BrowserSurfaceHost.embedded;
    final browserVisible = isBrowser;
    final guardNotifier = ref.read(browserThermalGuardProvider.notifier);
    if (ref.read(browserSurfaceProvider) != desiredHost ||
        guardNotifier.isBrowserVisible != browserVisible) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final notifier = ref.read(browserSurfaceProvider.notifier);
        if (ref.read(browserSurfaceProvider) != desiredHost) {
          isBrowser ? notifier.showFullscreen() : notifier.showEmbedded();
        }
        // Pausa pestañas WebView sin audio al salir del navegador hacia otras ramas.
        guardNotifier.enforcePolicy(browserVisible: browserVisible);
      });
    }

    final webProviders = ref.watch(nanoWebProvidersProvider);
    final actionPort = ref.watch(nanoActionPortProvider);
    final audioLevel = ref.watch(nanoAudioLevelProvider);
    final navState = ref.watch(nanoNavModeProvider);

    final shellContent = Builder(
      builder: (viewportContext) => MediaQuery.removePadding(
        context: viewportContext,
        removeTop: false,
        removeBottom: false,
        removeLeft: true,
        removeRight: true,
        child: shell,
      ),
    );
    final boundedContent = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: NanoBreakpoints.contentMaxWidth,
        ),
        child: shellContent,
      ),
    );

    final returnsHome = !branchCanPop && currentIndex != 0;

    return PopScope(
      canPop:
          !branchCanPop &&
          !returnsHome &&
          !navState.isDrawerOpen &&
          !navState.isFabMenuOpen,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (navState.isFabMenuOpen) {
          ref.read(nanoNavModeProvider.notifier).closeFabMenu();
          return;
        }
        if (navState.isDrawerOpen) {
          ref.read(nanoNavModeProvider.notifier).closeDrawer();
          return;
        }
        if (branchCanPop) {
          AppRouter.branchKeys[currentIndex].currentState?.pop();
        } else if (returnsHome) {
          shell.goBranch(0);
        }
      },
      child: Scaffold(
        backgroundColor: shellColors.backgroundPrimary,
        resizeToAvoidBottomInset: false,
        body: Stack(
          fit: StackFit.expand,
          children: [
            if (!isDashboardHome && isDark)
              const Positioned.fill(
                child: RepaintBoundary(
                  child: BuhoWallpaper(scrimOpacity: 0.45),
                ),
              ),
            NanoFloatingNavigationFrame(
              allowSideDock: true,
              selectedIndex: currentIndex,
              slotId: isBrowser
                  ? 'browser'
                  : (branchCanPop ? 'branch_subroute_$currentIndex' : null),
              fullBleed: false,
              transparentDock: true,
              // Reserva siempre la altura real del dock para que ninguna pantalla se solape.
              reserveDockSpace: true,
              writingVisible: !usesTerminalEditor,
              protectTop: !isDashboardHome,
              onDestinationSelected: (index) {
                // Al tocar Inicio desde el navegador u otra rama, siempre vuelve a la raíz de Inicio.
                if (index == 0 && isBrowser) {
                  context.go('/dashboard');
                  return;
                }
                shell.goBranch(
                  index,
                  initialLocation: index == 0 || index == currentIndex,
                );
              },
              child: NanoFloatingWrapper(
                enabled: !isBrowser,
                // En modo drawer el botón del búho reside exclusivamente en la cabecera (NanoDrawerHeader).
                // Tampoco mostramos el orbe flotante en la pantalla principal (tab 0) ni con drawer abierto.
                showCollapsedOrb:
                    !navState.isDrawerMode &&
                    !navState.isDrawerOpen &&
                    (currentIndex != 0 || branchCanPop),
                webProviders: webProviders,
                actions: actionPort,
                audioLevel: audioLevel,
                voiceSession: ref.read(chatProvider.notifier).voiceSession,
                child: boundedContent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
