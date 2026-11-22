// browser_screen.dart — Pantalla completa del navegador web de Nano AI.
// QUÉ HACE: Presenta BrowserWindowWidget en modo fullscreen real, sin solapamientos con el dashboard.
// CÓMO FUNCIONA: Ocupa todo el Scaffold con fondo opaco; usa SafeArea para respetar insets nativos.
//   Al entrar: detach las WebViews del host embebido. Al salir: las devuelve al host embebido.
// POR QUÉ: backgroundColor transparente causaba que el navegador mostrara el dashboard debajo.
library;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../application/browser_surface_notifier.dart';
import '../../application/browser_tab_notifier.dart';
import '../../application/browser_webview_registry.dart';
import '../widgets/browser_window_widget.dart';

/// Pantalla completa del navegador móvil Nano AI — sin solapamientos, fondo propio.
class BrowserScreen extends ConsumerStatefulWidget {
  /// URL opcional a cargar al abrir (viene del query param ?url=).
  final String? initialUrl;

  const BrowserScreen({super.key, this.initialUrl});

  @override
  ConsumerState<BrowserScreen> createState() => _BrowserScreenState();
}

class _BrowserScreenState extends ConsumerState<BrowserScreen> {
  // Controla si las WebViews ya fueron desacopladas del host embebido.
  bool _surfaceReady = false;

  @override
  void initState() {
    super.initState();
    // Desacoplar primero el host embebido y esperar un frame completo antes de
    // montar el PlatformView fullscreen; evita colisión de keepAlive y pantalla negra.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(browserSurfaceProvider.notifier).showFullscreen();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final activeId = ref.read(browserTabProvider).activeTab.id;
        ref.read(browserWebViewRegistryProvider).resumeTab(activeId);
        setState(() => _surfaceReady = true);
      });
    });
  }

  @override
  void dispose() {
    // Al salir, devuelve las WebViews al host embebido fuera del ciclo síncrono de unmount.
    final surface = ref.read(browserSurfaceProvider.notifier);
    Future.microtask(surface.showEmbedded);
    super.dispose();
  }

  /// Retrocede en la web antes de cerrar la pantalla con el back de Android.
  Future<void> _handleBack() async {
    final activeTab = ref.read(browserTabProvider).activeTab;
    final ctrl = ref
        .read(browserWebViewRegistryProvider)
        .controllerFor(activeTab.id);
    if (ctrl != null && await ctrl.canGoBack()) {
      if (mounted) await ctrl.goBack();
      return;
    }
    _exitBrowser();
  }

  /// Conserva la ruta previa en el stack si el navegador se abrió con push.
  void _exitBrowser() {
    if (!mounted) return;
    if (context.canPop()) {
      context.pop();
      return;
    }
    context.go('/automation');
  }

  /// Respeta el área del sistema y usa el viewport ya medido por la navegación.
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isIos = defaultTargetPlatform == TargetPlatform.iOS;
    final canLeaveByGesture =
        isIos &&
        _surfaceReady &&
        !ref.watch(
          browserTabProvider.select((state) => state.activeTab.canGoBack),
        );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Ajusta los íconos del sistema al tema real, también en modo claro.
      value:
          (colors.brightness == Brightness.dark
                  ? SystemUiOverlayStyle.light
                  : SystemUiOverlayStyle.dark)
              .copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: Colors.transparent,
              ),
      child: PopScope(
        // WebKit consume el gesto mientras haya historial; después lo recibe Cupertino.
        canPop: canLeaveByGesture,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && !isIos) _handleBack();
        },
        child: Scaffold(
          // Fondo opaco oscuro: ELIMINA el solapamiento con el dashboard debajo.
          backgroundColor: colors.surface,
          // El shell ya descontó el teclado y, cuando está visible, el dock.
          resizeToAvoidBottomInset: false,
          body: SafeArea(
            bottom: false,
            child: _surfaceReady
                ? BrowserWindowWidget(
                    isEmbedded: false,
                    initialUrl: widget.initialUrl,
                    onClose: _exitBrowser,
                  )
                : const _LoadingPlaceholder(),
          ),
        ),
      ),
    );
  }
}

/// Placeholder mientras las WebViews se desacoplan del host embebido.
// Se muestra <1 frame, pero evita un flash blanco o transparente.
class _LoadingPlaceholder extends StatelessWidget {
  const _LoadingPlaceholder();

  @override
  Widget build(BuildContext context) =>
      const Center(child: CircularProgressIndicator(strokeWidth: 2.0));
}
