// nano_media_sheet.dart — Vista ejecutiva multiformato con miniatura HD y metadatos.
//
// QUÉ HACE:
// Presenta una tarjeta superior con miniatura 16:9, título real, origen/host y resumen
// de formatos detectados (Video MP4, Audio MP3/M4A, Foto HD), más filtros y descarga en lote.
//
// CÓMO FUNCIONA:
// Escucha `widget.controller`, sincroniza la selección con `controller.detectedMedia`,
// filtra por [NanoMediaType] y delega la descarga real en `controller.downloadMedia(...)`.
//
// POR QUÉ EXISTE:
// Ofrece una experiencia visual clara, adaptable a horizontal y sin bordes de color (< 200 líneas).
library;

import 'package:flutter/material.dart';
import 'nano_ai_controller.dart';
import 'nano_ai_models.dart';

part 'nano_media_lead_card.part.dart';

class NanoMediaSheet extends StatefulWidget {
  const NanoMediaSheet({super.key, required this.controller});
  final NanoAiController controller;

  @override
  State<NanoMediaSheet> createState() => _NanoMediaSheetState();
}

class _NanoMediaSheetState extends State<NanoMediaSheet> {
  final _selected = <NanoMediaResource>{};
  NanoMediaType? _filterType;
  List<NanoMediaResource> _lastSource = const [];

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
    _syncSelection(widget.controller.detectedMedia);
  }

  @override
  void didUpdateWidget(covariant NanoMediaSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
    }
    if (!identical(_lastSource, widget.controller.detectedMedia)) {
      _syncSelection(widget.controller.detectedMedia);
    }
  }

  @override
  void dispose() {
    // Libera el listener al desmontar para evitar fugas de memoria o callbacks zombi.
    widget.controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _onControllerChanged() {
    if (!mounted) return;
    final items = widget.controller.detectedMedia;
    if (!identical(_lastSource, items)) {
      setState(() => _syncSelection(items));
    }
  }

  /// Preselecciona el primer formato si hay varios tipos o todos si son homogéneos.
  void _syncSelection(List<NanoMediaResource> items) {
    _lastSource = items;
    _selected.clear();
    final hasMultiFormat = items.map((e) => e.type).toSet().length > 1;
    _selected.addAll(hasMultiFormat ? items.take(1) : items);
  }

  @override
  Widget build(BuildContext context) {
    final allItems = widget.controller.detectedMedia;
    if (allItems.isEmpty) return const SizedBox.shrink();

    final items = _filterType == null
        ? allItems
        : allItems.where((e) => e.type == _filterType).toList();
    final hasMultipleTypes = allItems.map((e) => e.type).toSet().length > 1;
    final colors = Theme.of(context).colorScheme;
    final isLandscape = MediaQuery.orientationOf(context) == Orientation.landscape;
    final lead = allItems.first;
    final leadThumb = allItems
        .map((e) => e.thumbnailUrl ?? (e.type == NanoMediaType.image ? e.url : null))
        .firstWhere((u) => u != null && u.isNotEmpty, orElse: () => null);
    final host = Uri.tryParse(lead.sourceUrl ?? lead.url)?.host ?? 'Web';

    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _NanoMediaLeadCard(
            lead: lead,
            leadThumb: leadThumb,
            host: host,
            totalFormats: allItems.length,
            fallbackIcon: _iconFor(lead.type),
          ),
          const SizedBox(height: 8),
          if (hasMultipleTypes)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  _buildFilterChip(null, 'Todo (${allItems.length})'),
                  if (allItems.any((e) => e.type == NanoMediaType.video))
                    _buildFilterChip(NanoMediaType.video, 'Video MP4'),
                  if (allItems.any((e) => e.type == NanoMediaType.audio))
                    _buildFilterChip(NanoMediaType.audio, 'Audio MP3'),
                  if (allItems.any((e) => e.type == NanoMediaType.image))
                    _buildFilterChip(NanoMediaType.image, 'Foto HD'),
                ],
              ),
            ),
          // En horizontal reduce la altura máxima de lista para evitar desbordamientos.
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: isLandscape ? 112 : 175),
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: items.length,
              itemBuilder: (context, i) => _buildResourceTile(items[i], colors),
            ),
          ),
          const SizedBox(height: 6),
          FilledButton.icon(
            onPressed: _selected.isEmpty
                ? null
                : () => widget.controller.downloadMedia(_selected.toList()),
            icon: const Icon(Icons.download_rounded, size: 18),
            label: Text('Descargar (${_selected.length})'),
          ),
        ],
      ),
    );
  }

  /// Construye la fila seleccionable de cada formato multimedia disponible.
  Widget _buildResourceTile(NanoMediaResource item, ColorScheme colors) {
    final sizeStr = _formatSize(item.estimatedBytes);
    final qStr = item.quality ?? 'Original';
    return CheckboxListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      value: _selected.contains(item),
      secondary: Icon(_iconFor(item.type), size: 20, color: colors.onSurface),
      title: Text(
        '${item.typeLabel} · $qStr',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        sizeStr != null ? '$sizeStr · ${item.title}' : item.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 11),
      ),
      onChanged: (val) => setState(() {
        if (val == true) {
          _selected.add(item);
        } else {
          _selected.remove(item);
        }
      }),
    );
  }

  Widget _buildFilterChip(NanoMediaType? type, String label) => Padding(
    padding: const EdgeInsets.only(right: 6),
    child: ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 11)),
      selected: _filterType == type,
      visualDensity: VisualDensity.compact,
      onSelected: (_) => setState(() => _filterType = type),
    ),
  );

  String? _formatSize(int? bytes) {
    if (bytes == null || bytes <= 0) return null;
    if (bytes >= 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(bytes / 1024).toStringAsFixed(0)} KB';
  }

  IconData _iconFor(NanoMediaType type) => switch (type) {
    NanoMediaType.video => Icons.play_circle_outline_rounded,
    NanoMediaType.image => Icons.image_outlined,
    NanoMediaType.audio => Icons.audiotrack_rounded,
    NanoMediaType.document => Icons.description_outlined,
  };
}
