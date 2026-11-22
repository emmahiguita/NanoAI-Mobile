import 'package:flutter/material.dart';

import '../../../engine/mcp/mcp_registry_catalog_source.dart';
import '../../../engine/mcp/mcp_store_catalog.dart';
import '../../automation_visual_theme.dart';
import 'mcp_registry_entry_card.dart';

/// Directorio de metadatos públicos; los registros no se tratan como paquetes instalados.
class McpRegistryCatalogSection extends StatefulWidget {
  const McpRegistryCatalogSection({
    super.key,
    required this.visual,
    this.query = '',
    required this.onConnect,
  });

  final AutomationVisualPalette visual;
  final String query;
  final ValueChanged<McpStoreItem> onConnect;

  @override
  State<McpRegistryCatalogSection> createState() =>
      _McpRegistryCatalogSectionState();
}

class _McpRegistryCatalogSectionState extends State<McpRegistryCatalogSection> {
  late final McpRegistryCatalogSource _source;
  List<McpRegistryEntry> _entries = const [];
  String? _cursor;
  String? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _source = McpRegistryCatalogSource();
    _load();
  }

  @override
  void didUpdateWidget(covariant McpRegistryCatalogSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query.trim() != widget.query.trim()) {
      _load();
    }
  }

  @override
  void dispose() {
    _source.dispose();
    super.dispose();
  }

  /// Carga una página real del registro y conserva los resultados anteriores al paginar.
  Future<void> _load({bool next = false}) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await _source.search(
        query: widget.query.trim(),
        cursor: next ? _cursor : null,
      );
      if (!mounted) return;
      setState(() {
        _entries = next ? [..._entries, ...page.entries] : page.entries;
        _cursor = page.nextCursor;
      });
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is McpRegistryException
              ? error.message
              : 'Comprueba tu conexión a Internet e inténtalo de nuevo.',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Usa el buscador compartido sin marco; solo Enter o el botón consultan la red.
  @override
  Widget build(BuildContext context) {
    final visual = widget.visual;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Directorio público MCP',
          style: TextStyle(
            color: visual.text,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Metadatos oficiales en vista previa.',
          style: TextStyle(color: visual.textMuted, fontSize: 11, height: 1.25),
        ),
        const SizedBox(height: 6),
        if (_loading) const LinearProgressIndicator(minHeight: 2),
        if (_error != null)
          _message(
            'No se pudo consultar el registro. $_error',
            visual,
            action: TextButton(
              onPressed: _load,
              child: const Text('Reintentar'),
            ),
          ),
        if (!_loading && _error == null && _entries.isEmpty)
          _message(
            'No hay fichas para esta búsqueda. Revisa el nombre o intenta otra vez.',
            visual,
          ),
        for (final entry in _entries)
          McpRegistryEntryCard(
            entry: entry,
            visual: visual,
            onConnect: widget.onConnect,
          ),
        if (_cursor != null)
          Align(
            alignment: Alignment.center,
            child: TextButton.icon(
              onPressed: _loading ? null : () => _load(next: true),
              icon: const Icon(Icons.expand_more_rounded),
              label: const Text('Cargar más fichas'),
            ),
          ),
      ],
    );
  }

  /// Mantiene los estados vacíos y de error legibles con el tema activo.
  Widget _message(
    String text,
    AutomationVisualPalette visual, {
    Widget? action,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Column(
      children: [
        Text(text, style: TextStyle(color: visual.textMuted, fontSize: 13)),
        if (action != null) action,
      ],
    ),
  );
}
