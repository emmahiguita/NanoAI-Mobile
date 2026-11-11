/// Resuelve preguntas directas de fecha y hora con el reloj local del teléfono.
abstract final class NanoClockQuery {
  static const _weekdays = [
    'lunes',
    'martes',
    'miércoles',
    'jueves',
    'viernes',
    'sábado',
    'domingo',
  ];
  static const _months = [
    'enero',
    'febrero',
    'marzo',
    'abril',
    'mayo',
    'junio',
    'julio',
    'agosto',
    'septiembre',
    'octubre',
    'noviembre',
    'diciembre',
  ];

  /// Solo reconoce consultas directas. Las demás siguen al modelo seleccionado.
  static String? answer(String input, {DateTime? now}) {
    final query = input
        .toLowerCase()
        .replaceAll(RegExp(r'[¿?¡!.,]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .replaceFirst(RegExp(r'^(?:(?:hola|oye) )?nano '), '')
        .replaceFirst(RegExp(r' por favor$'), '');
    final local = (now ?? DateTime.now()).toLocal();
    if (RegExp(
      r'^(?:(?:me dices|dime) )?qu[eé] hora (?:es|tenemos)(?: ahora)?$',
    ).hasMatch(query)) {
      final hour = local.hour.toString().padLeft(2, '0');
      final minute = local.minute.toString().padLeft(2, '0');
      if (local.minute == 0 && local.hour == 0) return 'Es medianoche.';
      if (local.minute == 0 && local.hour == 12) return 'Es mediodía.';
      return local.hour % 12 == 1
          ? 'Es la $hour:$minute.'
          : 'Son las $hour:$minute.';
    }
    final match =
        RegExp(
          r'^(?:(?:me dices|dime) )?qu[eé] (?:d[ií]a|fecha) (?:es|fue|ser[aá])(?: (hoy|ayer|ma[nñ]ana))?$',
        ).firstMatch(query) ??
        RegExp(
          r'^(?:dime|me dices) (?:la fecha|el d[ií]a)(?: de (hoy|ayer|ma[nñ]ana))?$',
        ).firstMatch(query);
    if (match == null) return null;
    final reference = match.group(1) ?? 'hoy';
    final days = switch (reference) {
      'ayer' => -1,
      'mañana' || 'manana' => 1,
      _ => 0,
    };
    final date = DateTime(local.year, local.month, local.day + days);
    final prefix = switch (days) {
      -1 => 'Ayer fue',
      1 => 'Mañana será',
      _ => 'Hoy es',
    };
    return '$prefix ${_weekdays[date.weekday - 1]}, '
        '${date.day} de ${_months[date.month - 1]} de ${date.year}.';
  }
}
