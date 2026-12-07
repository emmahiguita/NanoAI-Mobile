// browser_url_sanitizer.dart — Limpiador de parámetros de rastreo al copiar o compartir enlaces.
//
// QUÉ HACE:
// Elimina parámetros publicitarios y de seguimiento (`utm_*`, `fbclid`, `gclid`, `si`, `igsh`,
// `feature=shared`, `pp`) de cualquier URL HTTP(S) antes de copiarla al portapapeles o compartirla.
//
// CÓMO FUNCIONA:
// Parsea la URI de forma segura y filtra únicamente claves de rastreo conocidas, preservando
// íntegros los parámetros funcionales (`v`, `t`, `list`, `index`, `search_query`, `q`, `p`).
//
// POR QUÉ EXISTE:
// Protege la privacidad del usuario al compartir música o artículos desde Nano Browser (< 199 líneas).
library;

/// Utilidad pura para limpiar rastreadores de URLs antes de copiar o compartir.
abstract final class BrowserUrlSanitizer {
  static const Set<String> _exactTrackingParams = {
    'fbclid',
    'gclid',
    'dclid',
    'gbraid',
    'wbraid',
    'msclkid',
    'yclid',
    'mc_cid',
    'mc_eid',
    'igshid',
    'igsh',
    'ref_src',
    'ref_url',
    'spm',
    'pp',
    'si',
  };

  /// Devuelve la URL sin parámetros de rastreo; si la entrada no es una URI válida, la devuelve tal cual.
  static String clean(String rawUrl) {
    final trimmed = rawUrl.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme || uri.queryParametersAll.isEmpty) {
      return trimmed;
    }

    final kept = <String, List<String>>{};
    var removedAny = false;

    for (final entry in uri.queryParametersAll.entries) {
      final key = entry.key.toLowerCase();
      final isTracking =
          _exactTrackingParams.contains(key) ||
          key.startsWith('utm_') ||
          (key == 'feature' && entry.value.contains('shared'));
      if (isTracking) {
        removedAny = true;
      } else {
        kept[entry.key] = entry.value;
      }
    }

    if (!removedAny) return trimmed;
    return uri
        .replace(queryParameters: kept.isEmpty ? null : kept)
        .toString()
        .replaceFirst(RegExp(r'\?$'), '');
  }
}
