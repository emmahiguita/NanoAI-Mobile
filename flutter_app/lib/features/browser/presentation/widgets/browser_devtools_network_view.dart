// browser_devtools_network_view.dart — Analizador de Red en Tiempo Real estilo Web DevTools.
// QUÉ HACE: Muestra en tiempo real la tabla Waterfall de peticiones HTTP, Fetch/XHR, WebSockets
//   y subrecursos bloqueados junto con el panel maestro-detalle de cabeceras y cURL.
// CÓMO FUNCIONA: Filtra instantáneamente los eventos de [BrowserDevToolsTelemetry] y adapta
//   la distribución lado a lado en modo horizontal (`maxWidth >= 540`) o apilada en vertical.
// POR QUÉ EXISTE: Provee auditoría de red profesional en vivo sin simulaciones (< 199 líneas).
library;

import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../domain/browser_privacy_shield_rules.dart';
import '../../domain/browser_service_snapshot.dart';
import 'browser_devtools_network_toolbar.dart';
import 'browser_devtools_request_detail.dart';

/// Vista principal del analizador de red en vivo con soporte maestro-detalle responsivo.
class BrowserDevToolsNetworkView extends StatefulWidget {
  const BrowserDevToolsNetworkView({
    super.key,
    required this.resources,
    required this.preserveLog,
    required this.onTogglePreserveLog,
    required this.onClear,
    required this.rowBuilder,
  });

  final List<BrowserInspectedResource> resources;
  final bool preserveLog;
  final ValueChanged<bool> onTogglePreserveLog;
  final VoidCallback onClear;
  final Widget Function(
    BrowserInspectedResource item,
    bool isSelected,
    bool isTracker,
    int timelineMaxMs,
    VoidCallback onTap,
  ) rowBuilder;

  @override
  State<BrowserDevToolsNetworkView> createState() =>
      _BrowserDevToolsNetworkViewState();
}

class _BrowserDevToolsNetworkViewState extends State<BrowserDevToolsNetworkView> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _typeFilter = 'all';
  String _query = '';
  String? _selectedId;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  /// Verifica si el host pertenece a los dominios rastreadores conocidos de Nano Shield.
  bool _isTracker(String host) => BrowserPrivacyShieldRules.blockedDomains.any(
        (d) => host == d || host.endsWith('.$d'),
      );

  /// Construye la vista reactiva de red organizando tabla y detalle según la orientación.
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final q = _query.toLowerCase();
    final filtered = widget.resources.where((r) {
      final typeOk = switch (_typeFilter) {
        'doc' => r.category == 'doc',
        'xhr' => r.category == 'xhr',
        'js' => r.category == 'js',
        'css' => r.category == 'css',
        'media' => r.category == 'media',
        'ws' => r.category == 'ws',
        'blocked' => r.isBlocked || _isTracker(r.host) || r.isError,
        _ => true,
      };
      if (!typeOk) return false;
      if (q.isEmpty) return true;
      return r.url.toLowerCase().contains(q) ||
          r.method.toLowerCase().contains(q) ||
          r.statusBadge.toLowerCase().contains(q);
    }).toList();

    var totalBytes = 0, blockedCount = 0, maxTimeline = 500;
    final categoryCounts = <String, int>{};
    for (final r in widget.resources) {
      totalBytes += r.transferBytes;
      final cat = r.category;
      categoryCounts[cat] = (categoryCounts[cat] ?? 0) + 1;
      if (r.isBlocked || _isTracker(r.host) || r.isError) blockedCount++;
      maxTimeline = math.max(maxTimeline, r.startOffsetMs + r.durationMs);
    }
    final selected = filtered.where((r) => r.id == _selectedId).firstOrNull;

    return LayoutBuilder(
      builder: (context, constraints) {
        final sideDetail = constraints.maxWidth >= 540;
        final listWidget = filtered.isEmpty
            ? Center(
                child: Text(
                  'Escuchando tráfico en tiempo real · Interactúa con la página web.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              )
            : ListView.builder(
                padding: EdgeInsets.only(bottom: math.max(MediaQuery.paddingOf(context).bottom, 88)),
                itemCount: filtered.length,
                itemBuilder: (_, idx) {
                  final item = filtered[filtered.length - 1 - idx];
                  return widget.rowBuilder(
                    item,
                    item.id == _selectedId,
                    _isTracker(item.host),
                    maxTimeline,
                    () => setState(
                      () => _selectedId = _selectedId == item.id ? null : item.id,
                    ),
                  );
                },
              );

        final detailPane = selected == null
            ? null
            : BrowserDevToolsRequestDetail(
                resource: selected,
                onClose: () => setState(() => _selectedId = null),
              );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BrowserDevToolsNetworkToolbar(
              totalCount: widget.resources.length,
              blockedCount: blockedCount,
              categoryCounts: categoryCounts,
              totalBytes: totalBytes,
              filteredItems: filtered,
              typeFilter: _typeFilter,
              preserveLog: widget.preserveLog,
              onTypeChanged: (t) => setState(() => _typeFilter = t),
              onTogglePreserveLog: widget.onTogglePreserveLog,
              onClear: widget.onClear,
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: 34,
              child: TextField(
                controller: _searchCtrl,
                style: const TextStyle(fontFamily: 'Inter', fontSize: 11.5),
                decoration: InputDecoration(
                  hintText: 'Filtrar ruta, dominio, método o código HTTP...',
                  isDense: true,
                  filled: true,
                  fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  prefixIcon: const Icon(Icons.filter_list_rounded, size: 15),
                  prefixIconConstraints: const BoxConstraints(minWidth: 32, minHeight: 28),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide.none,
                  ),
                ),
                onChanged: (v) => setState(() => _query = v.trim()),
              ),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: detailPane == null
                  ? listWidget
                  : sideDetail
                      ? Row(
                          children: [
                            Expanded(flex: 5, child: listWidget),
                            Expanded(flex: 5, child: detailPane),
                          ],
                        )
                      : Column(
                          children: [
                            Expanded(flex: 5, child: listWidget),
                            Expanded(flex: 6, child: detailPane),
                          ],
                        ),
            ),
          ],
        );
      },
    );
  }
}
