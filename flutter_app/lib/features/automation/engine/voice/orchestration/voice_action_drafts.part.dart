part of 'voice_action_orchestrator.dart';

/// Borradores universales del sistema: correo, SMS y calendario (V32).
///
/// QUÉ HACE: implementa los runners de `sendEmail`, `sendSms` y `addCalendarEvent`.
/// CÓMO FUNCIONA: correo y SMS exigen confirmación vocal antes de abrir el borrador
/// dirigido a un tercero (patrón idéntico a `send_message`); el calendario solo abre
/// la app en la fecha/hora indicada sin confirmación.
/// POR QUÉ EXISTE: mantiene `voice_action_orchestrator.dart` < 199 líneas (SRP).
extension _VoiceActionDrafts on VoiceActionOrchestrator {
  /// QUÉ HACE: abre un borrador de correo para [op.recipient] tras confirmar por voz.
  Future<VoiceActionResult> _runSendEmail(
    VoiceActionOperation op,
    int startMs,
  ) async {
    final to = (op.recipient ?? '').trim();
    if (to.isEmpty) {
      return _finalize(
        op,
        VoiceActionState.failed,
        'Indica a quién va dirigido el correo.',
        evidence: 'missing_email_recipient',
        startMs: startMs,
      );
    }
    final subject = (op.query ?? '').trim();
    final body = (op.message ?? '').trim();
    if (!op.confirmed) {
      final content = subject.isNotEmpty
          ? 'asunto "$subject"'
          : (body.isNotEmpty ? '«$body»' : '');
      final prompt = '¿Abro un borrador de correo para $to'
          '${content.isNotEmpty ? ' con $content' : ''}? Di sí para abrirlo.';
      _pending = PendingVoiceConfirmation(operation: op, prompt: prompt);
      return _finalize(
        op,
        VoiceActionState.waitingConfirmation,
        prompt,
        evidence: 'awaiting_email_confirmation',
        data: {'recipient': to},
        startMs: startMs,
      );
    }
    final res = await VoiceSystemBridge.composeEmail(
      to: to,
      subject: subject,
      body: body,
    );
    return _finalize(
      op,
      res['ok'] == true ? VoiceActionState.verified : VoiceActionState.failed,
      (res['message'] ?? '').toString(),
      evidence: 'email_draft',
      data: res,
      startMs: startMs,
    );
  }

  /// QUÉ HACE: abre un borrador de SMS para [op.recipient] tras confirmar por voz.
  Future<VoiceActionResult> _runSendSms(
    VoiceActionOperation op,
    int startMs,
  ) async {
    final number = (op.recipient ?? '').trim();
    if (number.isEmpty) {
      return _finalize(
        op,
        VoiceActionState.failed,
        'Indica a qué número o contacto va el SMS.',
        evidence: 'missing_sms_recipient',
        startMs: startMs,
      );
    }
    final body = (op.message ?? '').trim();
    if (!op.confirmed) {
      final prompt = '¿Abro un borrador de SMS para $number'
          '${body.isNotEmpty ? ' con «$body»' : ''}? Di sí para abrirlo.';
      _pending = PendingVoiceConfirmation(operation: op, prompt: prompt);
      return _finalize(
        op,
        VoiceActionState.waitingConfirmation,
        prompt,
        evidence: 'awaiting_sms_confirmation',
        data: {'recipient': number},
        startMs: startMs,
      );
    }
    final res = await VoiceSystemBridge.composeSms(number: number, body: body);
    return _finalize(
      op,
      res['ok'] == true ? VoiceActionState.verified : VoiceActionState.failed,
      (res['message'] ?? '').toString(),
      evidence: 'sms_draft',
      data: res,
      startMs: startMs,
    );
  }

  /// QUÉ HACE: abre el calendario en la fecha/hora interpretada de [op.message].
  Future<VoiceActionResult> _runAddCalendarEvent(
    VoiceActionOperation op,
    int startMs,
  ) async {
    final title = (op.query ?? '').trim();
    final raw = (op.message ?? '').trim();
    final when = _parseCalendarWhen(raw.isEmpty ? title : raw);
    final res = await VoiceSystemBridge.openCalendarAt(
      title.isEmpty ? 'Evento' : title,
      when,
    );
    return _finalize(
      op,
      res['ok'] == true ? VoiceActionState.verified : VoiceActionState.failed,
      (res['message'] ?? '').toString(),
      evidence: 'calendar_open',
      data: res,
      startMs: startMs,
    );
  }
}

/// Convierte texto libre de fecha/hora a un [DateTime]; si no parsea, mañana 09:00.
///
/// QUÉ HACE: interpreta "hoy a las 15:30", "mañana 9", "el lunes a las 10".
/// CÓMO: extrae día (hoy/mañana/día de la semana) y hora (a las HH[:MM] / HH:MM / am|pm).
/// POR QUÉ: el calendario necesita un instante; lo no parseado cae a mañana 09:00.
DateTime _parseCalendarWhen(String raw) {
  final now = DateTime.now();
  final day = _parseCalendarDay(raw, now);
  final (hour, minute) = _parseCalendarTime(raw);
  return DateTime(day.year, day.month, day.day, hour, minute);
}

/// QUÉ HACE: resuelve el día a partir de "hoy", "mañana" o un día de la semana.
DateTime _parseCalendarDay(String raw, DateTime now) {
  final lower = raw.toLowerCase();
  final today = DateTime(now.year, now.month, now.day);
  if (lower.contains('hoy')) return today;
  if (lower.contains('mañana') || lower.contains('manana')) {
    return today.add(const Duration(days: 1));
  }
  const weekdays = {
    'lunes': DateTime.monday,
    'martes': DateTime.tuesday,
    'miercoles': DateTime.wednesday,
    'miércoles': DateTime.wednesday,
    'jueves': DateTime.thursday,
    'viernes': DateTime.friday,
    'sabado': DateTime.saturday,
    'sábado': DateTime.saturday,
    'domingo': DateTime.sunday,
  };
  for (final e in weekdays.entries) {
    if (lower.contains(e.key)) {
      var delta = e.value - now.weekday;
      if (delta <= 0) delta += 7;
      return today.add(Duration(days: delta));
    }
  }
  return today.add(const Duration(days: 1)); // default: mañana
}

/// QUÉ HACE: extrae hora y minuto; soporta "a las HH(:MM)" y "am"/"pm". Default 09:00.
(int, int) _parseCalendarTime(String raw) {
  final m = RegExp(
    r'(?:a\s+las\s+)?(\d{1,2})(?::(\d{2}))?\s*(a\.?\s*m\.?|p\.?\s*m\.?)?',
    caseSensitive: false,
  ).firstMatch(raw.toLowerCase());
  if (m == null) return (9, 0);
  var hour = int.tryParse(m.group(1)!) ?? 9;
  final minute = int.tryParse(m.group(2) ?? '') ?? 0;
  final meridiem = (m.group(3) ?? '').replaceAll(RegExp(r'[.\s]'), '');
  if (meridiem.startsWith('p')) {
    if (hour < 12) hour += 12;
  } else if (meridiem.startsWith('a')) {
    if (hour == 12) hour = 0;
  }
  return (hour.clamp(0, 23), minute);
}
