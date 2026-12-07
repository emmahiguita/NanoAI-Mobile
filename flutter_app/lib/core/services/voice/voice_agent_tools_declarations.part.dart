part of 'voice_agent_tools.dart';

/// Catálogo de declaraciones de herramientas para el agente de voz (SRP).
///
/// QUÉ HACE: construye la lista `functionDeclarations` que consume Gemini Live.
/// CÓMO FUNCIONA: combina apertura/navegación/acciones base con los catálogos
/// orquestado, de sistema y de UI.
/// POR QUÉ EXISTE: mantiene `voice_agent_tools.dart` < 199 líneas (SRP).
List<Map<String, dynamic>> _buildToolDeclarations() => [
  {
    'functionDeclarations': [
      {
        'name': 'open_app',
        'description':
            'Abre o cambia a cualquier aplicación instalada (ej. Nano, WhatsApp, Telegram, Chrome, YouTube, Ajustes).',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'app': {'type': 'STRING', 'description': 'Nombre o paquete de la app'},
          },
          'required': ['app'],
        },
      },
      {
        'name': 'browse_web',
        'description': 'Abre una URL o busca en Google dentro del navegador.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'query_or_url': {'type': 'STRING', 'description': 'URL completa o búsqueda web'},
          },
          'required': ['query_or_url'],
        },
      },
      {
        'name': 'send_whatsapp_message',
        'description': 'Inicia envío de WhatsApp a un contacto verificado (pide confirmación vocal antes de enviar).',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'contact': {'type': 'STRING', 'description': 'Nombre o número del contacto'},
            'message': {'type': 'STRING', 'description': 'Texto del mensaje a enviar'},
          },
          'required': ['contact', 'message'],
        },
      },
      {
        'name': 'capture_screen_and_share',
        'description': 'Toma una captura de la pantalla actual y la comparte por WhatsApp o selector del sistema.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'contact': {'type': 'STRING', 'description': 'Contacto opcional para enviar por WhatsApp'},
            'caption': {'type': 'STRING', 'description': 'Texto opcional que acompaña la captura'},
          },
        },
      },
      {
        'name': 'device_action',
        'description': 'Ejecuta una acción global del sistema: home, back, recents, notifications, quick_settings.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'action': {'type': 'STRING', 'description': 'home | back | recents | notifications | quick_settings'},
          },
          'required': ['action'],
        },
      },
      {
        'name': 'screen_read',
        'description': 'Lee los textos visibles de la pantalla actual del teléfono.',
        'parameters': {'type': 'OBJECT', 'properties': {}},
      },
      ...VoiceAgentOrchestratedDeclarations.declarations,
      ...VoiceAgentSystemTools.declarations,
      ...VoiceAgentUiTools.declarations,
    ],
  },
];
