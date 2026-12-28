/// Buscador en vivo de repositorios Hugging Face y ajuste de catálogo remoto JSON.
///
/// QUÉ HACE: permite buscar modelos nuevos `.gguf` o `litert-community` en Hugging Face
/// directamente desde el diálogo de importación existente y configurar opcionalmente una
/// URL HTTPS de catálogo JSON remoto para actualizar `Modelos IA` sin recompilar el APK.
/// CÓMO FUNCIONA: reutiliza [HuggingFaceRemoteDataSource.searchRepositories] y
/// [RemoteCatalogSyncService], delegando la inspección/descarga verificada al diálogo padre.
/// POR QUÉ EXISTE: evita crear pantallas o diálogos duplicados (< 150 líneas, SRP).
library;

import 'package:flutter/material.dart';

import '../../../../core/performance/nano_device_performance_tier.dart';
import '../../../../core/theme/nano_icons.dart';
import '../../data/datasources/huggingface_remote_datasource.dart';
import '../../data/remote_catalog_sync_service.dart';

class HuggingFaceDiscoverSection extends StatefulWidget {
  const HuggingFaceDiscoverSection({
    super.key,
    required this.busy,
    required this.onPickRepo,
    required this.onCatalogSynced,
  });

  final bool busy;
  final ValueChanged<String> onPickRepo;
  final VoidCallback onCatalogSynced;

  @override
  State<HuggingFaceDiscoverSection> createState() =>
      _HuggingFaceDiscoverSectionState();
}

class _HuggingFaceDiscoverSectionState extends State<HuggingFaceDiscoverSection> {
  final _queryCtrl = TextEditingController(text: 'gemma 1b');
  final _catalogUrlCtrl = TextEditingController();
  final _remote = HuggingFaceRemoteDataSource();
  bool _liteRtOnly = false;
  bool _searching = false;
  bool _showCatalogUrl = false;
  List<HuggingFaceRepoSummary> _results = const [];
  String? _message;

  @override
  void initState() {
    super.initState();
    _loadCatalogUrl();
    _search();
  }

  Future<void> _loadCatalogUrl() async {
    final url = await RemoteCatalogSyncService.readConfiguredUrl();
    if (mounted && url != null) _catalogUrlCtrl.text = url;
  }

  Future<void> _search() async {
    setState(() { _searching = true; _message = null; });
    final found = await _remote.searchRepositories(query: _queryCtrl.text, liteRtOnly: _liteRtOnly, limit: 12);
    if (!mounted) return;
    setState(() {
      _searching = false;
      _results = found;
      if (found.isEmpty) _message = 'Sin resultados públicos para esa búsqueda.';
    });
  }

  Future<void> _saveAndSyncCatalog() async {
    try {
      await RemoteCatalogSyncService.saveConfiguredUrl(_catalogUrlCtrl.text);
      final res = await RemoteCatalogSyncService.syncIfConfigured();
      if (!mounted) return;
      setState(() {
        _message = res.synced
            ? 'Catálogo sincronizado (${res.count} modelos válidos).'
            : (res.error != null
                  ? 'No se pudo sincronizar: ${res.error}'
                  : 'URL de catálogo eliminada.');
      });
      widget.onCatalogSynced();
    } catch (e) {
      if (mounted) setState(() => _message = '$e');
    }
  }

  @override
  void dispose() {
    _queryCtrl.dispose();
    _catalogUrlCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tier = NanoDevicePerformanceTier.instance;
    final ramNote = tier.isExtremeLowRam
        ? 'Ultra baja RAM: busca ≤ 0.6B'
        : tier.isLowRam
        ? 'Poca RAM: prioriza ≤ 1B Q4_K_M'
        : 'Sugerido: 1B–1.7B Q4_K_M / INT4';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(
            child: TextField(
              controller: _queryCtrl,
              enabled: !widget.busy && !_searching,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _search(),
              decoration: InputDecoration(
                hintText: 'Ej. gemma 1b, qwen3 1.7b',
                isDense: true,
                filled: true,
                fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
          const SizedBox(width: 6),
          IconButton.filledTonal(
            tooltip: 'Buscar en Hugging Face',
            onPressed: widget.busy || _searching ? null : _search,
            icon: const Icon(NanoIcons.search, size: 18),
          ),
        ]),
        const SizedBox(height: 6),
        Row(children: [
          ChoiceChip(label: const Text('GGUF', style: TextStyle(fontSize: 11.5)), visualDensity: VisualDensity.compact, selected: !_liteRtOnly, onSelected: (_) { setState(() => _liteRtOnly = false); _search(); }),
          const SizedBox(width: 6),
          ChoiceChip(label: const Text('LiteRT', style: TextStyle(fontSize: 11.5)), visualDensity: VisualDensity.compact, selected: _liteRtOnly, onSelected: (_) { setState(() => _liteRtOnly = true); _search(); }),
          const SizedBox(width: 8),
          Expanded(child: Text(ramNote, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.end, style: TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant))),
        ]),
        if (_searching) const Padding(padding: EdgeInsets.all(10), child: LinearProgressIndicator()),
        if (!_searching && _results.isNotEmpty)
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 190),
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: _results.length,
              itemBuilder: (_, i) {
                final repo = _results[i];
                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(repo.repoId, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                  subtitle: Text('${repo.isLiteRt ? "LiteRT" : "GGUF"} · ${repo.downloads} descargas', style: const TextStyle(fontSize: 11)),
                  trailing: Icon(NanoIcons.chevronRight, size: 16, color: scheme.onSurfaceVariant),
                  onTap: widget.busy ? null : () => widget.onPickRepo('https://huggingface.co/${repo.repoId}'),
                );
              },
            ),
          ),
        TextButton.icon(
          onPressed: () => setState(() => _showCatalogUrl = !_showCatalogUrl),
          icon: Icon(_showCatalogUrl ? NanoIcons.close : NanoIcons.refresh, size: 15),
          label: const Text('URL de catálogo remoto (opcional)', style: TextStyle(fontSize: 12)),
        ),
        if (_showCatalogUrl) ...[
          TextField(
            controller: _catalogUrlCtrl,
            keyboardType: TextInputType.url,
            decoration: InputDecoration(
              hintText: 'https://tu-repo/models_catalog.json',
              isDense: true,
              filled: true,
              fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
          const SizedBox(height: 6),
          OutlinedButton(onPressed: _saveAndSyncCatalog, child: const Text('Guardar y actualizar catálogo')),
        ],
        if (_message != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(_message!, style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant)),
          ),
      ],
    );
  }
}
