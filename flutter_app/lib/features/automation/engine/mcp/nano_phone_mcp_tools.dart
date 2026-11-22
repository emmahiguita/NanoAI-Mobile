/// Catálogo de herramientas MCP expuestas por [NanoPhoneMcpServer] para
/// clientes externos (Claude Code, Codex, Cursor, Antigravity) al estilo Poki+.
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
      'properties': {
        'selector': {'type': 'string'},
        'text': {'type': 'string'},
      },
      'required': ['selector', 'text'],
    },
  },
  {
    'name': 'swipe',
    'description': 'Deslizar pantalla (dirección o coordenadas).',
    'inputSchema': {
      'type': 'object',
      'properties': {'direction': {'type': 'string'}},
    },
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
    'description': 'Escanear y analizar documento local (PDF, OCR, Word, Excel, PowerPoint, CSV, TXT).',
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
    'description': 'Evaluar matemática determinista, estadística, derivadas, integrales y sistemas.',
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
  {
    'name': 'browser.open',
    'description': 'Abrir una URL HTTPS en el navegador integrado de Nano.',
    'inputSchema': {
      'type': 'object',
      'properties': {'url': {'type': 'string'}},
      'required': ['url'],
    },
  },
  {
    'name': 'browser.inspect_dom',
    'description': 'Inspeccionar estructura DOM interactiva de la pestaña activa.',
    'inputSchema': {'type': 'object', 'properties': {}},
  },
  {
    'name': 'browser.extract',
    'description': 'Extraer contenido textual limpio de una URL.',
    'inputSchema': {
      'type': 'object',
      'properties': {'url': {'type': 'string'}},
      'required': ['url'],
    },
  },
  {
    'name': 'browser.fill_form',
    'description': 'Rellenar un campo del DOM por selector CSS.',
    'inputSchema': {
      'type': 'object',
      'properties': {
        'selector': {'type': 'string'},
        'text': {'type': 'string'},
      },
      'required': ['selector', 'text'],
    },
  },
];
