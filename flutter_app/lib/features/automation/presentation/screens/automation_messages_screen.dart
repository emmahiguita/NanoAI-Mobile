// automation_messages_screen.dart
//
// QUÉ HACE:
// Pantalla de usuario del Centro de Mensajería de Nano Mobile.
// Permite consultar hilos de mensajes, notificaciones del sistema y responder con texto o multimedia.
//
// CÓMO FUNCIONA:
// - Despliega [MessagingCenterView] dentro de un cascarón responsivo [NanoScreenShell].
// - Escucha solicitudes entrantes del sistema mediante [NanoMultimediaNotificationBridge].
//   Si el usuario pulsa "Adjuntar / Responder" en una notificación Android, abre [NanoMultimediaComposerModal].
// - Respeta el ciclo de vida de Flutter: remueve listeners en [dispose] evitando procesos zombi.
// - Fluye el contenido continuo hasta el borde inferior bajo la cápsula flotante Liquid Glass.
//
// POR QUÉ:
// Separa la interfaz de usuario de las herramientas técnicas de Dev y provee una experiencia
// conversacional fluida sin fugas de memoria ni cortes horizontales (< 180 líneas).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nanoai/core/providers/settings_provider.dart';
import 'package:nanoai/core/widgets/nano_screen_shell.dart';
import 'package:nanoai/core/widgets/navigation/nano_navigation_panel.dart';

import '../automation_layout.dart';
import '../automation_visual_theme.dart';
import '../messaging_center/messaging_center_view.dart';
import '../multimedia_composer/multimedia_composer.dart';
import '../multimedia_composer/whatsapp_message_composer.dart';
import '../messaging_center/messaging_center_providers.dart'
    show allHubConversationsProvider;
import '../widgets/conversation_detail_sheet.dart';

/// Punto de entrada a la pantalla del Centro de Mensajería.
class AutomationMessagesScreen extends ConsumerWidget {
  const AutomationMessagesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visualMode = AutomationVisual.modeFromSetting(
      ref.watch(settingsProvider.select((settings) => settings.themeMode)),
    );
    return Theme(
      data: AutomationVisual.theme(context, mode: visualMode),
      child: const _AutomationMessagesBody(),
    );
  }
}

/// Cuerpo interactivo con soporte de escucha reactiva a notificaciones.
class _AutomationMessagesBody extends ConsumerStatefulWidget {
  const _AutomationMessagesBody();

  @override
  ConsumerState<_AutomationMessagesBody> createState() =>
      _AutomationMessagesBodyState();
}

class _AutomationMessagesBodyState
    extends ConsumerState<_AutomationMessagesBody> {
  @override
  void initState() {
    super.initState();
    NanoMultimediaNotificationBridge.requestNotifier.addListener(
      _checkNotificationRequest,
    );
    NanoMultimediaNotificationBridge.chatRequestNotifier.addListener(
      _checkChatRequest,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkNotificationRequest();
      _checkChatRequest();
    });
  }

  @override
  void dispose() {
    NanoMultimediaNotificationBridge.requestNotifier.removeListener(
      _checkNotificationRequest,
    );
    NanoMultimediaNotificationBridge.chatRequestNotifier.removeListener(
      _checkChatRequest,
    );
    super.dispose();
  }

  /// Despliega el visor de chat completo cuando la notificación pide ver la conversación.
  void _checkChatRequest() {
    final req = NanoMultimediaNotificationBridge.chatRequestNotifier.value;
    if (req == null || !mounted) return;
    NanoMultimediaNotificationBridge.consumeChat();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final hub = ref.read(allHubConversationsProvider).valueOrNull ?? [];
      final clean = req.sender.trim().toLowerCase();
      // Un nombre aproximado no identifica un chat ni acredita un destinatario.
      final matches = hub
          .where(
            (item) =>
                clean.isNotEmpty &&
                item.displayName.trim().toLowerCase() == clean,
          )
          .toList();
      if (matches.length == 1) {
        ConversationDetailSheet.show(context, matches.single);
      } else {
        WhatsAppMessageComposer.show(
          context,
          title: 'Responder notificación',
          initialText: req.draftText,
        );
      }
    });
  }

  /// Despliega el compositor multimedia si hay una solicitud pendiente desde una notificación.
  void _checkNotificationRequest() {
    final request = NanoMultimediaNotificationBridge.requestNotifier.value;
    if (request == null || !mounted) return;
    NanoMultimediaNotificationBridge.consume();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      WhatsAppMessageComposer.show(
        context,
        title: 'Responder notificación',
        initialText: request.initialText,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    // Lógica segura de retroceso: pop natural si vino por navegación interna,
    // o redirección a /automation si vino por deep-link externo.
    return PopScope(
      canPop: context.canPop(),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          context.go('/automation');
        }
      },
      child: Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            const AutomationBackdrop(),
            NanoShellBarScope(
              slotId: 'automation_messages',
              child: NanoScreenShell(
                title: 'Centro de Mensajería',
                showBack: false,
                hideHeader: true,
                resizeToAvoidBottomInset: false,
                body: LayoutBuilder(
                  builder: (context, _) {
                    return Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: AutomationLayout.contentMaxWidth(context),
                        ),
                        child: const MessagingCenterView(),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
