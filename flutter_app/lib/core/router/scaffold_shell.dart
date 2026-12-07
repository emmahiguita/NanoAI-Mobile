// scaffold_shell.dart — Contenedor raíz de ramas de navegación de Nano Mobile.
//
// QUÉ HACE:
// Conserva las ramas de navegación (`StatefulNavigationShell`), sincroniza visibilidad de `/browser`
// con `browserThermalGuardProvider` y aloja el dock flotante y el orbe del asistente.
//
// POR QUÉ EXISTE:
// Mantiene intacto el estado de las pestañas y el audio en segundo plano sin desmontar el árbol.
library;

import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../platform/nano_desktop_interaction_layer.dart';
import '../providers/chat_provider.dart';
import '../router/app_router.dart';
import '../theme/design_tokens.dart';
import '../theme/nano_breakpoint.dart';
import '../widgets/navigation/desktop/nano_desktop_workspace_provider.dart';
import '../widgets/navigation/desktop/nano_universal_desktop_navigation.dart'
    show NanoDesktopNavigationScope;
import '../widgets/navigation/nano_navigation_panel.dart';
import '../../features/automation/engine/mcp/nano_phone_mcp_controller.dart';
import '../../features/browser/application/browser_surface_notifier.dart';
import '../../features/browser/application/browser_thermal_guard.dart';
import '../../features/chat/nano_everywhere/nano_floating_wrapper.dart';
import '../../features/chat/nano_everywhere/nano_providers.dart';
import '../../features/home/buho_wallpaper.dart';

/// Conserva las ramas de navegación y da a cada pantalla el espacio de su dock.
class ScaffoldShell extends ConsumerWidget {
  const ScaffoldShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.read(nanoPhoneMcpControllerProvider);
    final currentIndex = shell.currentIndex;
    final branchCanPop =
        AppRouter.branchKeys[currentIndex].currentState?.canPop() ?? false;
    final shellColors = Theme.of(
      context,
    ).extension<NanoThemeExtension>()!.colors;
    final isDark = NanoPaletteBrightness.isDark(shellColors);

    final route = GoRouterState.of(context);
    final location = route.matchedLocation;
    final isDashboardHome =
        location == '/dashboard' || location == '/automation';
    final isBrowser = location.startsWith('/browser');
    final usesTerminalEditor = route.uri.path == '/terminal/shell';
    final desiredHost = isBrowser
        ? BrowserSurfaceHost.fullscreen
        : BrowserSurfaceHost.embedded;
    final guardNotifier = ref.read(browserThermalGuardProvider.notifier);

    if (ref.read(browserSurfaceProvider) != desiredHost ||
        guardNotifier.isBrowserVisible != isBrowser) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // Evita leer Riverpod si el shell se desmontó antes del siguiente frame.
        if (!context.mounted) return;
        final notifier = ref.read(browserSurfaceProvider.notifier);
        if (ref.read(browserSurfaceProvider) != desiredHost) {
          isBrowser ? notifier.showFullscreen() : notifier.showEmbedded();
        }
        guardNotifier.enforcePolicy(browserVisible: isBrowser);
      });
    }

    final webProviders = ref.watch(nanoWebProvidersProvider);
    final actionPort = ref.watch(nanoActionPortProvider);
    final audioLevel = ref.watch(nanoAudioLevelProvider);
    final (isDrawerMode, isDrawerOpen, isFabMenuOpen) = ref.watch(
      nanoNavModeProvider.select(
        (s) => (s.isDrawerMode, s.isDrawerOpen, s.isFabMenuOpen),
      ),
    );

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

    final returnsHome = !branchCanPop && currentIndex != 0;

    final boundedContent = (isBrowser || usesTerminalEditor)
        ? shellContent
        : Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: NanoBreakpoints.contentMaxWidth,
              ),
              child: shellContent,
            ),
          );

    final scaffoldBody = Scaffold(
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
            selectedIndex: currentIndex,
            slotId: isBrowser
                ? 'browser'
                : (branchCanPop ? 'branch_subroute_$currentIndex' : null),
            transparentDock: true,
            reserveDockSpace: usesTerminalEditor,
            writingVisible: !usesTerminalEditor,
            protectTop: !isDashboardHome,
            onDestinationSelected: (index) {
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
              // Oculta el orbe cuando el rail desktop ya cubre la navegación.
              showCollapsedOrb:
                  !NanoBreakpoints.usesDesktopChrome(
                    width: MediaQuery.sizeOf(context).width,
                    isWeb: kIsWeb,
                    platform: defaultTargetPlatform,
                  ) &&
                  !isDrawerMode &&
                  !isDrawerOpen &&
                  !isFabMenuOpen &&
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
    );

    return PopScope(
      canPop: !branchCanPop && !returnsHome && !isDrawerOpen && !isFabMenuOpen,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (isFabMenuOpen) {
          ref.read(nanoNavModeProvider.notifier).closeFabMenu();
          return;
        }
        if (isDrawerOpen) {
          ref.read(nanoNavModeProvider.notifier).closeDrawer();
          return;
        }
        if (branchCanPop) {
          AppRouter.branchKeys[currentIndex].currentState?.pop();
        } else if (returnsHome) {
          shell.goBranch(0);
        }
      },
      child: NanoDesktopNavigationScope.isActive(context)
          ? scaffoldBody
          : NanoDesktopKeyboardShortcuts(
              onGoHome: () => shell.goBranch(0, initialLocation: currentIndex == 0),
              onOpenChat: () => context.go('/chat'),
              onGoModels: () => shell.goBranch(1, initialLocation: currentIndex == 1),
              onGoSettings: () =>
                  shell.goBranch(3, initialLocation: currentIndex == 3),
              onOpenBrowser: () => context.go('/browser'),
              onGoTerminal: () =>
                  shell.goBranch(2, initialLocation: currentIndex == 2),
              onToggleSplitPane: () =>
                  ref.read(nanoDesktopWorkspaceProvider.notifier).togglePane(),
              child: scaffoldBody,
            ),
    );
  }
}
