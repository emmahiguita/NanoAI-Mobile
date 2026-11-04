/// Filtro de admision y descarte de ruido para notificaciones entrantes.
///
/// Aplica el principio de Responsabilidad Unica (SRP): filtra eventos
/// antes de consumir tiempo de CPU, acceso a base de datos, inferencia LLM
/// o agregacion de rafagas.
///
/// Diseno P1-NOISE-01:
/// Una notificacion del sistema (ej. bateria baja, USB, clima) nunca debe
/// generar eventos de automatizacion ni procesarse como conversacion.
library;

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;

import '../messaging/messaging_package.dart';
import '../notifications/notification_object.dart';
import '../platform/whatsapp_status_classifier.dart';
import 'messaging_metrics.dart';
import 'rule_registry.dart';
import 'trigger.dart' show NotificationTrigger;

/// Evaluador de elegibilidad y filtro de ruido previo a la ejecucion.
class NotificationAdmissionFilter {
  NotificationAdmissionFilter({
    required RuleRegistry registry,
    bool Function(NotificationObject notification)? allowsNotification,
  })  : _registry = registry,
        _allowsNotification = allowsNotification;

  final RuleRegistry _registry;
  final bool Function(NotificationObject notification)? _allowsNotification;

  /// P1-NOISE-01: Determina si el paquete pertenece a mensajeria conocida
  /// y si existe al menos una regla habilitada que pueda matchearlo.
  ///
  /// Evita despertar modulos pesados si no hay reglas configuradas para el paquete.
  bool isNotificationEligible(String packageName) {
    if (!isKnownMessagingPackage(packageName)) return false;
    if (_registry.rules.isEmpty || packageName.toLowerCase().contains('whatsapp')) {
      return true;
    }
    for (final r in _registry.rules) {
      if (!r.enabled) continue;
      final t = r.trigger;
      if (t is! NotificationTrigger) continue;
      if (t.packageName == null || t.packageName == packageName) return true;
    }
    return false;
  }

  /// Evalua si la notificacion debe descartarse inmediatamente como ruido.
  ///
  /// Reglas de descarte:
  /// 1. Paquete sin reglas habilitadas aplicables.
  /// 2. Filtro per-contacto configurado por el usuario bloquea el remitente.
  /// 3. Notificacion de grupo/resumen del sistema (summary).
  /// 4. Notificacion de estado de WhatsApp (historias/status).
  bool shouldDropAsNoise(NotificationObject event) {
    final ruleEligible = isNotificationEligible(event.packageName);
    final contactAllowed = _allowsNotification?.call(event) ?? true;
    final ignoredAsStatus =
        WhatsAppStatusClassifier.shouldIgnoreFromChatHub(event);

    if (!ruleEligible ||
        !contactAllowed ||
        event.isSummary ||
        ignoredAsStatus) {
      MessagingMetrics.increment('noiseDropped');
      if (kDebugMode && event.packageName == MessagingPackage.whatsapp) {
        debugPrint(
          '[wa-admission] rejected rule=$ruleEligible '
          'contact=$contactAllowed summary=${event.isSummary} '
          'status=$ignoredAsStatus',
        );
      }
      return true;
    }
    return false;
  }

  /// WA-ECHO-02: Detecta notificaciones de eco propio con remitente vacio.
  ///
  /// En WhatsApp, las notificaciones de mensajes propios enviados por el usuario
  /// en MessagingStyle llegan frecuentemente con sender nulo o vacio.
  bool isOwnEchoSender(NotificationObject event) {
    final isWhatsApp = event.packageName == MessagingPackage.whatsapp ||
        event.packageName == MessagingPackage.whatsappBusiness;
    return isWhatsApp && event.sender.isEmpty;
  }
}
