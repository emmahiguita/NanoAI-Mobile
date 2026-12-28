// browser_screen.dart — Pantalla completa del navegador web de Nano AI.
// QUÉ HACE: Presenta BrowserWindowWidget en modo fullscreen real respetando insets del sistema.
// CÓMO FUNCIONA: Al entrar desacopla el host embebido; al salir lo restaura preservando audio continuo.
// POR QUÉ EXISTE: Evita solapamientos visuales manteniendo las sesiones WebView vivas (< 199 líneas).
library;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../application/browser_fullscreen_coordinator.dart';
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
  late final BrowserSurfaceNotifier _surfaceNotifier;
  late final BrowserFullscreenNotifier _fullscreenNotifier;

  @override
  void initState() {
    super.initState();
    _surfaceNotifier = ref.read(browserSurfaceProvider.notifier);
    _fullscreenNotifier = ref.read(browserFullscreenVideoTabProvider.notifier);
    // Montamos el BrowserWindowWidget desde el primer frame y solo diferimos al
    // post-frame las mutaciones de providers para evitar parpadeos de build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _surfaceNotifier.showFullscreen();
      final activeId = ref.read(browserTabProvider).activeTab.id;
      ref.read(browserWebViewRegistryProvider).resumeTab(activeId);
    });
  }

  @override
  void dispose() {
    _fullscreenNotifier.exit();
    Future.microtask(_surfaceNotifier.showEmbedded);
    super.dispose();
  }

  /// Sale de fullscreen de vídeo, o retrocede en la web (nativo o SPA) antes de cerrar.
  Future<void> _handleBack() async {
    if (ref.read(browserFullscreenVideoTabProvider) != null) {
      ref.read(browserFullscreenVideoTabProvider.notifier).exit();
      return;
    }
    final activeTab = ref.read(browserTabProvider).activeTab;
    final ctrl = ref.read(browserWebViewRegistryProvider).controllerFor(activeTab.id);
    if (ctrl != null) {
      try {
        if (await ctrl.canGoBack()) {
          if (activeTab.hasError && mounted) {
            ref.read(browserTabProvider.notifier).updateTabById(activeTab.id, clearError: true);
          }
          if (mounted) await ctrl.goBack();
          return;
        }
        final spaMoved = await ctrl.evaluateJavascript(
          source: 'window.history.length > 1 ? (window.history.back(), true) : false',
        );
        if (spaMoved == true) {
          if (activeTab.hasError && mounted) {
            ref.read(browserTabProvider.notifier).updateTabById(activeTab.id, clearError: true);
          }
          return;
        }
      } catch (_) {}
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

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final inVideoFullscreen = ref.watch(browserFullscreenVideoTabProvider) != null;
    final isIos = defaultTargetPlatform == TargetPlatform.iOS;
    final canLeaveByGesture = isIos &&
        !inVideoFullscreen &&
        !ref.watch(browserTabProvider.select((state) => state.activeTab.canGoBack));

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (colors.brightness == Brightness.dark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark)
          .copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: Colors.transparent,
          ),
      child: PopScope(
        canPop: canLeaveByGesture,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && !isIos) _handleBack();
        },
        child: Scaffold(
          backgroundColor: colors.surface,
          resizeToAvoidBottomInset: false,
          body: SafeArea(
            top: !inVideoFullscreen,
            bottom: false,
            child: BrowserWindowWidget(
              isEmbedded: false,
              initialUrl: widget.initialUrl,
              onClose: _exitBrowser,
            ),
          ),
        ),
      ),
    );
  }
}
