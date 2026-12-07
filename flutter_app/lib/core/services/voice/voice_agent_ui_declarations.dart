// voice_agent_ui_declarations.dart — Esquemas JSON de herramientas UI universales para voz.
//
// QUÉ HACE:
// Define los contratos de parámetros para `press_send`, `tap_element`, `tap_at`,
// `type_text`, `clear_text`, `press_back`, `swipe_screen`, `close_app` y `close_current_app`.
//
// CÓMO FUNCIONA:
// Expone la lista [voiceAgentUiToolDeclarations] consumida por `VoiceAgentUiTools.declarations`
// al registrar herramientas en Gemini Live.
//
// POR QUÉ EXISTE:
// Mantiene `voice_agent_ui_tools.dart` debajo de 200 líneas (SRP).
library;

const List<Map<String, dynamic>> voiceAgentUiToolDeclarations = [
  {
    'name': 'press_send',
    'description':
        'Pulsa el botón Enviar real cuando ya hay texto escrito en el campo actual ("dale enviar", "oprime enviar", "envía el mensaje").',
    'parameters': {'type': 'OBJECT', 'properties': {}},
  },
  {
    'name': 'tap_element',
    'description': 'Toca un botón o elemento visible en pantalla por su texto.',
    'parameters': {
      'type': 'OBJECT',
      'properties': {
        'text': {'type': 'STRING', 'description': 'Texto exacto o visible del elemento'},
      },
      'required': ['text'],
    },
  },
  {
    'name': 'tap_at',
    'description': 'Toca unas coordenadas (x, y) en la pantalla actual.',
    'parameters': {
      'type': 'OBJECT',
      'properties': {
        'x': {'type': 'INTEGER'},
        'y': {'type': 'INTEGER'},
      },
      'required': ['x', 'y'],
    },
  },
  {
    'name': 'type_text',
    'description': 'Escribe texto en el campo enfocado de la app actual y opcionalmente pulsa Enter/Enviar.',
    'parameters': {
      'type': 'OBJECT',
      'properties': {
        'text': {'type': 'STRING'},
        'submit': {'type': 'BOOLEAN'},
      },
      'required': ['text'],
    },
  },
  {
    'name': 'clear_text',
    'description': 'Borra o limpia por completo el texto del campo enfocado en la app actual.',
    'parameters': {'type': 'OBJECT', 'properties': {}},
  },
  {
    'name': 'press_back',
    'description': 'Pulsa el botón Atrás del sistema Android para retroceder una pantalla.',
    'parameters': {'type': 'OBJECT', 'properties': {}},
  },
  {
    'name': 'swipe_screen',
    'description': 'Desliza la pantalla actual en una dirección (up, down, left, right).',
    'parameters': {
      'type': 'OBJECT',
      'properties': {
        'direction': {'type': 'STRING'},
      },
      'required': ['direction'],
    },
  },
  {
    'name': 'close_app',
    'description':
        'Cierra o sale de una aplicación por nombre (ej. WhatsApp, Telegram, Nano) o de la app actual si no se especifica. Nunca mata el proceso de voz de Nano.',
    'parameters': {
      'type': 'OBJECT',
      'properties': {
        'app': {
          'type': 'STRING',
          'description': 'Nombre opcional de la app a cerrar (ej. WhatsApp, Nano). Vacío = app actual.',
        },
      },
    },
  },
  {
    'name': 'close_current_app',
    'description': 'Cierra o sale de la aplicación actual en primer plano de forma segura.',
    'parameters': {'type': 'OBJECT', 'properties': {}},
  },
];
