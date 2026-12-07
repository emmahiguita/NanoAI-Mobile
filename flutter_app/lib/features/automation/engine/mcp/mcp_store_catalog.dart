// mcp_store_catalog.dart — Catálogo local de opciones MCP configurables en Nano.
//
// QUÉ HACE:
// Modela cada servidor MCP instalable/conectable y ofrece búsqueda filtrada por categoría,
// autor, etiquetas y herramientas de muestra (incluyendo Plugin PC7 · Context7).
//
// CÓMO FUNCIONA:
// Delega la lista declarativa base a `mcp_store_default_items.part.dart` y expone `search`/`query`.
//
// POR QUÉ EXISTE:
// Mantiene responsabilidades separadas y menos de 199 líneas por archivo.
library;

import 'mcp_client_port.dart';

part 'mcp_store_default_items.part.dart';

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

  static const List<McpStoreItem> defaultItems = _defaultStoreItems;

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
      return item.name.toLowerCase().contains(q) ||
          item.description.toLowerCase().contains(q) ||
          item.author.toLowerCase().contains(q) ||
          item.tags.any((t) => t.toLowerCase().contains(q)) ||
          item.sampleTools.any((t) => t.toLowerCase().contains(q));
    }).toList();
  }

  List<McpStoreItem> query({
    String searchQuery = '',
    McpStoreCategory category = McpStoreCategory.all,
  }) => search(query: searchQuery, category: category);
}
