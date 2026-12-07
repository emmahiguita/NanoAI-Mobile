// mcp_store_default_items.part.dart — Catálogo base de servidores MCP conectables en Nano.
//
// QUÉ HACE:
// Declara los conectores MCP verificados y plantillas configurables, incluyendo PC7 (Context7).
//
// CÓMO FUNCIONA:
// Provee la lista estática ` _defaultStoreItems` consumida por [McpStoreCatalog].
//
// POR QUÉ EXISTE:
// Mantiene `mcp_store_catalog.dart` por debajo del límite estricto de 200 líneas (SRP).

part of 'mcp_store_catalog.dart';

const List<McpStoreItem> _defaultStoreItems = [
  McpStoreItem(
    id: 'device',
    name: 'Local Device Inspector',
    author: 'NanoAI',
    category: McpStoreCategory.system,
    description: 'Herramientas MCP locales implementadas por Nano para Android.',
    repositoryUrl: '',
    defaultEndpoint: 'local://android.device',
    transport: McpTransportKind.androidBinder,
    isVerified: true,
    tags: ['android', 'local', 'accessibility', 'hardware'],
  ),
  McpStoreItem(
    id: 'mcp.context7.remote',
    name: 'PC7 · Context7 Docs MCP',
    author: 'Upstash · Context7',
    category: McpStoreCategory.developer,
    description:
        'Plugin PC7 oficial para consultar documentación actualizada y código real de cualquier librería vía Streamable HTTP.',
    repositoryUrl: 'https://github.com/upstash/context7',
    defaultEndpoint: 'https://mcp.context7.com/mcp',
    transport: McpTransportKind.streamableHttp,
    isVerified: true,
    tags: ['pc7', 'context7', 'docs', 'sdk', 'browser', 'developer'],
    sampleTools: ['resolve-library-id', 'query-docs'],
  ),
  McpStoreItem(
    id: 'mcp.sqlite.local',
    name: 'SQLite Database MCP (Plantilla)',
    author: 'Configurable · HTTP/LAN',
    category: McpStoreCategory.developer,
    description:
        'Plantilla configurable para consultar bases de datos SQLite; las herramientas reales se descubren al conectar.',
    repositoryUrl: 'https://github.com/modelcontextprotocol/servers',
    defaultEndpoint: 'http://localhost:8000/mcp/sqlite',
    transport: McpTransportKind.streamableHttp,
    tags: ['database', 'sqlite', 'sql', 'queries'],
    sampleTools: ['read_query', 'write_query', 'list_tables', 'describe_table'],
  ),
  McpStoreItem(
    id: 'mcp.github.remote',
    name: 'GitHub MCP (Plantilla)',
    author: 'GitHub · Requiere Token',
    category: McpStoreCategory.developer,
    description:
        'Plantilla configurable para repositorios, issues y commits con token; el catálogo se descubre tras autenticar.',
    repositoryUrl: 'https://github.com/modelcontextprotocol/servers/tree/main/src/github',
    defaultEndpoint: 'https://api.githubcopilot.com/mcp',
    transport: McpTransportKind.streamableHttp,
    tags: ['github', 'git', 'issues', 'code'],
    sampleTools: ['search_repositories', 'get_file_contents', 'create_issue'],
  ),
  McpStoreItem(
    id: 'mcp.homeassistant.remote',
    name: 'Home Assistant Domótica (Plantilla)',
    author: 'Home Assistant · LAN',
    category: McpStoreCategory.productivity,
    description:
        'Plantilla configurable para luces, sensores e interruptores locales; las entidades se descubren al conectar.',
    repositoryUrl: 'https://github.com/home-assistant/core',
    defaultEndpoint: 'http://homeassistant.local:8123/api/mcp',
    transport: McpTransportKind.streamableHttp,
    tags: ['homeassistant', 'iot', 'domotica', 'smart-home'],
    sampleTools: ['get_state', 'call_service', 'list_entities'],
  ),
  McpStoreItem(
    id: 'meta.whatsapp_business_tools',
    name: 'WhatsApp Business Tools',
    author: 'Meta',
    category: McpStoreCategory.productivity,
    description:
        'Plantilla de WhatsApp Business con endpoints de mensajería empresarial y plantillas.',
    repositoryUrl:
        'https://developers.facebook.com/documentation/mcp/whatsapp-business-tools-mcp',
    defaultEndpoint: 'https://mcp.facebook.com/whatsapp_business_tools',
    transport: McpTransportKind.streamableHttp,
    tags: ['whatsapp', 'business', 'meta', 'official'],
    sampleTools: [
      'whatsapp_biz_businesses',
      'whatsapp_biz_list_templates',
      'whatsapp_biz_send_message',
    ],
  ),
  McpStoreItem(
    id: 'mcp.remote.streamable_http',
    name: 'Servidor MCP remoto propio',
    author: 'Endpoint configurable',
    category: McpStoreCategory.developer,
    description:
        'Conecta cualquier servidor MCP compatible con Streamable HTTP (n8n, Composio, Hermes).',
    repositoryUrl: '',
    defaultEndpoint: '',
    transport: McpTransportKind.streamableHttp,
    tags: ['mcp', 'streamable-http', 'remote', 'universal'],
  ),
  McpStoreItem(
    id: 'mcp.nanoshell.local_http',
    name: 'NanoShell / Localhost MCP',
    author: 'Local · 127.0.0.1',
    category: McpStoreCategory.system,
    description:
        'Conecta un servidor MCP ejecutándose dentro de NanoShell o Termux en 127.0.0.1.',
    repositoryUrl: '',
    defaultEndpoint: 'http://127.0.0.1:8000/mcp',
    transport: McpTransportKind.streamableHttp,
    tags: ['localhost', 'nanoshell', 'termux', 'local', 'http'],
    sampleTools: ['execute', 'query', 'status'],
  ),
  McpStoreItem(
    id: 'mcp.nanoshell.stdio',
    name: 'Servidor MCP Local (stdio)',
    author: 'NanoShell · Python / Node',
    category: McpStoreCategory.developer,
    description:
        'Ejecuta un servidor MCP de consola por stdin/stdout dentro de NanoShell (ej. stdio://python3 -m servidor).',
    repositoryUrl: '',
    defaultEndpoint: 'stdio://python3 -m mcp_server',
    transport: McpTransportKind.stdio,
    tags: ['stdio', 'local', 'python', 'npx', 'nanoshell'],
    sampleTools: ['tools/list', 'tools/call'],
  ),
];
