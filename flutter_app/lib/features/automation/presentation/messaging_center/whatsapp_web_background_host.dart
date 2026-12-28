/// Restaura la sesión vinculada al abrir Mensajería, sin navegar a la ruta Web.
library;

import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../engine/web_bridge/whatsapp_web_bridge_controller.dart';
import '../whatsapp_web/whatsapp_web_adapter.dart';
import '../whatsapp_web/whatsapp_web_session_ownership.dart';
import '../whatsapp_web/widgets/whatsapp_web_view_container.dart';
import 'whatsapp_web_feed_provider.dart';

class WhatsAppWebBackgroundHost extends ConsumerStatefulWidget {
  const WhatsAppWebBackgroundHost({super.key});

  @override
  ConsumerState<WhatsAppWebBackgroundHost> createState() =>
      _WhatsAppWebBackgroundHostState();
}

class _WhatsAppWebBackgroundHostState
    extends ConsumerState<WhatsAppWebBackgroundHost> {
  bool _uiReady = false;

  @override
  void initState() {
    super.initState();
    // QUÉ: pospone el WebView pesado hasta que el panel ya dibujó.
    // CÓMO: agenda el montaje con prioridad idle, sin Timer ni proceso zombi.
    // POR QUÉ: WhatsApp Web no debe bloquear el primer cuadro interactivo.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      SchedulerBinding.instance.scheduleTask<void>(() {
        if (mounted) setState(() => _uiReady = true);
      }, Priority.idle);
    });
  }

  @override
  Widget build(BuildContext context) {
    // En Windows evita mantener una sesión oculta de captura GPU D3D11 en segundo plano.
    if (Platform.isWindows) return const SizedBox.shrink();
    final enabled =
        ref.watch(whatsappWebFeedEnabledProvider).valueOrNull == true;
    if (!enabled || !_uiReady) return const SizedBox.shrink();
    return ValueListenableBuilder<bool>(
      valueListenable: WhatsAppWebSessionOwnership.foreground,
      builder: (_, visible, _) {
        if (!enabled || visible) return const SizedBox.shrink();
        // Detrás del fondo opaco del panel: mantiene dimensiones reales para
        // el DOM virtualizado, pero no recibe toques, foco ni accesibilidad.
        return ExcludeFocus(
          child: ExcludeSemantics(
            child: IgnorePointer(
              child: WhatsAppWebViewContainer(
                key: ValueKey('wa-bg-${WhatsAppWebSessionOwnership.generation}'),
                keepAlive: WhatsAppWebSessionOwnership.effectiveKeepAlive,
                hasCreatedPersistentWebView:
                    WhatsAppWebSessionOwnership.effectiveCreated,
                onWebViewCreated: (controller) {
                  if (WhatsAppWebSessionOwnership.supportsKeepAlive) {
                    WhatsAppWebSessionOwnership.created = true;
                  }
                  whatsAppWebBridgeController.attachController(controller);
                  // Restaurar no equivale a recargar: usa el documento retenido.
                  unawaited(
                    controller.getUrl().then((url) {
                      if (url != null &&
                          WhatsAppWebAdapter.isAllowedUrl('$url')) {
                        return whatsAppWebBridgeController.onPageFinished(
                          '$url',
                        );
                      }
                    }),
                  );
                },
                onLoadStop: (_, url) {
                  if (url != null && WhatsAppWebAdapter.isAllowedUrl('$url')) {
                    unawaited(
                      whatsAppWebBridgeController.onPageFinished('$url'),
                    );
                  }
                },
                onProgressChanged: (_) {},
                onRendererLost: () {
                  WhatsAppWebSessionOwnership.resetAfterRendererCrash();
                  whatsAppWebBridgeController.detachController();
                  if (!mounted) return;
                  // Recrea el PlatformView con nueva Key en el siguiente ciclo inactivo.
                  setState(() => _uiReady = false);
                  SchedulerBinding.instance.scheduleTask<void>(() {
                    if (mounted) setState(() => _uiReady = true);
                  }, Priority.idle);
                },
              ),
            ),
          ),
        );
      },
    );
  }
}
