// nano_media_sheet.dart — Vista interactiva de selección y descarga multiformato.
// QUÉ: Presenta los archivos descubiertos (Video MP4, Audio MP3/M4A, Foto HD, PDF)
//      con filtros rápidos por formato, tamaño estimado y descarga en lote.
// CÓMO: Permite filtrar por tipo, marcar individualmente o en lote y delega la
//       descarga en NanoAiController.downloadMedia.
// POR QUÉ: Mantiene nano_assistant_panel.dart compacto (<200 líneas) y ofrece
//          selección clara entre Video, Audio MP3 y Galerías de Fotos.
import 'package:flutter/material.dart';
import 'nano_ai_controller.dart';
import 'nano_ai_models.dart';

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
    _syncSelection(widget.controller.detectedMedia);
  }

  @override
  void didUpdateWidget(covariant NanoMediaSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(_lastSource, widget.controller.detectedMedia)) {
      _syncSelection(widget.controller.detectedMedia);
    }
  }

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
    if (!identical(_lastSource, allItems)) _syncSelection(allItems);

    final items = _filterType == null
        ? allItems
        : allItems.where((e) => e.type == _filterType).toList();
    final hasMultipleTypes = allItems.map((e) => e.type).toSet().length > 1;
    final t = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
                    _buildFilterChip(NanoMediaType.audio, 'Audio / MP3'),
                  if (allItems.any((e) => e.type == NanoMediaType.image))
                    _buildFilterChip(NanoMediaType.image, 'Foto / Galería'),
                ],
              ),
            ),
          Row(
            children: [
              Text(
                '${_selected.length}/${allItems.length} seleccionados',
                style: t.textTheme.labelMedium,
              ),
              const Spacer(),
              TextButton(
                onPressed: () => setState(() {
                  if (_selected.length == items.length &&
                      items.every(_selected.contains)) {
                    _selected.removeAll(items);
                  } else {
                    _selected.addAll(items);
                  }
                }),
                child: Text(
                  _selected.length == items.length &&
                          items.every(_selected.contains)
                      ? 'Limpiar'
                      : 'Todos',
                ),
              ),
            ],
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 190),
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: items.length,
              itemBuilder: (context, i) {
                final item = items[i];
                final isChecked = _selected.contains(item);
                final sizeStr = _formatSize(item.estimatedBytes);
                final qStr = item.quality ?? 'Original';
                return CheckboxListTile(
                  dense: true,
                  value: isChecked,
                  title: Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    sizeStr != null
                        ? '${item.typeLabel} · $qStr · $sizeStr'
                        : '${item.typeLabel} · $qStr',
                  ),
                  secondary: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: SizedBox(
                      width: 40,
                      height: 40,
                      child: (item.thumbnailUrl != null || item.type == NanoMediaType.image)
                          ? Image.network(
                              item.thumbnailUrl ?? item.url,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Icon(_iconFor(item.type), color: const Color(0xFF23C6C1)),
                            )
                          : Icon(_iconFor(item.type), color: const Color(0xFF23C6C1)),
                    ),
                  ),
                  onChanged: (val) => setState(() {
                    if (val == true) {
                      _selected.add(item);
                    } else {
                      _selected.remove(item);
                    }
                  }),
                );
              },
            ),
          ),
          const SizedBox(height: 6),
          FilledButton.icon(
            onPressed: _selected.isEmpty
                ? null
                : () => widget.controller.downloadMedia(_selected.toList()),
            icon: const Icon(Icons.download_rounded),
            label: Text('Descargar (${_selected.length})'),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(NanoMediaType? type, String label) {
    final selected = _filterType == type;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label, style: const TextStyle(fontSize: 11)),
        selected: selected,
        visualDensity: VisualDensity.compact,
        onSelected: (_) => setState(() => _filterType = type),
      ),
    );
  }

  String? _formatSize(int? bytes) {
    if (bytes == null || bytes <= 0) return null;
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / 1024).toStringAsFixed(0)} KB';
  }

  IconData _iconFor(NanoMediaType type) => switch (type) {
    NanoMediaType.video => Icons.play_circle_fill_rounded,
    NanoMediaType.image => Icons.image_rounded,
    NanoMediaType.audio => Icons.audiotrack_rounded,
    NanoMediaType.document => Icons.description_rounded,
  };
}
