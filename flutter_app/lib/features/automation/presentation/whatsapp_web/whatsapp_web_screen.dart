// whatsapp_web_screen.dart — Pantalla persistente de WhatsApp Web (< 199 líneas).
// QUÉ HACE: Coordina KeepAlive, navegación nativa atrás, zoom escritorio y teclado adaptativo.
// CÓMO FUNCIONA: Delega el layout en `whatsapp_web_screen_layout.dart` y CSS/JS en `WhatsAppWebAdapter`.
// POR QUÉ EXISTE: Separa el ciclo de vida de sesión de la presentación por SRP.

import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nanoai/core/platform/nano_desktop_interaction_layer.dart';

import '../../domain/whatsapp_media_payload.dart';
import '../../engine/web_bridge/whatsapp_web_bridge_controller.dart';
import 'whatsapp_web_adapter.dart';
import 'scripts/whatsapp_web_navigation_scripts.dart';
import 'whatsapp_web_session_ownership.dart';
import 'whatsapp_web_chat_request.dart';

import 'widgets/whatsapp_web_app_bar.dart';
import 'widgets/whatsapp_web_view_container.dart';

part 'whatsapp_web_screen_layout.dart';
part 'whatsapp_web_requested_chat.dart';

class WhatsAppWebScreen extends ConsumerStatefulWidget {
  final String? chatTitle, chatAlias;
  const WhatsAppWebScreen({super.key, this.chatTitle, this.chatAlias});

  static final WhatsAppWebAdapter _persistentAdapter = WhatsAppWebAdapter();

  /// Cede el WebView del panel antes de montar la ruta; nunca hay dos dueños.
  static Future<void> navigateTo(
    BuildContext context, {
    String? chatTitle,
    String? chatAlias,
  }) async {
    if (WhatsAppWebSessionOwnership.foreground.value) return;
    WhatsAppWebSessionOwnership.foreground.value = true;
    try {
      await WidgetsBinding.instance.endOfFrame;
      if (!context.mounted) return;
      final route = MaterialPageRoute<void>(
        builder: (_) =>
            WhatsAppWebScreen(chatTitle: chatTitle, chatAlias: chatAlias),
      );
      await Navigator.of(context, rootNavigator: true).push(route);
      // Pop completa antes de retirar el overlay; espera la disposición real.
      await route.completed;
    } finally {
      WhatsAppWebSessionOwnership.foreground.value = false;
    }
  }

  @override
  ConsumerState<WhatsAppWebScreen> createState() => _WhatsAppWebScreenState();
}

class _WhatsAppWebScreenState extends ConsumerState<WhatsAppWebScreen> {
  final _adapter = WhatsAppWebScreen._persistentAdapter;
  InAppWebViewController? _webViewController;
  // Solo la barra observa el progreso para evitar reconstruir el WebView.
  final _progress = ValueNotifier<double>(0);
  // En escritorio real WhatsApp Web alterna dinámicamente entre 2-col nativo (>=760px) y 1-col (<760px).
  bool get _isDesktopHost =>
      Platform.isWindows || Platform.isMacOS || Platform.isLinux;
  late bool _isOriginalMode = _isDesktopHost;
  bool _manualModeOverride = false;
  Timer? _resizeDebounce;
  double _lastAppliedDesktopZoom = 1.0;
  bool _openingRequestedChat = false, _requestedChatReady = false;
  bool _pendingAttachMenuOpen = false, _lastKeyboardOpen = false;
  String? _requestedChatError;
  late WhatsAppWebSessionInfo _session;
  StreamSubscription<WhatsAppWebSessionInfo>? _sessionSubscription;

  @override
  void initState() {
    super.initState();
    _session = whatsAppWebBridgeController.currentSession;
    _sessionSubscription = whatsAppWebBridgeController.sessionStream.listen((
      session,
    ) {
      if (mounted) setState(() => _session = session);
    });
  }

  @override
  /// Libera las observaciones de la pantalla al salir de la sesión visible.
  void dispose() {
    _resizeDebounce?.cancel();
    _progress.dispose();
    _sessionSubscription?.cancel();
    unawaited(_adapter.suspendDomObserver());
    _adapter.detachController();
    super.dispose();
  }

  /// Vuelve en WhatsApp y navega a Inicio si el acceso actual reemplazó la ruta.
  Future<void> _handlePop() async {
    // Un chat abierto desde el panel retorna al panel, no a otra conversación Web.
    if (widget.chatTitle != null) {
      Navigator.of(context).pop();
      return;
    }
    final handledByWeb = await _adapter.handleBackPress();
    if (!handledByWeb && mounted) {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/dashboard');
      }
    } else if (mounted) {
      setState(() {});
    }
  }

  Future<void> _toggleDisplayMode({required bool useTabletLayout}) async {
    HapticFeedback.selectionClick();
    _manualModeOverride = true;
    if (_isOriginalMode) {
      await _adapter.applyResponsiveCss(useTabletLayout: useTabletLayout);
      if (!mounted) return;
      setState(() => _isOriginalMode = false);
      await _adapter.setupDomObserver(
        onNavChanged: (_) {
          if (mounted) setState(() {});
        },
      );
    } else {
      await _adapter.restoreOriginalMode(isNativeDesktop: _isDesktopHost);
      if (!mounted) return;
      setState(() => _isOriginalMode = true);
    }
  }

  Future<void> _synchronizeAttachedView({required bool useTabletLayout}) async {
    // Un refresh o cambio de modo borra el `zoom` inline: reinyectarlo siempre.
    _lastAppliedDesktopZoom = -1;
    if (_isOriginalMode) {
      await _adapter.restoreOriginalMode(isNativeDesktop: _isDesktopHost);
      if (_isDesktopHost && _webViewController != null) {
        final dz = (ref.read(nanoDesktopZoomProvider) / 0.90).clamp(0.65, 1.50);
        _lastAppliedDesktopZoom = dz;
        await _webViewController!.evaluateJavascript(
          source: WhatsAppWebNavigationScripts.buildDesktopZoomScript(dz),
        );
      }
      await _openRequestedChat();
      return;
    }
    await _adapter.applyResponsiveCss(useTabletLayout: useTabletLayout);
    await _adapter.setupDomObserver(
      onNavChanged: (_) {
        if (mounted) setState(() {});
      },
    );
    await _openRequestedChat();
  }

  Future<void> _restorePersistentView({required bool useTabletLayout}) async {
    final controller = _webViewController;
    if (controller == null) return;

    final currentUrl = (await controller.getUrl())?.toString() ?? '';
    if (!WhatsAppWebAdapter.isAllowedUrl(currentUrl)) {
      await controller.loadUrl(
        urlRequest: URLRequest(url: WebUri(WhatsAppWebAdapter.entryUrl)),
      );
      return;
    }

    await whatsAppWebBridgeController.onPageFinished(currentUrl);
    await _synchronizeAttachedView(useTabletLayout: useTabletLayout);
  }

  bool _usesTablet(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    return (size.shortestSide >= 600 && size.width >= 700) ||
        (isLandscape && size.width >= 600);
  }

  @override
  Widget build(BuildContext context) => _buildLayout(context);
}
