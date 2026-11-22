part of 'tool_registry.dart';

/// Herramientas registradas: conserva sintaxis, timeout y compatibilidad.
const _toolDefinitions5 = <ToolDefinition>[
  ToolDefinition(
    name: 'mcp.device',
    timeout: Duration(seconds: 20),
    description:
        'Ejecutar una herramienta MCP que interactúa con el dispositivo',
  ),
  ToolDefinition(
    name: 'mcp.externalWrite',
    timeout: Duration(seconds: 30),
    description:
        'Ejecutar una herramienta MCP con efectos de escritura externa',
    promptSyntax: '{"tool":"mcp.externalWrite","args":{"mcpTool":"<tool_id>"}}',
  ),
  ToolDefinition(
    name: 'mcp.privileged',
    timeout: Duration(seconds: 30),
    description: 'Ejecutar una herramienta MCP con privilegios de sistema',
  ),
  ToolDefinition(
    name: 'dev.inspect_app',
    timeout: Duration(seconds: 20),
    description:
        'Inspeccionar paquete de aplicación instalada, componentes, SDK y permisos',
    promptSyntax:
        '{"tool":"dev.inspect_app","args":{"package":"<package_name>"}}',
  ),
  ToolDefinition(
    name: 'dev.diagnostics',
    timeout: Duration(seconds: 15),
    description:
        'Obtener diagnóstico completo de hardware, SO, capacidades y estado del agente',
    promptSyntax: '{"tool":"dev.diagnostics"}',
  ),
  ToolDefinition(
    name: 'dev.adb',
    timeout: Duration(seconds: 25),
    description:
        'Controlar ADB inalámbrico para emparejar, conectar o ejecutar comandos shell',
    promptSyntax:
        '{"tool":"dev.adb","args":{"subcommand":"devices|shell|connect|pair"}}',
  ),
  ToolDefinition(
    name: 'dev.run_benchmark',
    timeout: Duration(seconds: 30),
    description:
        'Ejecutar benchmark factual de automatización, latencia, auto-reparación y consumo',
    promptSyntax: '{"tool":"dev.run_benchmark"}',
  ),
  ToolDefinition(
    name: 'browser.inspect_dom',
    timeout: Duration(seconds: 15),
    description:
        'Inspeccionar inputs, botones y selectores visibles en el DOM activo de Nano Browser',
    promptSyntax: '{"tool":"browser.inspect_dom"}',
  ),
  ToolDefinition(
    name: 'browser.wait_for',
    timeout: Duration(seconds: 15),
    description: 'Esperar a que un selector CSS sea visible en Nano Browser',
    promptSyntax: '{"tool":"browser.wait_for","selector":"<selector_css>","timeoutMs":5000}',
  ),
  ToolDefinition(
    name: 'browser.fill_form',
    timeout: Duration(seconds: 15),
    description:
        'Rellenar de forma segura un campo de formulario en Nano Browser (bloquea contraseñas)',
    promptSyntax:
        '{"tool":"browser.fill_form","selector":"<selector_css_o_name>","text":"<valor>"}',
  ),
  ToolDefinition(
    name: 'browser.click',
    timeout: Duration(seconds: 15),
    description:
        'Hacer clic sobre un botón o enlace en Nano Browser (bloquea compras sin confirmación)',
    promptSyntax: '{"tool":"browser.click","selector":"<selector_o_texto>"}',
  ),
  ToolDefinition(
    name: 'browser.download',
    timeout: Duration(seconds: 30),
    description: 'Descargar un recurso verificado desde Nano Browser',
    promptSyntax: '{"tool":"browser.download","text":"<url>"}',
  ),
  ToolDefinition(
    name: 'browser.list_tabs',
    timeout: Duration(seconds: 5),
    description: 'Listar las pestañas abiertas y la pestaña activa en Nano Browser',
    promptSyntax: '{"tool":"browser.list_tabs"}',
  ),
  ToolDefinition(
    name: 'linux.agy',
    timeout: Duration(seconds: 90),
    description:
        'Ejecutar el agente autónomo Antigravity CLI (agy) en modo headless estructurado sobre NanoShell',
    promptSyntax:
        '{"tool":"linux.agy","text":"<instruccion>","args":{"model":"gemini-3.8-flash-high"}}',
  ),
  ToolDefinition(
    name: 'personal.getStyle',
    timeout: Duration(seconds: 10),
    description:
        'Consultar el perfil de estilo personal del dueño mediante ToolRouter formal',
    promptSyntax: '{"tool":"personal.getStyle"}',
  ),
  ToolDefinition(
    name: 'personal.findExamples',
    timeout: Duration(seconds: 10),
    description:
        'Buscar ejemplos reales del estilo personal mediante ToolRouter formal',
    promptSyntax: '{"tool":"personal.findExamples","text":"<consulta>"}',
  ),
  ToolDefinition(
    name: 'doc.analyze',
    timeout: Duration(seconds: 30),
    description:
        'Escanear y analizar un documento (PDF, imagen OCR, CSV, JSON, TXT) con análisis lingüístico, lógico, matemático y resumen',
    promptSyntax: '{"tool":"doc.analyze","args":{"path":"<ruta_o_texto>"}}',
  ),
  ToolDefinition(
    name: 'doc.summarize',
    timeout: Duration(seconds: 25),
    description:
        'Resumir de forma estructurada un documento o texto extenso',
    promptSyntax: '{"tool":"doc.summarize","text":"<texto_o_ruta>"}',
  ),
  ToolDefinition(
    name: 'doc.draft',
    timeout: Duration(seconds: 30),
    description:
        'Redactar informe analítico, resumen ejecutivo, respuesta formal o checklist desde un documento y guardar PDF opcional',
    promptSyntax:
        '{"tool":"doc.draft","args":{"style":"executive_summary|analytical_report|formal_reply|checklist","savePdf":false}}',
  ),
  ToolDefinition(
    name: 'doc.query',
    timeout: Duration(seconds: 25),
    description:
        'Buscar y extraer fragmentos relevantes dentro de un documento (PDF, Word, Excel, PowerPoint, texto)',
    promptSyntax: '{"tool":"doc.query","text":"<pregunta>","args":{"path":"<ruta>"}}',
  ),
  ToolDefinition(
    name: 'doc.library_query',
    timeout: Duration(seconds: 40),
    description:
        'Buscar y recuperar fragmentos relevantes en toda la biblioteca de documentos del negocio (RAG multi-documento)',
    promptSyntax: '{"tool":"doc.library_query","text":"<pregunta>","args":{"business":"General"}}',
  ),
  ToolDefinition(
    name: 'doc.compare',
    timeout: Duration(seconds: 35),
    description:
        'Comparar dos documentos en métricas, cifras, reglas lógicas y contradicciones',
    promptSyntax: '{"tool":"doc.compare","args":{"pathA":"<ruta1>","pathB":"<ruta2>"}}',
  ),
  ToolDefinition(
    name: 'math.evaluate',
    timeout: Duration(seconds: 10),
    description:
        'Evaluar expresiones matemáticas, porcentajes y ecuaciones lineales de forma determinista',
    promptSyntax: '{"tool":"math.evaluate","text":"<expresion>"}',
  ),
  ToolDefinition(
    name: 'logic.evaluate',
    timeout: Duration(seconds: 10),
    description:
        'Evaluar fórmulas lógicas proposicionales, tablas de verdad o detectar reglas y contradicciones en texto',
    promptSyntax: '{"tool":"logic.evaluate","text":"<formula_o_texto>"}',
  ),
];
