import 'package:flutter/material.dart';

import '../../engine/platform/whatsapp_media_share.dart';
import '../../engine/scheduling/scheduled_rule.dart';
import '../../engine/scheduling/trigger.dart';

/// QUÉ HACE: Valida los datos del formulario de edición y construye la
/// `ScheduledRule` actualizada, incluyendo la copia al catálogo de archivos.
/// CÓMO FUNCIONA: Conserva el mensaje de la regla (`rule.message`) también
/// para `RuleAction.notify` (recordatorio/aviso propio de Nano).
/// POR QUÉ: Mantiene `rule_edit_sheet.dart` por debajo de 200 líneas y asegura
/// que editar un aviso nunca borre su texto personalizado.
class RuleEditValidator {
  const RuleEditValidator._();

  static Future<({ScheduledRule? rule, String? error})> validateAndBuild({
    required ScheduledRule original,
    required RuleAction action,
    required TimeOfDay time,
    required Set<int> weekdays,
    required String? packageName,
    required String contactText,
    required String textMatchText,
    required String excludedContactText,
    required String messageText,
    required bool dynamicReply,
    required String? newMediaPath,
  }) async {
    final Trigger trigger;
    if (original.trigger is TimeTrigger) {
      final prev = original.trigger as TimeTrigger;
      trigger = TimeTrigger(
        hour: time.hour,
        minute: time.minute,
        weekdays: Set.of(weekdays),
        timeZoneId: prev.timeZoneId,
        recurring: weekdays.isNotEmpty || prev.recurring,
      );
    } else if (original.trigger is NotificationTrigger) {
      trigger = NotificationTrigger(
        packageName: packageName,
        senderMatch: contactText.trim().isEmpty ? null : contactText.trim(),
        textMatch: textMatchText.trim().isEmpty ? null : textMatchText.trim(),
        excludedSenderMatch: excludedContactText.trim().isEmpty
            ? null
            : excludedContactText.trim(),
      );
    } else {
      trigger = original.trigger;
    }

    final needsSender = action == RuleAction.reply || action == RuleAction.sendMedia;
    if (trigger is TimeTrigger && needsSender) {
      return (
        rule: null,
        error:
            'Responder y enviar archivos necesitan un remitente: con hora '
            'solo puedo avisarte. Usa un disparo de notificación.',
      );
    }
    if (action == RuleAction.sendMessage &&
        (original.recipients.isEmpty || messageText.trim().isEmpty)) {
      return (
        rule: null,
        error: original.recipients.isEmpty
            ? 'Crea el envío desde el campo de lenguaje natural para resolver los contactos.'
            : 'Escribe el texto exacto que se enviará.',
      );
    }

    final message = messageText.replaceAll(RegExp(r'\s+'), ' ').trim();
    String? mediaPath;
    if (action == RuleAction.sendMedia) {
      if (newMediaPath == null &&
          (original.mediaPath == null || original.mediaPath!.isEmpty)) {
        return (
          rule: null,
          error: 'Elige un archivo antes de guardar el envío.',
        );
      }
      if (newMediaPath != null) {
        mediaPath = await const WhatsAppMediaShare().copyToCatalog(newMediaPath);
        if (mediaPath == null) {
          return (
            rule: null,
            error: 'No se pudo copiar el archivo al catálogo. Intenta de nuevo.',
          );
        }
      } else {
        mediaPath = original.mediaPath;
      }
    }

    return (
      error: null,
      rule: ScheduledRule(
        id: original.id,
        trigger: trigger,
        action: action,
        message: message,
        dynamicReply: action == RuleAction.reply && dynamicReply,
        mediaPath: mediaPath,
        recipients: action == RuleAction.sendMessage
            ? original.recipients
            : const [],
        enabled: original.enabled,
        createdAt: original.createdAt,
        lastFiredAt: original.lastFiredAt,
        lastOutcome: original.lastOutcome,
        createdByUser: original.createdByUser,
      ),
    );
  }
}
