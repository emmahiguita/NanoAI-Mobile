// conversation_agent_social_tokens.dart — Diccionarios sociales, familiares y de presencia.
//
// QUÉ HACE:
// Centraliza los conjuntos de tokens casuales, reacciones sociales, miembros familiares y
// verbos de presencia usados por el enrutador conversacional de Nano Personal.
//
// CÓMO FUNCIONA:
// Provee lookups `O(1)` normalizados sin tildes re-exportados desde `conversation_agent_tokens.dart`.
//
// POR QUÉ EXISTE:
// Mantiene `conversation_agent_tokens.dart` por debajo de 200 líneas (SRP).
library;

/// Tokens sociales casuales y coloquiales de longitud corta.
const Set<String> socialCasualTokens = {
  'haces', 'haciendo', 'jajaja', 'jajaj', 'jaja', 'jeje', 'jajajaja',
  'bro', 'parce', 'parcero', 'mano', 'amigo', 'amiga', 'socio',
  'cuentame', 'contame',
};

/// Reacciones sociales de continuación o agradecimiento.
const Set<String> socialReactionTokens = {
  'alegra', 'alegro', 'alegras', 'alegre', 'alegran', 'bien', 'bueno', 'buena',
  'genial', 'excelente', 'perfecto', 'perfecta', 'gracias', 'dale', 'listo',
  'vale', 'claro', 'obvio', 'chevere', 'bacano', 'tranqui', 'feliz', 'contento',
  'contenta', 'encanta', 'gusto', 'ok', 'okay', 'entendido',
  ...socialCasualTokens,
};

/// Miembros del núcleo familiar para preguntas de identidad doméstica.
const Set<String> familyTokens = {
  'papa', 'mama', 'mami', 'papi', 'tio', 'tia', 'hermano', 'hermana',
  'hijo', 'hija', 'esposa', 'esposo', 'marido', 'novia', 'novio',
  'jefe', 'familia',
};

/// Verbos de presencia o ubicación física.
const Set<String> presenceVerbs = {
  'esta', 'estas', 'estan', 'anda', 'donde', 'vino', 'llego', 'regreso',
  'encuentra',
};
