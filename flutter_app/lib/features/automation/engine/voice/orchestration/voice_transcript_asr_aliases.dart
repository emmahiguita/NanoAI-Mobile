// voice_transcript_asr_aliases.dart — Normalizador fonético de errores comunes de STT.
//
// QUÉ HACE: Corrige confusiones frecuentes de Whisper / Android STT en español
//   cuando el usuario pronuncia nombres de apps en inglés (ej. "guasap", "wasap",
//   "what's up", "guasa" -> "WhatsApp") o verbos cortados ("abr", "habre" -> "abre").
// CÓMO FUNCIONA: Aplica reemplazos con límites de palabra (`\b`) ordenados de
//   frases largas a palabras simples para no alterar texto normal ni nombres ajenos.
// POR QUÉ EXISTE: Separa el diccionario fonético de [VoiceTranscriptRescorer]
//   cumpliendo SRP (< 100 líneas) y evita que órdenes reales como "abre WhatsApp"
//   fallen por transcripción fonética defectuosa.

library;

/// Reglas deterministas para reparar errores típicos de reconocimiento de voz.
abstract final class VoiceTranscriptAsrAliases {
  /// Pares `(patrón regex, reemplazo canónico)` para apps y comandos frecuentes.
  static final List<(RegExp, String)> _phraseRules = [
    // Variantes fonéticas de WhatsApp Business (debe evaluarse antes que WhatsApp).
    (
      RegExp(
        r"\b(?:what'?s\s*up|whats\s*up|what\s*sap|guasap|wasap|wassap|watsap|whatsap|guatsap|uatsap|huasap|guasa|wasa|bazap|gasap)\s+b(?:u|i)s(?:i)?nes(?:s)?\b",
        caseSensitive: false,
      ),
      'WhatsApp Business',
    ),
    // Variantes fonéticas de WhatsApp en español (Whisper tiny / Google STT).
    (
      RegExp(
        r"\b(?:what'?s\s*up|whats\s*up|what\s*sap|wat\s*sap|guat\s*sap|guasap|wasap|wassap|watsap|whatsap|whatspp|whasap|whastapp|guatsap|uatsap|huasap|guasa|wasa|bazap|gasap)\b",
        caseSensitive: false,
      ),
      'WhatsApp',
    ),
    // Variantes frecuentes de otras apps móviles populares en español.
    (RegExp(r'\b(?:telegran|telegra|telegam)\b', caseSensitive: false), 'Telegram'),
    (RegExp(r'\b(?:yutub|yutu|yu\s*tub|yutube|you\s+tube)\b', caseSensitive: false), 'YouTube'),
    (RegExp(r'\b(?:google\s+crome|crome|crom)\b', caseSensitive: false), 'Chrome'),
    (RegExp(r'\b(?:instagran|istagram|istagran)\b', caseSensitive: false), 'Instagram'),
    (RegExp(r'\b(?:tik\s+tok|tictoc|tic\s+toc)\b', caseSensitive: false), 'TikTok'),
    (RegExp(r'\b(?:spotifai|espotifai)\b', caseSensitive: false), 'Spotify'),
  ];

  /// Repara el verbo inicial "abre" cuando el ASR recorta una letra ("abr", "habre", "avre").
  static final RegExp _leadingOpenVerb = RegExp(
    r'^(?:abr|habre|havre|avre|abré)\b',
    caseSensitive: false,
  );

  /// Normaliza errores fonéticos conocidos en [raw] conservando el resto del mensaje.
  static String normalize(String raw) {
    var out = raw.trim();
    if (out.isEmpty) return out;
    out = out.replaceFirst(_leadingOpenVerb, 'abre');
    for (final (pattern, replacement) in _phraseRules) {
      out = out.replaceAll(pattern, replacement);
    }
    return out.replaceAll(RegExp(r'\s+'), ' ').trim();
  }
}
