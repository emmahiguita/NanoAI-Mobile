/// Tablas universales y detector de envío activo sobre AccessibilityService.
///
/// QUÉ HACE: centraliza tokens de bloqueo de micrófono, IDs/etiquetas de botones
/// Enviar, palabras clave de cuadros de texto y la detección canónica de órdenes
/// habladas para enviar un borrador ya escrito (`isSendActiveDraftCommand`).
/// CÓMO FUNCIONA: expone constantes puras y expresiones ancladas compartidas por el
/// clasificador de voz, el parser por turnos, el Búho flotante y Gemini Live.
/// POR QUÉ EXISTE: evita que frases como `"envía el mensaje"`, `"dale enviar"` u
/// `"oprime enviar"` se interpreten como texto literal a escribir (< 125 líneas, SRP).
library;

abstract final class VoiceUiInputKeywords {
  /// Botones que nunca deben confundirse con Enviar (notas de voz / micrófono).
  static const blockedSendTokens = <String>[
    'voice_note',
    'voz',
    'voice',
    'audio',
    'mic',
    'grabar',
    'record',
    'videomensaje',
  ];

  /// Sufijos de `resource-id` habituales para botones de envío en apps de chat.
  static const sendIds = <String>[
    ':id/send',
    ':id/send_button',
    ':id/send_btn',
    ':id/btn_send',
    ':id/ib_send',
    ':id/chat_send',
    ':id/action_send',
    ':id/row_thread_composer_button_send',
  ];

  /// Etiquetas (`content-desc` o `text`) aceptadas para enviar o publicar.
  static const sendLabels = <String>{
    'enviar',
    'send',
    'enviar mensaje',
    'send message',
    'enviar ahora',
    'mandar',
    'publicar',
    'post',
    'responder',
    'reply',
  };

  /// Palabras clave de campos de redacción o chat (máxima prioridad).
  static const composeFields = <String>[
    'entry',
    'input',
    'message',
    'msg',
    'chat',
    'compose',
    'comment',
    'reply',
    'mensaje',
    'escribe',
    'escribir',
    'redacta',
    'responde',
    'comenta',
  ];

  /// Palabras clave de barras de búsqueda (prioridad secundaria).
  static const searchFields = <String>[
    'search',
    'query',
    'buscar',
    'busqueda',
  ];

  static final RegExp _leadingFiller = RegExp(
    r'^(?:ya|ahora|listo|ok|dale\s+pues|bueno|por\s+favor)\s*,?\s+',
    caseSensitive: false,
  );

  static final RegExp _trailingFiller = RegExp(
    r'\s*,?\s*(?:ya|ahora|por\s+favor|pues|de\s+una)$',
    caseSensitive: false,
  );

  static final RegExp _directSendVerb = RegExp(
    r'^(?:env[ií]a(?:lo|la|r)?|enviar|m[aá]nda(?:lo|la|r)?|mandar)$',
    caseSensitive: false,
  );

  static final RegExp _sendGenericDraft = RegExp(
    r'^(?:env[ií]a|enviar|m[aá]nda|mandar)\s+(?:(?:el|este|ese)\s+)?(?:mensaje|texto|borrador)$',
    caseSensitive: false,
  );

  static final RegExp _pressSendButton = RegExp(
    r'^(?:dale|dame|oprime|oprimir|pulsa|pulsar|presiona|presionar|toca|tocar|'
    r'aprieta|apretar|pica|picar|click|clic|haz\s+clic(?:k)?)\s+'
    r'(?:(?:a|al|en|el|sobre)\s+)?'
    r'(?:(?:el\s+)?(?:bot[oó]n|icono|[ií]cono)(?:\s+de)?\s+)?'
    r'(?:enviar|env[ií]a|env[ií]o|mandar|send)(?:\s+(?:el\s+)?mensaje)?$',
    caseSensitive: false,
  );

  /// QUÉ HACE: detecta si [raw] ordena pulsar Enviar sobre el texto ya redactado.
  /// CÓMO FUNCIONA: limpia muletillas (`ya`, `ahora`, `por favor`) y exige coincidencia
  /// completa sin destinatario ni cuerpo nuevo, para no capturar `"envía hola"`.
  static bool isSendActiveDraftCommand(String raw) {
    var clean = raw
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'^[¡¿\s]+|[.!?¡¿,\s]+$'), '')
        .replaceAll(RegExp(r'\s+'), ' ');
    if (clean.isEmpty) return false;
    clean = clean.replaceFirst(_leadingFiller, '').replaceFirst(_trailingFiller, '').trim();
    if (clean.isEmpty) return false;
    return _directSendVerb.hasMatch(clean) ||
        _sendGenericDraft.hasMatch(clean) ||
        _pressSendButton.hasMatch(clean);
  }
}
