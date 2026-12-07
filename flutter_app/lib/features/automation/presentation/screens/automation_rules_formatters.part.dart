part of 'automation_rules_screen.dart';

/// QUÉ HACE:
/// Formatea disparadores, detalles de envío/adjuntos y fechas legibles de una [ScheduledRule].
///
/// CÓMO FUNCIONA:
/// Expone métodos estáticos puros sin estado UI consumidos por `_RuleCard` y
/// `_RuleExpandedDetails`.
///
/// POR QUÉ EXISTE:
/// Desacopla la lógica de formateo de texto del árbol de widgets para cumplir SRP
/// y mantener `automation_rules_card.dart` y `automation_rules_widgets.dart` < 200 líneas.
abstract final class _RuleCardFormatters {
  /// Devuelve una etiqueta legible que resume el disparador configurado.
  static String triggerLabel(Trigger trigger) {
    if (trigger is NotificationTrigger) {
      final raw = trigger.packageName;
      final pkg = raw == MessagingPackage.whatsapp ? 'WhatsApp' : raw ?? 'app';
      final sender = trigger.senderMatch;
      final text = trigger.textMatch;
      final base = (sender == null || sender.isEmpty) ? pkg : '$pkg · "$sender"';
      return (text == null || text.isEmpty) ? base : '$base · "$text"';
    }
    if (trigger is TimeTrigger) {
      final hh = trigger.hour.toString().padLeft(2, '0');
      final mm = trigger.minute.toString().padLeft(2, '0');
      return trigger.weekdays.isEmpty
          ? 'a las $hh:$mm'
          : 'a las $hh:$mm (días ${trigger.weekdays.join(",")})';
    }
    if (trigger is ConnectivityTrigger) return 'wifi (sin soporte)';
    if (trigger is BatteryTrigger) return 'batería < ${trigger.belowPercent}%';
    return trigger.runtimeType.toString();
  }

  /// Resume el nombre del archivo adjunto y el mensaje opcional de una regla multimedia.
  static String mediaDetail(ScheduledRule rule) {
    final path = rule.mediaPath;
    final name = (path == null || path.isEmpty) ? 'sin archivo' : path.split('/').last;
    final msg = rule.message.trim();
    return msg.isEmpty ? name : '$name · "$msg"';
  }

  /// Resume los destinatarios y el texto de un envío programado.
  static String messageDetail(ScheduledRule rule) {
    final names = rule.recipients.map((r) => r.name).join(', ');
    return '$names · "${rule.message}"';
  }

  /// Formatea la hora en formato `HH:mm`.
  static String hhmm(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  /// Formatea fecha y hora compacta `d/m HH:mm`.
  static String ddmmy(DateTime t) => '${t.day}/${t.month} ${hhmm(t)}';
}
