// browser_devtools_network_toolbar.dart — Barra de filtros, Preserve Log y exportación HAR.
// QUÉ HACE: Renderiza los controles superiores del analizador de red: limpieza, retención
//   entre navegaciones (`Preserve`), filtros reales con conteo vivo (Doc, Fetch/XHR, WS,
//   JS, CSS, Media, Bloq/Err) y exportación HAR 1.2 al portapapeles.
// CÓMO FUNCIONA: Recibe [categoryCounts] reales calculados desde [BrowserDevToolsTelemetry]
//   y serializa la lista filtrada con [BrowserHarExporter.encode].
// POR QUÉ EXISTE: Separa la barra de herramientas y exportación HAR de la lista (< 199 líneas).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../domain/browser_har_exporter.dart';
import '../../domain/browser_service_snapshot.dart';
import 'browser_dialog_helper.dart';

/// Barra superior compacta del analizador de red adaptada a vertical y horizontal.
class BrowserDevToolsNetworkToolbar extends StatelessWidget {
  const BrowserDevToolsNetworkToolbar({
    super.key,
    required this.totalCount,
    required this.blockedCount,
    required this.categoryCounts,
    required this.totalBytes,
    required this.filteredItems,
    required this.typeFilter,
    required this.preserveLog,
    required this.onTypeChanged,
    required this.onTogglePreserveLog,
    required this.onClear,
  });

  final int totalCount;
  final int blockedCount;
  final Map<String, int> categoryCounts;
  final int totalBytes;
  final List<BrowserInspectedResource> filteredItems;
  final String typeFilter;
  final bool preserveLog;
  final ValueChanged<String> onTypeChanged;
  final ValueChanged<bool> onTogglePreserveLog;
  final VoidCallback onClear;

  /// Exporta todas las peticiones filtradas en formato HAR 1.2 estándar al portapapeles.
  void _exportHarJson(BuildContext context) {
    Clipboard.setData(
      ClipboardData(text: BrowserHarExporter.encode(filteredItems)),
    );
    BrowserDialogHelper.showFeedback(
      context,
      'HAR JSON (${filteredItems.length} reqs) copiado',
    );
  }

  String _chipLabel(String key, String base) {
    final n = categoryCounts[key] ?? 0;
    return n > 0 ? '$base ($n)' : base;
  }

  /// Construye la tira horizontal minimalista sin bordes estilo Chrome/Safari DevTools.
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final kb = (totalBytes / 1024).toStringAsFixed(1);
    Widget pill(String label, bool active, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(right: 3),
          child: InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: active ? scheme.onSurface.withValues(alpha: 0.11) : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 11,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                  color: active ? scheme.onSurface : scheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: onClear,
            icon: Icon(Icons.block_rounded, size: 15, color: scheme.onSurfaceVariant),
          ),
          pill('Preserve', preserveLog, () => onTogglePreserveLog(!preserveLog)),
          Container(
            width: 1,
            height: 14,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            color: scheme.outlineVariant.withValues(alpha: 0.35),
          ),
          for (final f in [
            ('all', 'Todo ($totalCount)'),
            ('doc', _chipLabel('doc', 'Doc')),
            ('xhr', _chipLabel('xhr', 'XHR')),
            ('ws', _chipLabel('ws', 'WS')),
            ('js', _chipLabel('js', 'JS')),
            ('css', _chipLabel('css', 'CSS')),
            ('media', _chipLabel('media', 'Media')),
            ('blocked', 'Bloq ($blockedCount)'),
          ])
            pill(f.$2, typeFilter == f.$1, () => onTypeChanged(f.$1)),
          TextButton.icon(
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              foregroundColor: scheme.onSurfaceVariant,
            ),
            onPressed: filteredItems.isEmpty ? null : () => _exportHarJson(context),
            icon: const Icon(Icons.download_outlined, size: 14),
            label: Text(
              '${kb}KB · HAR',
              style: const TextStyle(fontFamily: 'JetBrainsMono', fontSize: 10.5),
            ),
          ),
        ],
      ),
    );
  }
}
