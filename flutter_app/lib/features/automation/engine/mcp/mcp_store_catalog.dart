/// Catálogo local de opciones MCP configurables y conectables desde Nano.
library;

import 'mcp_client_port.dart';

enum McpStoreCategory { all, system, developer, search, cloudAi, productivity }

class McpStoreItem {
  const McpStoreItem({
    required this.id,
    required this.name,
    required this.author,
    required this.category,
    required this.description,
    required this.repositoryUrl,
    required this.defaultEndpoint,
    this.transport = McpTransportKind.sse,
    this.isVerified = false,
    this.tags = const [],
    this.sampleTools = const [],
  });

  final String id;
  final String name;
  final String author;
  final McpStoreCategory category;
  final String description;
  final String repositoryUrl;
  final String defaultEndpoint;
  final McpTransportKind transport;
  final bool isVerified;
  final List<String> tags;
  final List<String> sampleTools;

  McpServerDescriptor toDescriptor({
    String? customServerId,
    String? customDisplayName,
    String? customEndpoint,
    String? credentialRef,
  }) {
    return McpServerDescriptor(
      id: customServerId ?? id,
      displayName: customDisplayName ?? name,
      transport: transport,
      endpoint: customEndpoint ?? defaultEndpoint,
      credentialRef: credentialRef,
      metadata: {'author': author, 'repository': repositoryUrl, 'tags': tags},
    );
  }
}

class McpStoreCatalog {
  const McpStoreCatalog();

  static const List<McpStoreItem> defaultItems = [
    McpStoreItem(
      id: 'device',
      name: 'Local Device Inspector',
      author: 'NanoAI',
      category: McpStoreCategory.system,
      description:
          'Herramientas MCP locales implementadas por Nano para Android.',
      repositoryUrl: '',
      defaultEndpoint: 'local://android.device',
      transport: McpTransportKind.androidBinder,
      isVerified: true,
      tags: ['android', 'local', 'accessibility', 'hardware'],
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
      isVerified: false,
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
      isVerified: false,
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
      isVerified: false,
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
      isVerified: false,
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

  List<McpStoreItem> search({
    String query = '',
    McpStoreCategory category = McpStoreCategory.all,
  }) {
    final q = query.trim().toLowerCase();
    return defaultItems.where((item) {
      if (category != McpStoreCategory.all && item.category != category) {
        return false;
      }
      if (q.isEmpty) return true;

      final matchName = item.name.toLowerCase().contains(q);
      final matchDesc = item.description.toLowerCase().contains(q);
      final matchAuthor = item.author.toLowerCase().contains(q);
      final matchTag = item.tags.any((t) => t.toLowerCase().contains(q));
      final matchTool = item.sampleTools.any(
        (t) => t.toLowerCase().contains(q),
      );

      return matchName || matchDesc || matchAuthor || matchTag || matchTool;
    }).toList();
  }

  List<McpStoreItem> query({
    String searchQuery = '',
    McpStoreCategory category = McpStoreCategory.all,
  }) => search(query: searchQuery, category: category);
}
