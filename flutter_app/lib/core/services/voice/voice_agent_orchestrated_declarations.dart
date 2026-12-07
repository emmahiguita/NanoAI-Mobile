/// Declaraciones de herramientas orquestadas para el agente de voz (Gemini Live).
///
/// QUÉ HACE: declara el esquema JSON de herramientas end-to-end para mensajería
/// verificada, resolución de contactos, confirmación vocal y Nano Browser/YouTube.
/// CÓMO FUNCIONA: se incluye en `VoiceAgentTools.declarations` y se despacha al
/// `VoiceActionOrchestrator.shared`.
/// POR QUÉ EXISTE: mantiene `voice_agent_tools.dart` por debajo de 190 líneas (SRP).
abstract final class VoiceAgentOrchestratedDeclarations {
  static List<Map<String, dynamic>> get declarations => const [
    {
      'name': 'return_to_nano',
      'description': 'Regresa a la aplicación Nano Mobile desde cualquier otra app.',
      'parameters': {'type': 'OBJECT', 'properties': {}},
    },
    {
      'name': 'find_contact',
      'description': 'Busca un contacto en la agenda real del teléfono antes de abrir chat o enviar.',
      'parameters': {
        'type': 'OBJECT',
        'properties': {
          'query': {'type': 'STRING', 'description': 'Nombre o número del contacto'},
        },
        'required': ['query'],
      },
    },
    {
      'name': 'open_chat',
      'description': 'Abre una conversación con un contacto verificado en WhatsApp o Telegram.',
      'parameters': {
        'type': 'OBJECT',
        'properties': {
          'recipient': {'type': 'STRING', 'description': 'Nombre, @usuario o número del contacto'},
          'app': {'type': 'STRING', 'description': 'whatsapp o telegram'},
        },
        'required': ['recipient'],
      },
    },
    {
      'name': 'compose_message',
      'description': 'Prepara un borrador de mensaje en WhatsApp o Telegram sin enviarlo automáticamente.',
      'parameters': {
        'type': 'OBJECT',
        'properties': {
          'recipient': {'type': 'STRING', 'description': 'Contacto o pronombre contextual'},
          'message': {'type': 'STRING', 'description': 'Texto exacto del borrador'},
          'app': {'type': 'STRING', 'description': 'whatsapp o telegram'},
        },
        'required': ['message'],
      },
    },
    {
      'name': 'send_message',
      'description': 'Inicia envío de mensaje en WhatsApp o Telegram. Exige confirmación vocal explícita del usuario.',
      'parameters': {
        'type': 'OBJECT',
        'properties': {
          'recipient': {'type': 'STRING', 'description': 'Contacto o pronombre (usa contexto si se omite)'},
          'message': {'type': 'STRING', 'description': 'Texto exacto a enviar'},
          'app': {'type': 'STRING', 'description': 'whatsapp o telegram'},
        },
        'required': ['message'],
      },
    },
    {
      'name': 'confirm_pending_action',
      'description': 'Confirma, selecciona candidato o cancela una acción pendiente (ej. "sí", "el segundo", "cancela").',
      'parameters': {
        'type': 'OBJECT',
        'properties': {
          'response': {'type': 'STRING', 'description': 'Respuesta hablada del usuario'},
        },
        'required': ['response'],
      },
    },
    {
      'name': 'open_nano_browser',
      'description': 'Abre el navegador integrado Nano Browser en una URL opcional.',
      'parameters': {
        'type': 'OBJECT',
        'properties': {
          'url': {'type': 'STRING', 'description': 'URL opcional a abrir'},
        },
      },
    },
    {
      'name': 'search_youtube',
      'description': 'Busca un video o canción en YouTube oficial dentro de Nano Browser.',
      'parameters': {
        'type': 'OBJECT',
        'properties': {
          'query': {'type': 'STRING', 'description': 'Canción, artista o tema a buscar'},
        },
        'required': ['query'],
      },
    },
    {
      'name': 'play_video',
      'description': 'Reproduce un video en Nano Browser (o busca y abre primero si se indica query) reportando estado real.',
      'parameters': {
        'type': 'OBJECT',
        'properties': {
          'query': {'type': 'STRING', 'description': 'Búsqueda opcional antes de reproducir'},
        },
      },
    },
    {
      'name': 'pause_video',
      'description': 'Pausa la reproducción de video activa dentro de Nano Browser.',
      'parameters': {'type': 'OBJECT', 'properties': {}},
    },
    {
      'name': 'send_email',
      'description': 'Abre un borrador de correo en la app de correo con destinatario, asunto y cuerpo. Pide confirmación antes de abrir.',
      'parameters': {
        'type': 'OBJECT',
        'properties': {
          'to': {'type': 'STRING', 'description': 'Correo electrónico del destinatario'},
          'subject': {'type': 'STRING', 'description': 'Asunto opcional del correo'},
          'body': {'type': 'STRING', 'description': 'Cuerpo opcional del correo'},
        },
        'required': ['to'],
      },
    },
    {
      'name': 'send_sms',
      'description': 'Abre un borrador de SMS en Mensajes con el texto ya escrito. Pide confirmación antes de abrir.',
      'parameters': {
        'type': 'OBJECT',
        'properties': {
          'number': {'type': 'STRING', 'description': 'Número o contacto destino'},
          'body': {'type': 'STRING', 'description': 'Texto del SMS'},
        },
        'required': ['number'],
      },
    },
    {
      'name': 'add_calendar_event',
      'description': 'Abre el calendario del sistema en una fecha y hora para confirmar un evento.',
      'parameters': {
        'type': 'OBJECT',
        'properties': {
          'title': {'type': 'STRING', 'description': 'Título del evento'},
          'when': {'type': 'STRING', 'description': 'Texto libre de fecha/hora (ej. "mañana a las 15:30")'},
        },
        'required': ['title'],
      },
    },
  ];
}
