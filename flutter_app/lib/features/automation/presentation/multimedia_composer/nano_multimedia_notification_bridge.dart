// nano_multimedia_notification_bridge.dart
//
// QUÉ HACE:
// Puente reactivo entre las notificaciones de Android y la interfaz de usuario de Nano Mobile.
//
// CÓMO FUNCIONA:
// - Expone [openComposerNotifier] para escuchar cuando el usuario pulsa "Adjuntar / Responder"
//   desde una notificación de aviso de Nano (nano_action = "open_composer").
// - Las pantallas de mensajes pueden suscribirse a este notifier para desplegar de inmediato
//   el [NanoMultimediaComposerModal].
//
// POR QUÉ:
// Mantiene el desacoplamiento entre el canal nativo de navegación y los widgets visuales (< 50 líneas).

import 'package:flutter/foundation.dart';

/// Evento de solicitud de apertura del compositor multimedia desde el sistema.
class NanoOpenComposerRequest {
  const NanoOpenComposerRequest({
    this.route = '/automation/messages',
    this.recipientName,
    this.initialText,
  });

  final String route;
  final String? recipientName;
  final String? initialText;
}

/// Evento de solicitud de apertura directa del chat específico en ventana flotante.
class NanoOpenChatRequest {
  const NanoOpenChatRequest({
    this.route = '/automation/messages',
    required this.sender,
    this.draftText,
    this.draftId,
  });

  final String route;
  final String sender;
  final String? draftText;
  final String? draftId;
}

/// Gestor reactivo de eventos de notificación para apertura del compositor o chat.
abstract final class NanoMultimediaNotificationBridge {
  static final ValueNotifier<NanoOpenComposerRequest?> requestNotifier =
      ValueNotifier<NanoOpenComposerRequest?>(null);

  static final ValueNotifier<NanoOpenChatRequest?> chatRequestNotifier =
      ValueNotifier<NanoOpenChatRequest?>(null);

  /// Despacha la solicitud hacia la UI para abrir el compositor.
  static void notifyOpenComposer({
    String route = '/automation/messages',
    String? recipientName,
    String? initialText,
  }) {
    requestNotifier.value = NanoOpenComposerRequest(
      route: route,
      recipientName: recipientName,
      initialText: initialText,
    );
  }

  /// Despacha la solicitud hacia la UI para abrir directamente la conversación.
  static void notifyOpenChat({
    String route = '/automation/messages',
    required String sender,
    String? draftText,
    String? draftId,
  }) {
    chatRequestNotifier.value = NanoOpenChatRequest(
      route: route,
      sender: sender,
      draftText: draftText,
      draftId: draftId,
    );
  }

  /// Limpia la solicitud tras ser consumida por la pantalla correspondiente.
  static void consume() {
    requestNotifier.value = null;
  }

  /// Limpia la solicitud de chat tras ser consumida.
  static void consumeChat() {
    chatRequestNotifier.value = null;
  }
}
