// nano_phone_mcp_tools.dart — Catálogo MCP expuesto por NanoPhoneMcpServer a agentes externos.
// QUÉ HACE: Publica los esquemas JSON-RPC 2.0 de pantalla, documentos, matemática, automatización
//   completa de Nano Browser (DOM, Red en vivo, navegación, pestañas, scroll) y Plugin PC7.
// CÓMO FUNCIONA: Es devuelto en `tools/list` por [NanoPhoneMcpServer] y despachado bajo PolicyEngine.
// POR QUÉ EXISTE: Permite automatizar todo Nano Browser desde clientes MCP externos (< 199 líneas).

import 'nano_phone_mcp_browser_tools.dart';

const List<Map<String, dynamic>> kNanoPhoneMcpToolSchemas = [
  {
    'name': 'read_screen',
    'description': 'Leer texto y árbol UI actual de la pantalla del teléfono.',
    'inputSchema': {'type': 'object', 'properties': {}},
  },
  {
    'name': 'screen',
    'description': 'Describir elementos interactivos visibles en pantalla.',
    'inputSchema': {'type': 'object', 'properties': {}},
  },
  {
    'name': 'tap',
    'description': 'Tocar un elemento por texto, selector o coordenadas.',
    'inputSchema': {
      'type': 'object',
      'properties': {'selector': {'type': 'string'}},
      'required': ['selector'],
    },
  },
  {
    'name': 'write',
    'description': 'Escribir texto en un campo enfocado o selector.',
    'inputSchema': {
      'type': 'object',
      'properties': {'selector': {'type': 'string'}, 'text': {'type': 'string'}},
      'required': ['selector', 'text'],
    },
  },
  {
    'name': 'swipe',
    'description': 'Deslizar pantalla (dirección o coordenadas).',
    'inputSchema': {'type': 'object', 'properties': {'direction': {'type': 'string'}}},
  },
  {
    'name': 'launch_app',
    'description': 'Abrir una app instalada por nombre o paquete.',
    'inputSchema': {
      'type': 'object',
      'properties': {'text': {'type': 'string'}},
      'required': ['text'],
    },
  },
  {
    'name': 'back',
    'description': 'Presionar botón Atrás del sistema.',
    'inputSchema': {'type': 'object', 'properties': {}},
  },
  {
    'name': 'home',
    'description': 'Ir a la pantalla de inicio del teléfono.',
    'inputSchema': {'type': 'object', 'properties': {}},
  },
  {
    'name': 'doc.analyze',
    'description': 'Escanear y analizar documento local (PDF, OCR, Word, Excel, CSV, TXT).',
    'inputSchema': {
      'type': 'object',
      'properties': {'path': {'type': 'string'}, 'text': {'type': 'string'}},
    },
  },
  {
    'name': 'doc.query',
    'description': 'Consulta RAG dentro de un documento del teléfono.',
    'inputSchema': {
      'type': 'object',
      'properties': {'path': {'type': 'string'}, 'text': {'type': 'string'}},
      'required': ['text'],
    },
  },
  {
    'name': 'math.evaluate',
    'description': 'Evaluar matemática determinista, estadística, derivadas e integrales.',
    'inputSchema': {
      'type': 'object',
      'properties': {'text': {'type': 'string'}},
      'required': ['text'],
    },
  },
  {
    'name': 'logic.evaluate',
    'description': 'Evaluar fórmulas lógicas proposicionales o detectar contradicciones.',
    'inputSchema': {
      'type': 'object',
      'properties': {'text': {'type': 'string'}},
      'required': ['text'],
    },
  },
  ...kNanoPhoneMcpBrowserToolSchemas,
];
