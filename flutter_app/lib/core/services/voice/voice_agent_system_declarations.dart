// voice_agent_system_declarations.dart — Esquemas JSON de herramientas de sistema para voz.
//
// QUÉ HACE:
// Define los contratos de parámetros para `toggle_screen_vision`, `media_control`,
// `volume_control`, `toggle_flashlight`, `get_battery_status`, `set_timer`,
// `set_alarm`, `clipboard_action` y `dial_phone`.
//
// CÓMO FUNCIONA:
// Expone la lista constante [voiceAgentSystemToolDeclarations] consumida por
// `VoiceAgentSystemTools.declarations` al registrar herramientas en Gemini Live.
//
// POR QUÉ EXISTE:
// Mantiene `voice_agent_system_tools.dart` por debajo de 200 líneas (SRP).
library;

const List<Map<String, dynamic>> voiceAgentSystemToolDeclarations = [
  {
    'name': 'toggle_screen_vision',
    'description':
        'Activa o desactiva la visión de pantalla en tiempo real para que Nano vea continuamente lo que hay en el teléfono.',
    'parameters': {
      'type': 'OBJECT',
      'properties': {
        'enabled': {'type': 'BOOLEAN', 'description': 'true para ver en vivo, false para dejar de ver'},
      },
      'required': ['enabled'],
    },
  },
  {
    'name': 'media_control',
    'description':
        'Controla la reproducción de música o video en cualquier app (Spotify, YouTube Music, etc.): play_pause, play, pause, next, previous, stop.',
    'parameters': {
      'type': 'OBJECT',
      'properties': {
        'action': {'type': 'STRING', 'description': 'play_pause | play | pause | next | previous | stop'},
      },
      'required': ['action'],
    },
  },
  {
    'name': 'volume_control',
    'description': 'Sube, baja, silencia o consulta el volumen del teléfono.',
    'parameters': {
      'type': 'OBJECT',
      'properties': {
        'action': {'type': 'STRING', 'description': 'up | down | mute | unmute | status'},
        'stream': {'type': 'STRING', 'description': 'Opcional: media | ring | alarm'},
      },
      'required': ['action'],
    },
  },
  {
    'name': 'toggle_flashlight',
    'description': 'Enciende o apaga la linterna del teléfono.',
    'parameters': {
      'type': 'OBJECT',
      'properties': {
        'enabled': {'type': 'BOOLEAN'},
      },
      'required': ['enabled'],
    },
  },
  {
    'name': 'get_battery_status',
    'description': 'Consulta el porcentaje actual de batería y si el teléfono está cargando.',
    'parameters': {'type': 'OBJECT', 'properties': {}},
  },
  {
    'name': 'set_timer',
    'description': 'Crea un temporizador en el reloj del sistema.',
    'parameters': {
      'type': 'OBJECT',
      'properties': {
        'seconds': {'type': 'INTEGER', 'description': 'Duración total en segundos'},
        'label': {'type': 'STRING', 'description': 'Etiqueta opcional del temporizador'},
      },
      'required': ['seconds'],
    },
  },
  {
    'name': 'set_alarm',
    'description': 'Configura una alarma en el reloj del sistema (formato 24 horas).',
    'parameters': {
      'type': 'OBJECT',
      'properties': {
        'hour': {'type': 'INTEGER', 'description': 'Hora 0-23'},
        'minute': {'type': 'INTEGER', 'description': 'Minuto 0-59'},
        'label': {'type': 'STRING', 'description': 'Etiqueta opcional'},
      },
      'required': ['hour', 'minute'],
    },
  },
  {
    'name': 'clipboard_action',
    'description': 'Lee el contenido actual del portapapeles o copia un texto en él.',
    'parameters': {
      'type': 'OBJECT',
      'properties': {
        'action': {'type': 'STRING', 'description': 'read | copy'},
        'text': {'type': 'STRING', 'description': 'Texto a copiar cuando action=copy'},
      },
      'required': ['action'],
    },
  },
  {
    'name': 'dial_phone',
    'description': 'Abre el marcador telefónico con un número listo para llamar.',
    'parameters': {
      'type': 'OBJECT',
      'properties': {
        'phone': {'type': 'STRING', 'description': 'Número telefónico'},
      },
      'required': ['phone'],
    },
  },
];
