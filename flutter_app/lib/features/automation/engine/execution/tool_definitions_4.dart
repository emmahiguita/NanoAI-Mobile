// tool_definitions_4.dart — Definiciones canónicas de Browser AI, Navegación Web, PC7 y Shizuku.
// QUÉ HACE: Registra herramientas de automatización del navegador (`browser.read_page`,
//   `browser.inspect_services`, `browser.scroll`, `browser.nav`, `pc7.query_docs`), IA web y MCP.
// CÓMO FUNCIONA: Expone metadatos de timeout y `promptSyntax` consumidos por `ToolRegistry.builtin`.
// POR QUÉ EXISTE: Permite que modelos locales/remotos y servidores MCP invoquen el navegador (< 199 líneas).

part of 'tool_registry.dart';

const _toolDefinitions4 = <ToolDefinition>[
  ToolDefinition(
    name: 'browser_ai_query',
    timeout: Duration(minutes: 3),
    description:
        'Consultar a modelos de IA en navegador web (Gemini, ChatGPT, DeepSeek, Claude) en segundo plano (headless) sin abrir ventanas visibles',
    promptSyntax:
        '{"tool":"browser_ai_query","provider":"gemini|chatgpt|deepseek|claude","prompt":"<consulta>"}',
  ),
  ToolDefinition(
    name: 'browser.ai.ask',
    timeout: Duration(minutes: 3),
    description: 'Consultar modelo en navegador (ChatGPT, Gemini, DeepSeek)',
    promptSyntax:
        '{"tool":"browser.ai.ask","args":{"prompt":"<texto>","provider":"auto|chatgpt|deepseek|gemini"}}',
  ),
  ToolDefinition(
    name: 'browser.ai.providers',
    timeout: Duration(seconds: 15),
    description: 'Listar proveedores de IA activos en navegador web',
    promptSyntax: '{"tool":"browser.ai.providers"}',
  ),
  ToolDefinition(
    name: 'browser.ai.open',
    timeout: Duration(seconds: 15),
    description: 'Abrir pestaña de proveedor web de IA en navegador',
  ),
  ToolDefinition(
    name: 'browser.ai.get_response',
    timeout: Duration(seconds: 15),
    description: 'Obtener última respuesta del proveedor web de IA',
  ),
  ToolDefinition(
    name: 'browser.read_page',
    timeout: Duration(seconds: 15),
    description:
        'Extraer texto renderizado real, encabezados y enlaces del DOM vivo de la pestaña activa en Nano Browser',
    promptSyntax: '{"tool":"browser.read_page"}',
  ),
  ToolDefinition(
    name: 'browser.inspect_services',
    timeout: Duration(seconds: 15),
    description:
        'Auditar en tiempo real tráfico HTTP/Fetch/XHR/WS, bloqueos, consola JS/nativa, cookies HttpOnly y stack en Nano Browser',
    promptSyntax: '{"tool":"browser.inspect_services"}',
  ),
  ToolDefinition(
    name: 'browser.scroll',
    timeout: Duration(seconds: 10),
    description:
        'Desplazar el viewport web en Nano Browser (down, up, top, bottom o hacia un selector CSS)',
    promptSyntax:
        '{"tool":"browser.scroll","args":{"direction":"down|up|top|bottom","selector":"<opcional>"}}',
  ),
  ToolDefinition(
    name: 'browser.nav',
    timeout: Duration(seconds: 10),
    description:
        'Controlar historial y pestañas de Nano Browser (back, forward, reload, select_tab, close_tab)',
    promptSyntax:
        '{"tool":"browser.nav","args":{"action":"back|forward|reload|select_tab|close_tab","target":"<tab_id_o_indice>"}}',
  ),
  ToolDefinition(
    name: 'pc7.query_docs',
    timeout: Duration(seconds: 20),
    description:
        'Consultar documentación oficial actualizada de una librería o SDK mediante el Plugin PC7 (Context7 MCP)',
    promptSyntax:
        '{"tool":"pc7.query_docs","args":{"library":"<nombre_o_id>","query":"<consulta_tecnica>"}}',
  ),
  ToolDefinition(
    name: 'browser.audit_security',
    timeout: Duration(seconds: 25),
    description:
        'Ejecutar auditoría real DNS, TLS X.509, puertos TCP, cabeceras HTTP/CORS/CSP, cookies e higiene DOM',
    promptSyntax:
        '{"tool":"browser.audit_security","args":{"url":"<opcional_si_hay_pestana>"}}',
  ),
  ToolDefinition(
    name: 'browser.hover',
    timeout: Duration(seconds: 10),
    description:
        'Desencadenar hover real (mouseover/mouseenter) sobre un @id o selector CSS incluyendo Shadow DOM',
    promptSyntax: '{"tool":"browser.hover","args":{"selector":"@1 o selector CSS"}}',
  ),
  ToolDefinition(
    name: 'browser.press_key',
    timeout: Duration(seconds: 10),
    description:
        'Enviar tecla real (Enter, Tab, Escape, ArrowDown/Up) al elemento o foco actual en Nano Browser',
    promptSyntax:
        '{"tool":"browser.press_key","args":{"key":"Enter","selector":"<opcional>"}}',
  ),
  ToolDefinition(
    name: 'browser.extract_structured',
    timeout: Duration(seconds: 15),
    description:
        'Extraer tablas, formularios, enlaces, media y metadatos estructurados del DOM vivo',
    promptSyntax: '{"tool":"browser.extract_structured"}',
  ),
  ToolDefinition(
    name: 'browser.eval_js',
    timeout: Duration(seconds: 15),
    description:
        'Evaluar expresión JavaScript controlada sobre la pestaña activa en Nano Browser',
    promptSyntax: '{"tool":"browser.eval_js","args":{"script":"<js>"}}',
  ),
  ToolDefinition(
    name: 'browser.run_flow',
    timeout: Duration(seconds: 45),
    description:
        'Ejecutar flujo secuencial web (navigate, wait_for, fill, click, hover, press_key, scroll, extract) hasta 20 pasos',
    promptSyntax:
        '{"tool":"browser.run_flow","args":{"steps":[{"action":"click","selector":"@1"}]}}',
  ),
  ToolDefinition(
    name: 'shizuku_query_package',
    timeout: Duration(seconds: 15),
    description:
        'Consultar metadatos de un paquete con privilegios Shizuku (solo lectura)',
  ),
  ToolDefinition(
    name: 'force_stop_package',
    timeout: Duration(seconds: 15),
    description: 'Detener una aplicación con privilegios Shizuku (reversible)',
  ),
  ToolDefinition(
    name: 'install_package',
    timeout: Duration(seconds: 60),
    description: 'Instalar un APK local con privilegios Shizuku (irreversible)',
  ),
  ToolDefinition(
    name: 'grant_specific_permission',
    timeout: Duration(seconds: 15),
    description: 'Conceder un permiso runtime a un paquete con Shizuku',
  ),
  ToolDefinition(
    name: 'mcp.read',
    timeout: Duration(seconds: 15),
    description: 'Ejecutar una herramienta MCP de solo lectura',
    promptSyntax: '{"tool":"mcp.read","args":{"mcpTool":"<tool_id>"}}',
  ),
];

/// Aliases cortos y comandos DSL para herramientas web en Nano Browser.
const _browserAutomationAliases = <String, String>{
  'browser_inspect_services': 'browser.inspect_services',
  'devtools': 'browser.inspect_services',
  'red_web': 'browser.inspect_services',
  'browser.back': 'browser.nav',
  'browser.forward': 'browser.nav',
  'browser.reload': 'browser.nav',
  'browser.select_tab': 'browser.nav',
  'browser.close_tab': 'browser.nav',
  'hover': 'browser.hover',
  'press_key': 'browser.press_key',
  'key': 'browser.press_key',
  'extract_web': 'browser.extract_structured',
  'eval_js': 'browser.eval_js',
  'flow': 'browser.run_flow',
  'run_flow': 'browser.run_flow',
};
