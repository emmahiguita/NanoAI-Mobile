// browser_downloads_header.dart
//
// QUÉ HACE:
// Renderiza la cabecera, el buscador de canciones/géneros/archivos y el selector
// `Música` vs `Archivos` dentro de [BrowserDownloadsSheet].
//
// CÓMO FUNCIONA:
// Widget sin estado que delega búsqueda, importación de MP3, limpieza y cambio de pestaña.
//
// POR QUÉ EXISTE:
// Mantiene `browser_downloads_sheet.dart` por debajo de 170 líneas (SRP).

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class BrowserDownloadsHeader extends StatelessWidget {
  const BrowserDownloadsHeader({
    super.key,
    required this.searchCtrl,
    required this.query,
    required this.showAllTab,
    required this.hasFinished,
    required this.audioCount,
    required this.filesCount,
    required this.onQueryChanged,
    required this.onImportAudio,
    required this.onClearFinished,
    required this.onTabChanged,
  });

  final TextEditingController searchCtrl;
  final String query;
  final bool showAllTab, hasFinished;
  final int audioCount, filesCount;
  final ValueChanged<String> onQueryChanged;
  final VoidCallback onImportAudio, onClearFinished;
  final ValueChanged<bool> onTabChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 10),
        Container(width: 38, height: 4, decoration: BoxDecoration(color: scheme.outlineVariant, borderRadius: BorderRadius.circular(2))),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 6, 4),
          child: Row(
            children: [
              Icon(CupertinoIcons.music_albums_fill, color: scheme.primary, size: 21),
              const SizedBox(width: 10),
              Expanded(child: Text('Descargas y Música', style: TextStyle(color: scheme.onSurface, fontSize: 16, fontWeight: FontWeight.w700))),
              if (!showAllTab)
                IconButton(tooltip: 'Importar MP3/audio local', onPressed: onImportAudio, icon: Icon(Icons.audio_file_outlined, color: scheme.primary, size: 21)),
              if (hasFinished && showAllTab)
                TextButton.icon(onPressed: onClearFinished, icon: Icon(CupertinoIcons.trash, size: 14, color: scheme.onSurfaceVariant), label: Text('Limpiar', style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12))),
              IconButton(tooltip: 'Cerrar descargas', onPressed: () => Navigator.of(context).pop(), icon: Icon(Icons.close_rounded, color: scheme.onSurfaceVariant, size: 20)),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
          child: TextField(
            controller: searchCtrl,
            onChanged: onQueryChanged,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: showAllTab ? 'Buscar archivo descargado…' : 'Buscar canción, beat, género, artista o carpeta…',
              prefixIcon: const Icon(Icons.search_rounded, size: 19),
              suffixIcon: query.isEmpty ? null : IconButton(tooltip: 'Limpiar búsqueda', icon: const Icon(Icons.close_rounded, size: 18), onPressed: () { searchCtrl.clear(); onQueryChanged(''); }),
              isDense: true, filled: true, fillColor: scheme.surfaceContainerHigh,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: false, icon: const Icon(Icons.queue_music_rounded, size: 16), label: Text('Música ($audioCount)')),
              ButtonSegment(value: true, icon: const Icon(CupertinoIcons.tray_arrow_down, size: 15), label: Text('Archivos ($filesCount)')),
            ],
            selected: {showAllTab},
            onSelectionChanged: (s) => onTabChanged(s.first),
          ),
        ),
        Divider(height: 1, color: scheme.outlineVariant.withValues(alpha: 0.35)),
      ],
    );
  }
}
