// nano_phone_mcp_browser_tools.dart — Esquemas MCP del Subsistema Browser y PC7.
// QUÉ HACE: Centraliza los esquemas JSON-RPC 2.0 de navegación, inspección DOM/Red,
//   auditoría web, automatización con Shadow DOM (`[data-nano-id]`) y flujos multi-paso.
// CÓMO FUNCIONA: Exporta [kNanoPhoneMcpBrowserToolSchemas] consumido por `nano_phone_mcp_tools.dart`.
// POR QUÉ EXISTE: Mantener todos los esquemas MCP modulares y estrictamente < 199 líneas.

const List<Map<String, dynamic>> kNanoPhoneMcpBrowserToolSchemas = [
  {
    'name': 'browser.navigate',
    'description': 'Navegar la pestaña activa de Nano Browser a una URL (o abrir nueva con newTab).',
    'inputSchema': {
      'type': 'object',
      'properties': {'url': {'type': 'string'}, 'newTab': {'type': 'boolean'}},
      'required': ['url'],
    },
  },
  {
    'name': 'browser.open',
    'description': 'Abrir una nueva pestaña HTTPS en el navegador integrado de Nano.',
    'inputSchema': {
      'type': 'object',
      'properties': {'url': {'type': 'string'}},
      'required': ['url'],
    },
  },
  {
    'name': 'browser.read_page',
    'description': 'Leer el contenido textual y enlaces ya renderizados en el DOM vivo de Nano Browser.',
    'inputSchema': {'type': 'object', 'properties': {'url': {'type': 'string'}}},
  },
  {
    'name': 'browser.inspect_dom',
    'description': 'Indexar inputs, selects y botones visibles con @id ([data-nano-id]) incluyendo Shadow DOM.',
    'inputSchema': {'type': 'object', 'properties': {}},
  },
  {
    'name': 'browser.extract_structured',
    'description': 'Extraer tablas, formularios, enlaces, media y metadatos estructurados del DOM vivo.',
    'inputSchema': {'type': 'object', 'properties': {}},
  },
  {
    'name': 'browser.inspect_services',
    'description': 'Auditar tráfico HTTP/Fetch/XHR/WS en tiempo real, bloqueos, consola, cookies HttpOnly y stack.',
    'inputSchema': {'type': 'object', 'properties': {}},
  },
  {
    'name': 'browser.wait_for',
    'description': 'Esperar hasta que un selector CSS o @id sea visible en Nano Browser.',
    'inputSchema': {
      'type': 'object',
      'properties': {'selector': {'type': 'string'}, 'timeoutMs': {'type': 'integer'}},
      'required': ['selector'],
    },
  },
  {
    'name': 'browser.scroll',
    'description': 'Desplazar página en Nano Browser (down, up, top, bottom o hacia selector CSS).',
    'inputSchema': {
      'type': 'object',
      'properties': {'direction': {'type': 'string'}, 'selector': {'type': 'string'}},
    },
  },
  {
    'name': 'browser.nav',
    'description': 'Controlar historial y pestañas (back, forward, reload, select_tab, close_tab).',
    'inputSchema': {
      'type': 'object',
      'properties': {'action': {'type': 'string'}, 'target': {'type': 'string'}},
      'required': ['action'],
    },
  },
  {
    'name': 'browser.list_tabs',
    'description': 'Listar todas las pestañas abiertas y su estado en Nano Browser.',
    'inputSchema': {'type': 'object', 'properties': {}},
  },
  {
    'name': 'browser.fill_form',
    'description': 'Rellenar campo controlado (React/Vue/Select) por @id o selector bloqueando secretos.',
    'inputSchema': {
      'type': 'object',
      'properties': {'selector': {'type': 'string'}, 'text': {'type': 'string'}, 'submit': {'type': 'boolean'}},
      'required': ['selector', 'text'],
    },
  },
  {
    'name': 'browser.click',
    'description': 'Hacer clic sobre un elemento por @id, selector CSS o texto visible en Nano Browser.',
    'inputSchema': {
      'type': 'object',
      'properties': {'selector': {'type': 'string'}},
      'required': ['selector'],
    },
  },
  {
    'name': 'browser.hover',
    'description': 'Desencadenar hover real (mouseover/mouseenter) sobre un @id o selector CSS.',
    'inputSchema': {
      'type': 'object',
      'properties': {'selector': {'type': 'string'}},
      'required': ['selector'],
    },
  },
  {
    'name': 'browser.press_key',
    'description': 'Enviar tecla real (Enter, Tab, Escape, ArrowDown/Up) al elemento o foco actual.',
    'inputSchema': {
      'type': 'object',
      'properties': {'key': {'type': 'string'}, 'selector': {'type': 'string'}},
      'required': ['key'],
    },
  },
  {
    'name': 'browser.eval_js',
    'description': 'Evaluar JavaScript controlado sobre la pestaña activa en Nano Browser.',
    'inputSchema': {
      'type': 'object',
      'properties': {'script': {'type': 'string'}},
      'required': ['script'],
    },
  },
  {
    'name': 'browser.run_flow',
    'description': 'Ejecutar flujo secuencial web multi-paso (hasta 20 pasos) en Nano Browser.',
    'inputSchema': {
      'type': 'object',
      'properties': {'steps': {'type': 'array'}},
      'required': ['steps'],
    },
  },
  {
    'name': 'pc7.query_docs',
    'description': 'Consultar documentación oficial en vivo vía Plugin PC7 (Context7 MCP).',
    'inputSchema': {
      'type': 'object',
      'properties': {'library': {'type': 'string'}, 'query': {'type': 'string'}},
      'required': ['library', 'query'],
    },
  },
  {
    'name': 'browser.audit_security',
    'description': 'Auditar seguridad real del sitio abierto (TLS X.509, DNS, TCP ports, CSP/HSTS/CORS, Cookies, DOM).',
    'inputSchema': {'type': 'object', 'properties': {'url': {'type': 'string'}}},
  },
];
