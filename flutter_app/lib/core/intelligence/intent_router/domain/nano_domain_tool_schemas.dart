// nano_domain_tool_schemas.dart — Esquemas JSON estándar de herramientas para Cactus Needle 3.
// QUÉ HACE: Construye las especificaciones formales de herramientas (OpenAI / Cactus JSON Schema)
//          para los dominios de NanoIntentDomain.
// POR QUÉ: Needle 3 requiere las definiciones con tipos y descripciones para extraer
//          llamadas con alta confianza y precisión de argumentos (< 150 líneas).
library;

import 'nano_intent_domain.dart';
part 'nano_domain_tool_schemas_os.part.dart';

class NanoDomainToolSchemas {
  const NanoDomainToolSchemas._();

  static List<Map<String, dynamic>> schemasFor(NanoIntentDomain domain) {
    switch (domain) {
      case NanoIntentDomain.messaging:
        return const [
          {
            'name': 'whatsapp.send_message',
            'description': 'Send a WhatsApp message to a contact or phone number',
            'parameters': {
              'type': 'object',
              'properties': {
                'contact': {'type': 'string', 'description': 'Contact name or phone number'},
                'text': {'type': 'string', 'description': 'Message body text'},
              },
              'required': ['contact', 'text'],
            },
          },
          {
            'name': 'whatsapp.open_chat',
            'description': 'Open WhatsApp conversation with a contact',
            'parameters': {
              'type': 'object',
              'properties': {
                'contact': {'type': 'string', 'description': 'Contact name or phone number'},
              },
              'required': ['contact'],
            },
          },
          {
            'name': 'telegram.send_message',
            'description': 'Send a Telegram message to a username or chat',
            'parameters': {
              'type': 'object',
              'properties': {
                'contact': {'type': 'string', 'description': 'Username or recipient'},
                'text': {'type': 'string', 'description': 'Message body text'},
              },
              'required': ['contact', 'text'],
            },
          },
          {
            'name': 'telegram.open_chat',
            'description': 'Open a Telegram chat with a user or channel',
            'parameters': {
              'type': 'object',
              'properties': {
                'contact': {'type': 'string', 'description': 'Username or chat identifier'},
              },
              'required': ['contact'],
            },
          },
        ];

      case NanoIntentDomain.browser:
        return const [
          {
            'name': 'open_url',
            'description': 'Open a web URL in browser',
            'parameters': {
              'type': 'object',
              'properties': {
                'url': {'type': 'string', 'description': 'Valid HTTP/HTTPS web address'},
              },
              'required': ['url'],
            },
          },
          {
            'name': 'search_knowledge',
            'description': 'Search the web or local knowledge base',
            'parameters': {
              'type': 'object',
              'properties': {
                'query': {'type': 'string', 'description': 'Search query keywords'},
              },
              'required': ['query'],
            },
          },
          {
            'name': 'fetch_web',
            'description': 'Fetch text content or raw HTML of a web page',
            'parameters': {
              'type': 'object',
              'properties': {
                'url': {'type': 'string', 'description': 'URL to fetch'},
              },
              'required': ['url'],
            },
          },
        ];

      case NanoIntentDomain.android:
      case NanoIntentDomain.terminal:
      case NanoIntentDomain.system:
        return _NanoDomainToolSchemasOs._osSchemasFor(domain);

      case NanoIntentDomain.generalLlm:
        return const [];
    }
  }
}
