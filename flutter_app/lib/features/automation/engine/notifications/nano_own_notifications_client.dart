import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../messaging/pending_reply.dart';

/// QUÉ HACE: Cliente ligero del canal `com.nanoai/notifications` y
/// `com.nanoai/automation_background` para las notificaciones propias de Nano.
/// CÓMO FUNCIONA: Invoca directamente `notifyDraftReady`, `notifyPromotionReady` y
/// `openAppNotificationSettings` sin engordar `nano_runtime_api.dart`.
/// POR QUÉ: Conecta los avisos de reglas, borradores interactivos (`RemoteInput`)
/// y publicidad con banner de imagen (`BigPictureStyle`) manteniendo código < 200 líneas.
class NanoOwnNotificationsClient {
  const NanoOwnNotificationsClient._();

  static const MethodChannel _notifications = MethodChannel(
    'com.nanoai/notifications',
  );
  static const MethodChannel _background = MethodChannel(
    'com.nanoai/automation_background',
  );

  /// Publica una notificación interactiva cuando Nano deja un borrador listo
  /// en `PendingReplyStore`. Incluye soporte de respuesta rápida (`RemoteInput`).
  static Future<bool> notifyDraftReady(PendingReply draft) async {
    try {
      final ok = await _notifications.invokeMethod<bool>('notifyDraftReady', {
        'draftId': draft.id,
        'conversationId': draft.conversationId,
        'packageName': draft.packageName,
        'sender': draft.sender,
        'originalMessage': draft.originalMessage,
        'draftText': draft.draftText,
        'notificationKey': draft.notificationKey,
        'postTime': draft.notificationPostTime,
        'actionIndex': draft.actionIndex,
        'remoteInputKey': draft.remoteInputKey,
        'contextFingerprint': draft.contextFingerprint,
      });
      return ok == true;
    } catch (e) {
      debugPrint('[own-notifications] notifyDraftReady error: $e');
      return false;
    }
  }

  /// Publica una notificación promocional o de servicio de Nano Negocio en Android (Capa 1).
  /// Soporta opcionalmente imagen o flyer publicitario en alta resolución (`BigPictureStyle`).
  static Future<bool> notifyPromotionReady({
    required String promoId,
    required String title,
    required String benefit,
    String details = '',
    String? imagePath,
    String actionLabel = 'Ver oferta',
    String route = '/business?tab=1',
  }) async {
    try {
      final ok = await _notifications.invokeMethod<bool>('notifyPromotionReady', {
        'promoId': promoId,
        'title': title,
        'benefit': benefit,
        'details': details,
        'imagePath': imagePath,
        'actionLabel': actionLabel,
        'route': route,
      });
      return ok == true;
    } catch (e) {
      debugPrint('[own-notifications] notifyPromotionReady error: $e');
      return false;
    }
  }

  /// Abre la pantalla del sistema Android para habilitar las notificaciones propias de Nano.
  static Future<bool> openAppNotificationSettings() async {
    try {
      final ok = await _background.invokeMethod<bool>(
        'openAppNotificationSettings',
      );
      return ok == true;
    } catch (e) {
      debugPrint('[own-notifications] openAppNotificationSettings error: $e');
      return false;
    }
  }
}
