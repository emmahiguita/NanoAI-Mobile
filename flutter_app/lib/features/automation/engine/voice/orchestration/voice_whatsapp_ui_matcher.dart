/// Motor puro de normalización, filtrado de chrome UI y puntuación de contactos.
///
/// QUÉ HACE: limpia tildes, marcas invisibles (`\u200e`/`\u200b`) y repeticiones STT,
/// descarta etiquetas de interfaz (pestañas/estados/horas) y puntúa coincidencias de nombres.
/// CÓMO FUNCIONA: extrae la primera línea útil de nodos multilínea (ej. Telegram
/// `"Nombre\núlt. vez..."`) y calcula cobertura por tokens + similitud de prefijo.
/// POR QUÉ EXISTE: mantiene la lógica textual aislada de Android (100 % determinista)
/// y permite que `voice_whatsapp_ui_scanner.dart` quede por debajo de 190 líneas (SRP).
library;

import 'dart:math' as math;

abstract final class VoiceWhatsAppUiMatcher {
  /// Etiquetas fijas de pestañas, filtros y botones que nunca representan un contacto.
  static const ignoredChromeLabels = <String>{
    'chats',
    'contactos',
    'ajustes',
    'perfil',
    'nuevo mensaje',
    'publicar historia',
    'canales',
    'apps',
    'publicaciones',
    'multimedia',
    'descargas',
    'enlaces',
    'archivos',
    'musica',
    'voz',
    'chats y contactos',
    'busqueda global',
    'mensajes',
    'recientes',
    'borrar todo',
    'pestanas web',
    'anade tu cumpleanos',
    'que tus contactos sepan cuando es',
    'no hay resultados',
    'sin resultados',
    'telegram',
    'whatsapp',
    'llamar',
    'mas opciones',
    'buscar',
    'search',
  };

  /// QUÉ HACE: elimina caracteres invisibles de dirección de texto (`\u200b`..`\u200f`).
  static String stripMarks(String s) =>
      s.replaceAll(RegExp('[\u200b-\u200f\ufeff]'), '').trim();

  /// QUÉ HACE: normaliza tildes, signos y letras repetidas para tolerar variaciones de voz.
  static String normalize(String input) {
    const from = 'áàäéèëíìïóòöúùü', to = 'aaaeeeiiiooouuu';
    var out = stripMarks(input).toLowerCase();
    for (var i = 0; i < from.length; i++) {
      out = out.replaceAll(from[i], to[i]);
    }
    return out
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .replaceAll(RegExp(r'(.)\1+'), r'$1')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  /// QUÉ HACE: detecta subtítulos de presencia/estado para no confundirlos con el título del chat.
  static bool isStatusSubtitle(String text) {
    final lower = stripMarks(text).toLowerCase();
    return lower.contains('últ. vez') ||
        lower.contains('ult. vez') ||
        lower.contains('en línea') ||
        lower.contains('en linea') ||
        lower.contains('escribiendo') ||
        lower.contains('last seen') ||
        lower == 'online' ||
        lower == 'typing' ||
        lower.contains('miembros') ||
        lower.contains('members') ||
        lower.contains('suscriptores') ||
        lower.contains('subscribers') ||
        lower.startsWith('hace ') ||
        lower == 'bot';
  }

  /// QUÉ HACE: descarta horas (`8:11 PM`), días sueltos (`ayer`, `lun.`) o ruido numérico de OCR.
  static bool isTimestampOrNoise(String text) {
    final clean = stripMarks(text).toLowerCase();
    if (clean.length < 2) return true;
    if (RegExp(r'^\d{1,2}:\d{2}(\s*(?:am|pm|a\.m\.|p\.m\.))?$').hasMatch(clean)) {
      return true;
    }
    if (RegExp(r'^(?:ayer|hoy|lun|mar|mi[eé]|jue|vie|s[aá]b|dom)\.?$').hasMatch(clean)) {
      return true;
    }
    return !RegExp(r'[a-záéíóúüñ]').hasMatch(clean);
  }

  /// QUÉ HACE: extrae el nombre principal de `text` o `desc` de un nodo UI.
  /// POR QUÉ: Telegram agrupa `"Nombre\núlt. vez..."` o `"Nombre. Recibido el..."` en `desc`;
  /// recortar el prefijo antes de `". "` evita que filas largas (> 60 chars) sean descartadas.
  static String extractPrimaryLabel(Map<dynamic, dynamic> raw) {
    final txt = '${raw['text'] ?? ''}'.trim();
    final desc = '${raw['desc'] ?? raw['description'] ?? ''}'.trim();
    final source = txt.isNotEmpty ? txt : desc;
    if (source.isEmpty) return '';
    for (final line in source.split('\n')) {
      final clean = stripMarks(line);
      if (clean.isEmpty) continue;
      if (txt.isEmpty && clean.contains('. ')) {
        final head = clean.split('. ').first.trim();
        if (head.length >= 2) return head;
      }
      return clean;
    }
    return '';
  }

  /// QUÉ HACE: verifica si el título [header] del chat abierto corresponde a [query].
  static bool headerMatchesQuery(String header, String query) {
    final qTokens = normalize(query).split(RegExp(r'\s+')).where((t) => t.length >= 2).toList();
    if (qTokens.isEmpty) return true;
    final hNorm = normalize(header);
    final hTokens = hNorm.split(RegExp(r'\s+')).where((t) => t.length >= 2).toList();
    return qTokens.every((qt) => hNorm.contains(qt) || hTokens.any((ht) => similarity(qt, ht) >= 0.7));
  }

  /// QUÉ HACE: calcula un puntaje `[0.0..1.0]` entre una etiqueta candidata y la consulta.
  static double scoreCandidate(String normLabel, String normQuery, List<String> qTokens) {
    if (normLabel == normQuery) return 1.0;
    final cTokens = normLabel.split(RegExp(r'\s+')).where((t) => t.length >= 2).toList();
    var hits = 0.0;
    for (final qt in qTokens) {
      if (cTokens.any((ct) => ct == qt || ct.contains(qt) || qt.contains(ct)) ||
          normLabel.contains(qt)) {
        hits += 1.0;
      } else if (cTokens.any((wt) => similarity(qt, wt) >= 0.65)) {
        hits += 0.75;
      }
    }
    var score = hits / qTokens.length;
    if (score > 0 && cTokens.length == qTokens.length) {
      score = math.min(1.0, score + 0.05);
    }
    return score;
  }

  /// QUÉ HACE: mide similitud por prefijo común sobre la longitud mayor.
  static double similarity(String a, String b) {
    if (a == b) return 1.0;
    if (a.isEmpty || b.isEmpty) return 0.0;
    var p = 0;
    final n = math.min(a.length, b.length);
    while (p < n && a.codeUnitAt(p) == b.codeUnitAt(p)) {
      p++;
    }
    return p / math.max(a.length, b.length);
  }
}
